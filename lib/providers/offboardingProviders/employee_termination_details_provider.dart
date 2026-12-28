
import '../../models/audit_history_models.dart';
import '../../models/offboarding/offboarding_common_models.dart';
import '../../models/offboarding/termination_models.dart';
import '../../repositories/offboardingRepositories/employee_termination_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import 'offboarding_history_mixin.dart';
import 'offboarding_messages.dart';
import 'offboarding_permissions_mixin.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// State for a single Employee Termination Management details page: its own
/// permission check, the record, the update / cancel / submit actions the web
/// reserves for the details page (each also gated on the response's `can_*`
/// flag) and the per-record audit history.
class EmployeeTerminationDetailsProvider extends SafeChangeNotifier
    with OffboardingPermissionsMixin, OffboardingHistoryMixin {
  final EmployeeTerminationRepository _repository;

  EmployeeTerminationDetailsProvider({
    required EmployeeTerminationRepository repository,
  }) : _repository = repository;

  // ── Permissions ───────────────────────────────────────────────────────────

  @override
  String get permissionFeature =>
      PermissionFeature.employeeTerminationManagement;

  @override
  List<String> get permissionActions => const [
    PermissionAction.view,
    PermissionAction.update,
    PermissionAction.cancel,
    PermissionAction.submit,
    PermissionAction.auditView,
  ];

  bool get hasViewPermission => hasPermission(PermissionAction.view);
  bool get hasUpdatePermission => hasPermission(PermissionAction.update);
  bool get hasCancelPermission => hasPermission(PermissionAction.cancel);
  bool get hasSubmitPermission => hasPermission(PermissionAction.submit);
  bool get hasAuditViewPermission => hasPermission(PermissionAction.auditView);

  // ── Details ───────────────────────────────────────────────────────────────

  DataUiStatus _detailsStatus = DataUiStatus.initial;

  /// Bumped by every load and by [resetState]: a reply for an older one (a
  /// row picked before the current one in a master-detail pane) is dropped.
  int _serial = 0;
  String? _detailsError;
  TerminationDetailModel? _details;

  DataUiStatus get detailsStatus => _detailsStatus;
  String? get detailsError => _detailsError;
  TerminationDetailModel? get details => _details;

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
        _detailsError = e.message ?? 'Failed to load termination details';
      }
    } catch (_) {
      if (serial != _serial) return;
      if (!quiet) {
        _detailsStatus = DataUiStatus.error;
        _detailsError = offboardingNetworkError;
      }
    } finally {
      notifyListeners();
    }
  }

  // ── Choices (for the edit form) ───────────────────────────────────────────

  TerminationChoices? _choices;

  /// The type / reason / initiated-by choices the edit form offers. The details
  /// endpoint has no utils of its own, so they are fetched on first use and kept.
  /// Null (after a toast) when they can't be loaded.
  Future<TerminationChoices?> loadChoices() async {
    final cached = _choices;
    if (cached != null) return cached;
    try {
      final utils = await _repository.fetchStaticUtils();
      return _choices = utils.choices;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to load termination options',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(offboardingNetworkError, type: ToastType.error);
    }
    return null;
  }

  // ── Mutations ─────────────────────────────────────────────────────────────

  Future<bool> updateTermination(int id, TerminationFormData data) {
    return _runMutation(
      id,
      () => _repository.updateTermination(id, data),
      successMessage: 'Termination updated successfully',
      failureMessage: 'Failed to update termination',
    );
  }

  Future<bool> submitTermination(int id) {
    return _runMutation(
      id,
      () => _repository.submitTermination(id),
      successMessage: 'Termination submitted for approval',
      failureMessage: 'Failed to submit termination',
    );
  }

  Future<bool> cancelTermination(int id) {
    return _runMutation(
      id,
      () => _repository.cancelTermination(id),
      successMessage: 'Termination cancelled',
      failureMessage: 'Failed to cancel termination',
    );
  }

  /// Runs [action], toasts the outcome and re-fetches the record so the page never
  /// assumes what the server did — a refusal usually means the termination changed
  /// under the user, so it is re-read either way.
  Future<bool> _runMutation(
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
      CustomToast.showToast(offboardingNetworkError, type: ToastType.error);
    }
    await fetchDetails(id, force: true, quiet: true);
    return success;
  }

  // ── Audit history by id ───────────────────────────────────────────────────

  @override
  Future<AuditHistoryByIdResponse<OffboardingHistoryByIdData>>
  requestHistoryById(int id) => _repository.fetchHistoryById(id);

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetState() {
    resetPermissions();
    _serial++;
    resetHistory();

    _detailsStatus = DataUiStatus.initial;
    _detailsError = null;
    _details = null;
    _choices = null;

    notifyListeners();
  }
}
