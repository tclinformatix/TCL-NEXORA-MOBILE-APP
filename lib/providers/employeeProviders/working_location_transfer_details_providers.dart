import 'package:material_ui/material_ui.dart';

import '../../models/audit_history_models.dart';
import '../../models/employee/employee_common_models.dart';
import '../../models/employee/working_location_transfer_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/employeeRepositories/working_location_transfer_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import 'employee_provider_mixins.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// State shared by the two transfer details pages (My Working Location Transfer
/// Requests and Employee Working Location Transfer Management): its own
/// permission check, the record and the actions the web reserves for the details
/// page — update, cancel and submit (each also gated on the response's `can_*`
/// flag).
///
/// A subclass names the permission feature and may ask for extra permission
/// actions (read them with [granted]).
abstract class WorkingLocationTransferDetailsProviderBase extends SafeChangeNotifier
    with EmployeePermissionsMixin {
  final WorkingLocationTransferRepositoryBase _repository;
  final String permissionFeature;
  final List<String> _permissionActions;

  WorkingLocationTransferDetailsProviderBase({
    required WorkingLocationTransferRepositoryBase repository,
    required this.permissionFeature,
    List<String> extraPermissionActions = const [],
  }) : _repository = repository,
       _permissionActions = [
         PermissionAction.view,
         PermissionAction.update,
         PermissionAction.cancel,
         PermissionAction.submit,
         ...extraPermissionActions,
       ];

  // ── Permissions ───────────────────────────────────────────────────────────

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in _permissionActions)
      PermissionCheckRequest(permissionFeature, action),
  ];

  bool granted(String action) => isGranted(permissionFeature, action);

  bool get hasViewPermission => granted(PermissionAction.view);
  bool get hasUpdatePermission => granted(PermissionAction.update);
  bool get hasCancelPermission => granted(PermissionAction.cancel);
  bool get hasSubmitPermission => granted(PermissionAction.submit);

  // ── Details ───────────────────────────────────────────────────────────────

  DataUiStatus _detailsStatus = DataUiStatus.initial;

  /// Bumped by every load and by [resetState]: a reply for an older one (a
  /// row picked before the current one in a master-detail pane) is dropped.
  int _serial = 0;
  String? _detailsError;
  WorkingLocationTransferDetail? _details;

  DataUiStatus get detailsStatus => _detailsStatus;
  String? get detailsError => _detailsError;
  WorkingLocationTransferDetail? get details => _details;

  /// Loads the record. A [quiet] refetch (after a mutation or a signatory
  /// decision) keeps the page as it is while it runs and leaves the old record in
  /// place if it fails, instead of flipping to the skeleton / error.
  Future<void> fetchDetails(
    int id, {
    bool force = false,
    bool quiet = false,
  }) async {
    if (!force && _detailsStatus == DataUiStatus.loading) return;
    final serial = ++_serial;

    if (!quiet) {
      _detailsStatus = DataUiStatus.loading;
      _detailsError = null;
      notifyListeners();
    }

    try {
      final details = await _repository.fetchDetail(id);
      if (serial != _serial) return;
      _details = details;
      _detailsStatus = DataUiStatus.loaded;
      _detailsError = null;
    } on ApiException catch (e) {
      if (serial != _serial) return;
      if (!quiet) {
        _detailsStatus = DataUiStatus.error;
        _detailsError =
            e.message ?? 'Failed to load working location transfer details';
      }
    } catch (_) {
      if (serial != _serial) return;
      if (!quiet) {
        _detailsStatus = DataUiStatus.error;
        _detailsError = employeeNetworkError;
      }
    } finally {
      notifyListeners();
    }
  }

  // ── Company (for the edit form) ───────────────────────────────────────────

  int? _fallbackCompanyId;

  /// The company whose locations the edit form lists when the route did not bring
  /// one: the user's first company. The details endpoint carries no company, so
  /// this is fetched on first use and kept. Null (after a toast) when it can't be
  /// loaded.
  Future<int?> loadFallbackCompanyId() async {
    final cached = _fallbackCompanyId;
    if (cached != null) return cached;
    try {
      final utils = await _repository.fetchStaticUtils();
      if (utils.companies.isNotEmpty) {
        return _fallbackCompanyId = utils.companies.first.id;
      }
      CustomToast.showToast(
        'No company is available for this transfer',
        type: ToastType.error,
      );
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to load the company',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(employeeNetworkError, type: ToastType.error);
    }
    return null;
  }

  // ── Mutations ─────────────────────────────────────────────────────────────

  Future<bool> updateTransfer(int id, WorkingLocationTransferFormData data) {
    return runMutation(
      id,
      () => _repository.updateTransfer(id, data),
      successMessage: 'Working location transfer updated successfully',
      failureMessage: 'Failed to update working location transfer',
    );
  }

  Future<bool> submitTransfer(int id) {
    return runMutation(
      id,
      () => _repository.submitTransfer(id),
      successMessage: 'Working location transfer submitted for approval',
      failureMessage: 'Failed to submit working location transfer',
    );
  }

  Future<bool> cancelTransfer(int id) {
    return runMutation(
      id,
      () => _repository.cancelTransfer(id),
      successMessage: 'Working location transfer cancelled',
      failureMessage: 'Failed to cancel working location transfer',
    );
  }

  /// Runs [action], toasts the outcome and, on success, re-fetches the record so
  /// the page never assumes what the server did.
  @protected
  Future<bool> runMutation(
    int id,
    Future<void> Function() action, {
    required String successMessage,
    required String failureMessage,
  }) async {
    var success = false;
    try {
      await action();
      CustomToast.showToast(successMessage, type: ToastType.success);
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(e.message ?? failureMessage, type: ToastType.error);
    } catch (_) {
      CustomToast.showToast(employeeNetworkError, type: ToastType.error);
    }
    // A refusal usually means the transfer changed under the user (HR submitted
    // or cancelled it), so the record is re-read either way.
    await fetchDetails(id, force: true, quiet: true);
    return success;
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  /// Clears every field. A subclass resets its own state first, then calls this
  /// so listeners are notified once.
  void resetState() {
    resetPermissions();
    _serial++;

    _detailsStatus = DataUiStatus.initial;
    _detailsError = null;
    _details = null;
    _fallbackCompanyId = null;

    notifyListeners();
  }
}

/// State for a single Employee Working Location Transfer Management details page.
/// Permissions (`view` / `update` / `cancel` / `submit`), the record and the
/// update / cancel / submit actions come from
/// [WorkingLocationTransferDetailsProviderBase]; this adds the `audit-view`
/// permission and the per-record audit history.
class EmployeeWorkingLocationTransferDetailsProvider
    extends WorkingLocationTransferDetailsProviderBase
    with EmployeeHistoryMixin {
  final EmployeeWorkingLocationTransferRepository _employeeRepository;

  EmployeeWorkingLocationTransferDetailsProvider({
    required EmployeeWorkingLocationTransferRepository repository,
  }) : _employeeRepository = repository,
       super(
         repository: repository,
         permissionFeature:
             PermissionFeature.employeeWorkingLocationTransferManagement,
         extraPermissionActions: const [PermissionAction.auditView],
       );

  bool get hasAuditViewPermission => granted(PermissionAction.auditView);

  @override
  Future<AuditHistoryByIdResponse<EmployeeHistoryByIdData>> requestHistoryById(
    String id,
  ) => _employeeRepository.fetchHistoryById(id);

  @override
  void resetState() {
    resetHistory();
    super.resetState();
  }
}

/// State for a single My Working Location Transfer Requests details page:
/// permissions (`view` / `update` / `cancel` / `submit`), the record and the
/// update / cancel / submit actions, all from
/// [WorkingLocationTransferDetailsProviderBase]. The self-service router has no
/// audit history, so there is nothing more.
class MyWorkingLocationTransferDetailsProvider
    extends WorkingLocationTransferDetailsProviderBase {
  MyWorkingLocationTransferDetailsProvider({
    required MyWorkingLocationTransferRepository repository,
  }) : super(
         repository: repository,
         permissionFeature: PermissionFeature.myWorkingLocationTransferRequests,
       );
}
