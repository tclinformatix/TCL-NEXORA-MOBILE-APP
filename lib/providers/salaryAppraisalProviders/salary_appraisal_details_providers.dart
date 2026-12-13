import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../models/salaryAppraisal/salary_appraisal_record_models.dart';
import '../../models/salary/salary_type_common_models.dart';
import '../../repositories/salaryAppraisalRepositories/salary_appraisal_record_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// State shared by the two salary appraisal details pages (Employee Salary
/// Appraisal Management and Automated Salary Appraisals): its own permission
/// check, the record, deleting it and its audit history. A subclass names the
/// permission feature, asks for the extra permission actions its own changes
/// need (read them with [hasPermission]) and adds those changes.
///
/// Every action is gated on its permission *and* the response's `can_*` flag.
abstract class SalaryAppraisalDetailsProviderBase extends SafeChangeNotifier {
  final SalaryAppraisalRecordRepositoryBase _repository;
  final String _permissionFeature;
  final List<String> _permissionActions;

  SalaryAppraisalDetailsProviderBase({
    required SalaryAppraisalRecordRepositoryBase repository,
    required String permissionFeature,
    List<String> extraPermissionActions = const [],
  }) : _repository = repository,
       _permissionFeature = permissionFeature,
       _permissionActions = [
         PermissionAction.view,
         PermissionAction.delete,
         PermissionAction.auditView,
         ...extraPermissionActions,
       ];

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  // ── Permissions ───────────────────────────────────────────────────────────

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  final Map<String, bool> _permissions = {};

  /// `loading` until the (forced) permission check has answered, so the screen
  /// shows a spinner instead of flashing the no-permission view.
  DataUiStatus get permissionStatus => _permissionStatus;
  String get permissionFeature => _permissionFeature;

  bool hasPermission(String action) => _permissions[action] ?? false;
  bool get hasViewPermission => hasPermission(PermissionAction.view);
  bool get hasDeletePermission => hasPermission(PermissionAction.delete);
  bool get hasAuditViewPermission => hasPermission(PermissionAction.auditView);

  Future<void> checkPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();

    final permissionsProvider = context.read<PermissionsProvider>();
    final results = await permissionsProvider.bulkCheckPermissions(
      requests: [
        for (final action in _permissionActions)
          PermissionCheckRequest(_permissionFeature, action),
      ],
      userId:
          permissionsProvider.loadedUserId ??
          context.read<AuthProvider>().currentUser!.username,
      forceRefresh: forceRefresh,
    );

    for (final result in results) {
      _permissions[result.action] = result.allowed;
    }
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  // ── Details ───────────────────────────────────────────────────────────────

  DataUiStatus _detailsStatus = DataUiStatus.initial;
  String? _detailsError;
  SalaryAppraisalDetail? _details;

  DataUiStatus get detailsStatus => _detailsStatus;
  String? get detailsError => _detailsError;
  SalaryAppraisalDetail? get details => _details;

  /// [silent] refreshes the record in place without flipping the page to its
  /// skeleton (after an action).
  Future<void> fetchDetails(
    int id, {
    bool force = false,
    bool silent = false,
  }) async {
    if (!force && _detailsStatus == DataUiStatus.loading) return;

    if (!silent) {
      _detailsStatus = DataUiStatus.loading;
      _detailsError = null;
      notifyListeners();
    }

    try {
      _details = await _repository.fetchDetail(id);
      _detailsStatus = DataUiStatus.loaded;
      _detailsError = null;
    } on ApiException catch (e) {
      if (silent && _details != null) return;
      _detailsStatus = DataUiStatus.error;
      _detailsError = e.message ?? 'Failed to load Promotion/Appraisal';
    } catch (_) {
      if (silent && _details != null) return;
      _detailsStatus = DataUiStatus.error;
      _detailsError = _networkError;
    } finally {
      notifyListeners();
    }
  }

  // ── Mutations ─────────────────────────────────────────────────────────────

  /// Deletes the record. The page has nothing left to show, so there is no
  /// re-fetch; the screen leaves it on success.
  Future<bool> deleteRecord(int id) async {
    try {
      await _repository.deleteRecord(id);
      CustomToast.showToast(
        'Promotion/Appraisal deleted successfully',
        type: ToastType.success,
      );
      return true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to delete Promotion/Appraisal',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    return false;
  }

  /// Runs [action], toasts the outcome and, on success, re-fetches the record
  /// so the page never assumes what the server did.
  @protected
  Future<bool> runMutation(
    int id,
    Future<void> Function() action, {
    required String successMessage,
    required String failureMessage,
  }) async {
    bool success = false;
    try {
      await action();
      CustomToast.showToast(successMessage, type: ToastType.success);
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(e.message ?? failureMessage, type: ToastType.error);
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    if (success) await fetchDetails(id, force: true, silent: true);
    return success;
  }

  // ── Audit history by id ───────────────────────────────────────────────────

  DataUiStatus _historyStatus = DataUiStatus.initial;
  String? _historyError;
  AuditHistoryByIdResponse<SalaryTypeHistoryByIdData>? _historyById;

  DataUiStatus get historyStatus => _historyStatus;
  String? get historyError => _historyError;
  AuditHistoryByIdResponse<SalaryTypeHistoryByIdData>? get historyById =>
      _historyById;

  Future<void> fetchHistoryById(int id, {bool force = false}) async {
    if (!force && _historyStatus == DataUiStatus.loading) return;

    _historyStatus = DataUiStatus.loading;
    _historyError = null;
    notifyListeners();

    try {
      final result = await _repository.fetchHistoryById(id);
      _historyById = result;
      _historyStatus = result.history.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (e) {
      _historyById = null;
      _historyStatus = DataUiStatus.error;
      _historyError = e.message ?? 'Failed to load history';
    } catch (_) {
      _historyById = null;
      _historyStatus = DataUiStatus.error;
      _historyError = _networkError;
    }
    notifyListeners();
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetState() {
    _permissionStatus = DataUiStatus.initial;
    _permissions.clear();

    _detailsStatus = DataUiStatus.initial;
    _detailsError = null;
    _details = null;

    _historyStatus = DataUiStatus.initial;
    _historyError = null;
    _historyById = null;

    notifyListeners();
  }
}

/// The details page of Employee Promotion and Appraisals (HR): the shared
/// actions plus editing a draft and submitting it for approval.
class HrSalaryAppraisalDetailsProvider
    extends SalaryAppraisalDetailsProviderBase {
  final HrSalaryAppraisalRepository _hrRepository;

  HrSalaryAppraisalDetailsProvider({
    required HrSalaryAppraisalRepository repository,
  }) : _hrRepository = repository,
       super(
         repository: repository,
         permissionFeature: PermissionFeature.hrSalaryAppraisal,
         extraPermissionActions: const [
           PermissionAction.update,
           PermissionAction.submit,
         ],
       );

  bool get hasUpdatePermission => hasPermission(PermissionAction.update);
  bool get hasSubmitPermission => hasPermission(PermissionAction.submit);

  Future<bool> submitRecord(int id) {
    return runMutation(
      id,
      () => _hrRepository.submitRecord(id),
      successMessage: 'Promotion/Appraisal submitted for approval',
      failureMessage: 'Failed to submit Promotion/Appraisal',
    );
  }

  Future<bool> updateRecord(int id, Map<String, dynamic> data) {
    return runMutation(
      id,
      () => _hrRepository.updateRecord(id, data),
      successMessage: 'Promotion/Appraisal updated successfully',
      failureMessage: 'Failed to update Promotion/Appraisal',
    );
  }
}

/// The details page of Automated Salary Appraisals: the shared actions plus
/// HR's decision on a pending appraisal.
class AutoSalaryAppraisalDetailsProvider
    extends SalaryAppraisalDetailsProviderBase {
  final AutoSalaryAppraisalRepository _autoRepository;

  AutoSalaryAppraisalDetailsProvider({
    required AutoSalaryAppraisalRepository repository,
  }) : _autoRepository = repository,
       super(
         repository: repository,
         permissionFeature: PermissionFeature.automatedSalaryAppraisals,
         extraPermissionActions: const [
           PermissionAction.approve,
           PermissionAction.reject,
         ],
       );

  bool get hasApprovePermission => hasPermission(PermissionAction.approve);
  bool get hasRejectPermission => hasPermission(PermissionAction.reject);

  /// Approving applies the appraisal at once; [data] holds whatever HR changed
  /// from the policy's proposal.
  Future<bool> approveRecord(int id, Map<String, dynamic> data) {
    return runMutation(
      id,
      () => _autoRepository.approveRecord(id, data),
      successMessage: 'Promotion/Appraisal approved successfully',
      failureMessage: 'Failed to approve Promotion/Appraisal',
    );
  }

  Future<bool> rejectRecord(int id) {
    return runMutation(
      id,
      () => _autoRepository.rejectRecord(id),
      successMessage: 'Promotion/Appraisal rejected successfully',
      failureMessage: 'Failed to reject Promotion/Appraisal',
    );
  }
}
