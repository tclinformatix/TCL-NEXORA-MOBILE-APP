import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../models/salary/bonus_record_models.dart';
import '../../models/salary/salary_type_common_models.dart';
import '../../repositories/salaryRepositories/bonus_record_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The Bonus Record details page's state, separate from the list's so opening a
/// record never disturbs what the list is filtered to or selected.
///
/// Approve, reject and mark-as-paid are not checked here: the record carries
/// `can_approve` / `can_reject` / `can_mark_as_paid`, each already folding in
/// its status and the caller's permission. The same goes for `can_edit` and
/// `can_delete` (the status rule), which the page combines with the update /
/// delete permissions checked here.
class BonusRecordDetailsProvider extends SafeChangeNotifier {
  final BonusRecordRepository _repository;

  BonusRecordDetailsProvider({required BonusRecordRepository repository})
    : _repository = repository;

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  // ── Permissions ───────────────────────────────────────────────────────────

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  bool _hasViewPermission = false;
  bool _hasUpdatePermission = false;
  bool _hasDeletePermission = false;
  bool _hasAuditViewPermission = false;

  /// `loading` until the (forced) permission check has answered, so the screen
  /// shows a spinner instead of flashing the no-permission view.
  DataUiStatus get permissionStatus => _permissionStatus;
  bool get hasViewPermission => _hasViewPermission;
  bool get hasUpdatePermission => _hasUpdatePermission;
  bool get hasDeletePermission => _hasDeletePermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;

  Future<void> checkPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();

    final permissions = context.read<PermissionsProvider>();
    final results = await permissions.bulkCheckPermissions(
      requests: [
        for (final action in [
          PermissionAction.view,
          PermissionAction.update,
          PermissionAction.delete,
          PermissionAction.auditView,
        ])
          PermissionCheckRequest(PermissionFeature.bonusRecords, action),
      ],
      userId:
          permissions.loadedUserId ??
          context.read<AuthProvider>().currentUser!.username,
      forceRefresh: forceRefresh,
    );

    for (final result in results) {
      switch (result.action) {
        case PermissionAction.view:
          _hasViewPermission = result.allowed;
          break;
        case PermissionAction.update:
          _hasUpdatePermission = result.allowed;
          break;
        case PermissionAction.delete:
          _hasDeletePermission = result.allowed;
          break;
        case PermissionAction.auditView:
          _hasAuditViewPermission = result.allowed;
          break;
      }
    }
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  // ── Details ───────────────────────────────────────────────────────────────

  DataUiStatus _detailsStatus = DataUiStatus.initial;
  String? _detailsError;
  BonusRecordDetailModel? _details;

  DataUiStatus get detailsStatus => _detailsStatus;
  String? get detailsError => _detailsError;
  BonusRecordDetailModel? get details => _details;

  Future<void> fetchDetails(int id, {bool force = false}) async {
    if (!force && _detailsStatus == DataUiStatus.loading) return;

    _detailsStatus = DataUiStatus.loading;
    _detailsError = null;
    notifyListeners();

    try {
      _details = await _repository.fetchDetails(id);
      _detailsStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _detailsStatus = DataUiStatus.error;
      _detailsError = e.message ?? 'Failed to load bonus record';
    } catch (_) {
      _detailsStatus = DataUiStatus.error;
      _detailsError = _networkError;
    } finally {
      notifyListeners();
    }
  }

  // ── Edit / delete / workflow ──────────────────────────────────────────────

  bool _actionInFlight = false;

  /// True while an approve / reject / mark-as-paid request is running, so the
  /// page can disable its buttons rather than let a second tap repeat it.
  bool get actionInFlight => _actionInFlight;

  Future<bool> updateBonusRecord(int id, Map<String, dynamic> data) async {
    bool success = false;
    try {
      await _repository.updateBonusRecord(id, data);
      CustomToast.showToast(
        'Bonus record updated successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to update bonus record',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    if (success) await fetchDetails(id, force: true);
    return success;
  }

  Future<bool> deleteBonusRecord(int id) async {
    try {
      await _repository.deleteBonusRecord(id);
      CustomToast.showToast(
        'Bonus record deleted successfully',
        type: ToastType.success,
      );
      return true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to delete bonus record',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    return false;
  }

  /// Runs a workflow call, then reloads the record so the page's buttons follow
  /// the new status. A refusal (e.g. someone decided it first) is toasted with
  /// the backend's message, and the record is reloaded all the same: it has
  /// probably moved on.
  Future<bool> _workflow(
    int id, {
    required Future<void> Function() call,
    required String successMessage,
    required String failureMessage,
  }) async {
    if (_actionInFlight) return false;
    _actionInFlight = true;
    notifyListeners();

    bool success = false;
    try {
      await call();
      CustomToast.showToast(successMessage, type: ToastType.success);
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(e.message ?? failureMessage, type: ToastType.error);
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    _actionInFlight = false;
    await fetchDetails(id, force: true);
    return success;
  }

  Future<bool> approve(int id, {String? remarks}) => _workflow(
    id,
    call: () => _repository.approve(id, remarks: remarks),
    successMessage: 'Bonus record approved successfully',
    failureMessage: 'Failed to approve bonus record',
  );

  Future<bool> reject(int id, {String? remarks}) => _workflow(
    id,
    call: () => _repository.reject(id, remarks: remarks),
    successMessage: 'Bonus record rejected successfully',
    failureMessage: 'Failed to reject bonus record',
  );

  Future<bool> markAsPaid(int id) => _workflow(
    id,
    call: () => _repository.markAsPaid(id),
    successMessage: 'Bonus record marked as paid successfully',
    failureMessage: 'Failed to mark bonus record as paid',
  );

  // ── History ───────────────────────────────────────────────────────────────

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
    } finally {
      notifyListeners();
    }
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetState() {
    _permissionStatus = DataUiStatus.initial;
    _hasViewPermission = false;
    _hasUpdatePermission = false;
    _hasDeletePermission = false;
    _hasAuditViewPermission = false;

    _detailsStatus = DataUiStatus.initial;
    _detailsError = null;
    _details = null;
    _actionInFlight = false;

    _historyStatus = DataUiStatus.initial;
    _historyError = null;
    _historyById = null;

    notifyListeners();
  }
}
