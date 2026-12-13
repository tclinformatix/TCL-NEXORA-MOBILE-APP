import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../models/salaryAdvance/emergency_advance_payout_models.dart';
import '../../repositories/salaryAdvanceRepositories/emergency_advance_payout_repository.dart';
import '../../repositories/salaryAdvanceRepositories/salary_advance_management_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import 'emergency_advance_history_mixin.dart';
import 'salary_advance_erp_pickers_mixin.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// State for one Emergency Advance / Early Payout's details page: its own
/// permission checks, the record (with where it stands and its next step), the
/// actions that resolve it, update / delete (each also gated on the response's
/// `can_edit` / `can_delete`) and the per-record audit history.
///
/// A record is only ever resolved by one of the two real payment flows, and the
/// server says which one is open and what the single next step is
/// (`details.resolution.nextAction`):
///
/// * pay it from the approved payroll — [payFromPayroll];
/// * raise a salary advance from it — [startAdvance] — then [submitAdvance] and
///   [disburseAdvance], which are the Salary Advance Management calls (this
///   provider carries the ERP pickers [disburseAdvance]'s sheet needs).
///
/// Each resolving step needs the `resolve` permission **and** the permission of
/// the flow it runs; the page shows the step either way and says who can take it.
class EmergencyAdvancePayoutDetailsProvider extends SafeChangeNotifier
    with EmergencyAdvanceHistoryMixin, SalaryAdvanceErpPickersMixin {
  final EmergencyAdvancePayoutRepository _repository;
  final SalaryAdvanceManagementRepository _advanceRepository;

  EmergencyAdvancePayoutDetailsProvider({
    required EmergencyAdvancePayoutRepository repository,
    required SalaryAdvanceManagementRepository advanceRepository,
  }) : _repository = repository,
       _advanceRepository = advanceRepository;

  @override
  EmergencyAdvancePayoutRepository get historyRepository => _repository;

  @override
  SalaryAdvanceManagementRepository get erpRepository => _advanceRepository;

  // ── Permissions ───────────────────────────────────────────────────────────

  static const _feature = PermissionFeature.emergencyAdvancePayout;
  static const _advanceFeature = PermissionFeature.salaryAdvanceManagement;
  static const _payrollFeatures = [
    PermissionFeature.payrollDisbursement,
    PermissionFeature.payrollRunManagement,
  ];

  static final _permissionRequests = [
    PermissionCheckRequest(_feature, PermissionAction.view),
    PermissionCheckRequest(_feature, PermissionAction.update),
    PermissionCheckRequest(_feature, PermissionAction.delete),
    PermissionCheckRequest(_feature, PermissionAction.resolve),
    PermissionCheckRequest(_feature, PermissionAction.auditView),
    // Paying from payroll is payroll disbursement's own `mark-as-pay`; the
    // server takes it from either feature.
    for (final feature in _payrollFeatures)
      PermissionCheckRequest(feature, PermissionAction.markAsPay),
    PermissionCheckRequest(_advanceFeature, PermissionAction.create),
    PermissionCheckRequest(_advanceFeature, PermissionAction.submit),
    PermissionCheckRequest(_advanceFeature, PermissionAction.disburse),
  ];

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  final Map<String, bool> _permissions = {};

  DataUiStatus get permissionStatus => _permissionStatus;

  bool _can(String feature, String action) =>
      _permissions['$feature:$action'] ?? false;

  bool get hasViewPermission => _can(_feature, PermissionAction.view);
  bool get hasUpdatePermission => _can(_feature, PermissionAction.update);
  bool get hasDeletePermission => _can(_feature, PermissionAction.delete);
  bool get hasResolvePermission => _can(_feature, PermissionAction.resolve);
  bool get hasAuditViewPermission => _can(_feature, PermissionAction.auditView);

  /// Pay the record from payroll: `resolve` plus `mark-as-pay` on payroll
  /// disbursement (or run management, which could pay before that page existed).
  bool get canPayFromPayroll =>
      hasResolvePermission &&
      _payrollFeatures.any(
        (feature) => _can(feature, PermissionAction.markAsPay),
      );

  /// Raise the advance: `resolve` plus the advance flow's `create`.
  bool get canStartAdvance =>
      hasResolvePermission && _can(_advanceFeature, PermissionAction.create);

  bool get canSubmitAdvance =>
      hasResolvePermission && _can(_advanceFeature, PermissionAction.submit);

  bool get canDisburseAdvance =>
      hasResolvePermission && _can(_advanceFeature, PermissionAction.disburse);

  /// Whether the signed-in user can take the step [nextAction] names (false for
  /// the steps nobody takes: awaiting approval, blocked, resolved).
  bool canTake(String nextAction) => switch (nextAction) {
    EmergencyAdvanceNextAction.payFromPayroll => canPayFromPayroll,
    EmergencyAdvanceNextAction.startAdvance => canStartAdvance,
    EmergencyAdvanceNextAction.submitAdvance => canSubmitAdvance,
    EmergencyAdvanceNextAction.disburseAdvance => canDisburseAdvance,
    // Only opens the advance, where the conversion itself is checked.
    EmergencyAdvanceNextAction.convertAdvance => canDisburseAdvance,
    _ => false,
  };

  Future<void> checkPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();

    final permissionsProvider = context.read<PermissionsProvider>();
    final results = await permissionsProvider.bulkCheckPermissions(
      requests: _permissionRequests,
      userId:
          permissionsProvider.loadedUserId ??
          context.read<AuthProvider>().currentUser!.username,
      forceRefresh: forceRefresh,
    );

    for (final result in results) {
      _permissions['${result.feature}:${result.action}'] = result.allowed;
    }
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  // ── Details ───────────────────────────────────────────────────────────────

  DataUiStatus _detailsStatus = DataUiStatus.initial;
  String? _detailsError;
  EmergencyAdvancePayoutDetail? _details;

  DataUiStatus get detailsStatus => _detailsStatus;
  String? get detailsError => _detailsError;
  EmergencyAdvancePayoutDetail? get details => _details;

  Future<void> fetchDetails(int id, {bool force = false}) async {
    if (!force && _detailsStatus == DataUiStatus.loading) return;

    _detailsStatus = DataUiStatus.loading;
    _detailsError = null;
    notifyListeners();

    try {
      _details = await _repository.fetchDetail(id);
      _detailsStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _detailsStatus = DataUiStatus.error;
      _detailsError = e.message ?? 'Failed to load emergency advance details';
    } catch (_) {
      _detailsStatus = DataUiStatus.error;
      _detailsError =
          'Network error. Please check your connection and try again.';
    } finally {
      notifyListeners();
    }
  }

  /// Re-reads the record without the loading state, so the page doesn't blank
  /// after a step that happened elsewhere (a submitted or disbursed advance). A
  /// failure keeps what is shown.
  Future<void> _refreshQuietly(int id) async {
    try {
      _details = await _repository.fetchDetail(id);
      _detailsStatus = DataUiStatus.loaded;
    } catch (_) {
      // The step itself succeeded; the next pull-to-refresh catches up.
    }
    notifyListeners();
  }

  // ── Mutations ─────────────────────────────────────────────────────────────

  bool _acting = false;

  /// A resolving step is in flight: the page disables its action meanwhile.
  bool get isActing => _acting;

  void _setActing(bool value) {
    _acting = value;
    notifyListeners();
  }

  /// Saves the edit and, on success, shows the record the server returned (the
  /// update answers with the full detail, so nothing needs re-fetching). Send
  /// only the fields that changed: a sent amount is re-checked against what the
  /// record's flow can pay today. [payPeriodId] moves the record, and then the
  /// amount goes with it.
  Future<bool> updateRecord(
    int id, {
    int? payPeriodId,
    double? amount,
    String? reason,
    String? remarks,
    bool acknowledgeOverCap = false,
  }) async {
    try {
      _details = await _repository.update(
        id,
        payPeriodId: payPeriodId,
        amount: amount,
        reason: reason,
        remarks: remarks,
        acknowledgeOverCap: acknowledgeOverCap,
      );
      _detailsStatus = DataUiStatus.loaded;
      CustomToast.showToast(
        'Emergency advance updated successfully',
        type: ToastType.success,
      );
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to update emergency advance',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    return false;
  }

  /// Deletes the record. Nothing is left to show, so the caller leaves the page
  /// on success.
  Future<bool> deleteRecord(int id) async {
    try {
      await _repository.delete(id);
      CustomToast.showToast(
        'Emergency advance deleted successfully',
        type: ToastType.success,
      );
      return true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to delete emergency advance',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    return false;
  }

  /// Runs a resolving step that answers with the updated record. A refusal
  /// leaves the page as it was and says why; the money has not moved.
  Future<bool> _resolve(
    Future<EmergencyAdvancePayoutDetail> Function() action, {
    required String successMessage,
    required String failureMessage,
    String Function(EmergencyAdvancePayoutDetail result)? messageFor,
  }) async {
    if (_acting) return false;
    _setActing(true);
    var success = false;
    try {
      final result = await action();
      _details = result;
      _detailsStatus = DataUiStatus.loaded;
      CustomToast.showToast(
        messageFor?.call(result) ?? successMessage,
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(e.message ?? failureMessage, type: ToastType.error);
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    _setActing(false);
    return success;
  }

  /// Pays the record from the employee's approved payroll (what
  /// `resolution.payAmount` names), posting the payment voucher. The record is
  /// resolved when this returns true — unless the amount confirmed above the
  /// salary owed left an advance for the rest, which is then still to be
  /// disbursed.
  Future<bool> payFromPayroll(int id, {Map<String, dynamic>? payment}) =>
      _resolve(
        () => _repository.resolveViaPayroll(id, payment: payment),
        successMessage: 'Paid from payroll — the record is resolved',
        failureMessage: 'The payment did not go through. Nothing was paid.',
        messageFor: (result) {
          if (result.isResolved) {
            return 'Paid from payroll — the record is resolved';
          }
          final excess =
              result.resolution.advance?.id ?? result.excessAdvanceId;
          return 'Salary paid. Disburse the advance for the rest'
              '${excess == null ? '' : ' (#$excess)'} to finish the record';
        },
      );

  /// Raises the salary advance that will resolve the record and, with
  /// [submitNow], sends it for approval. Returns the reason it failed, or null
  /// when the advance was raised — which includes the case where only the
  /// submit step failed (the advance then stays a linked draft, and the toast
  /// says so).
  Future<String?> startAdvance(
    int id, {
    required double amount,
    required String remarks,
    required bool submitNow,
  }) async {
    if (_acting) return 'Another step is already in progress.';
    _setActing(true);
    String? error;
    try {
      final result = await _repository.startAdvance(
        id,
        amount: amount,
        remarks: remarks,
        submitNow: submitNow,
      );
      _details = result;
      _detailsStatus = DataUiStatus.loaded;
      if (result.submitError != null) {
        CustomToast.showToast(
          'Advance raised as a draft, but submitting failed: '
          '${result.submitError}',
          type: ToastType.warning,
        );
      } else {
        // An emergency skips the approval workflow: the server approves the
        // advance as it is raised, so it is ready to disburse.
        CustomToast.showToast(
          'Advance raised and approved — disburse it to finish the record',
          type: ToastType.success,
        );
      }
    } on ApiException catch (e) {
      error = e.message ?? 'Could not raise the salary advance.';
    } catch (_) {
      error = 'Network error. Please check your connection and try again.';
    }
    _setActing(false);
    return error;
  }

  /// Sends the record's draft advance for approval (the Salary Advance
  /// Management call), then re-reads the record.
  Future<bool> submitAdvance({
    required int recordId,
    required int advanceId,
  }) async {
    if (_acting) return false;
    _setActing(true);
    var success = false;
    try {
      await _advanceRepository.submitSalaryAdvance(advanceId);
      CustomToast.showToast(
        'Advance sent for approval',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Could not submit the advance.',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    if (success) await _refreshQuietly(recordId);
    _setActing(false);
    return success;
  }

  /// Disburses the record's approved advance (the Salary Advance Management
  /// call, which posts the ERP voucher first), then re-reads the record: the
  /// disbursement resolves it. [payload] comes from the shared disburse sheet.
  Future<bool> disburseAdvance({
    required int recordId,
    required int advanceId,
    required Map<String, dynamic> payload,
  }) async {
    if (_acting) return false;
    _setActing(true);
    var success = false;
    try {
      final result = await _advanceRepository.disburseSalaryAdvance(
        advanceId,
        payload,
      );
      CustomToast.showToast(
        result.voucherNo == null
            ? 'Disbursement recorded.'
            : 'Disbursement recorded. Voucher ${result.voucherNo} posted.',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to disburse the salary advance',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    if (success) await _refreshQuietly(recordId);
    _setActing(false);
    return success;
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetState() {
    _permissionStatus = DataUiStatus.initial;
    _permissions.clear();

    _detailsStatus = DataUiStatus.initial;
    _detailsError = null;
    _details = null;
    _acting = false;

    resetHistory();
    resetErpPickers();
    notifyListeners();
  }
}
