import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/leaveManagement/my_encashment_request_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/leaveManagementRepositories/encashment_request_repository_base.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// State shared by the two encashment details pages (My Encashment Requests and
/// Employee Encashment Management): its own permission check, the record and
/// the three actions the docs reserve for the details page — update, submit and
/// cancel (each also gated on the response's `can_*` flag).
///
/// A subclass names the permission feature, may ask for extra permission actions
/// (read them with [hasPermission]) and says how to load the encashment summary
/// the edit form validates against.
abstract class EncashmentRequestDetailsProviderBase extends SafeChangeNotifier {
  final EncashmentRequestRepositoryBase _repository;
  final String _permissionFeature;
  final List<String> _permissionActions;

  EncashmentRequestDetailsProviderBase({
    required EncashmentRequestRepositoryBase repository,
    required String permissionFeature,
    List<String> extraPermissionActions = const [],
  }) : _repository = repository,
       _permissionFeature = permissionFeature,
       _permissionActions = [
         PermissionAction.view,
         PermissionAction.update,
         PermissionAction.cancel,
         PermissionAction.submit,
         ...extraPermissionActions,
       ];

  // ── Permissions ───────────────────────────────────────────────────────────

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  final Map<String, bool> _permissions = {};

  DataUiStatus get permissionStatus => _permissionStatus;
  String get permissionFeature => _permissionFeature;

  bool hasPermission(String action) => _permissions[action] ?? false;
  bool get hasViewPermission => hasPermission(PermissionAction.view);
  bool get hasUpdatePermission => hasPermission(PermissionAction.update);
  bool get hasCancelPermission => hasPermission(PermissionAction.cancel);
  bool get hasSubmitPermission => hasPermission(PermissionAction.submit);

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
  MyEncashmentDetailModel? _details;

  DataUiStatus get detailsStatus => _detailsStatus;
  String? get detailsError => _detailsError;
  MyEncashmentDetailModel? get details => _details;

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
      _detailsError = e.message ?? 'Failed to load encashment request details';
    } catch (_) {
      _detailsStatus = DataUiStatus.error;
      _detailsError =
          'Network error. Please check your connection and try again.';
    } finally {
      notifyListeners();
    }
  }

  // ── Edit form data ────────────────────────────────────────────────────────

  /// The encashment summary the edit form validates against. Must pass the
  /// request's id so the backend doesn't count it against itself, and the year
  /// it was raised in. Throws [ApiException] for the form to display.
  Future<MyEncashableModel> fetchEncashableForEdit(
    MyEncashmentDetailModel details,
  );

  // ── Mutations ─────────────────────────────────────────────────────────────

  Future<bool> updateRequest(
    int id, {
    required int numberOfDays,
    required String employeeComments,
  }) {
    return _runMutation(
      id,
      () => _repository.updateRequest(
        requestId: id,
        numberOfDays: numberOfDays,
        employeeComments: employeeComments,
      ),
      successMessage: 'Encashment request updated successfully',
      failureMessage: 'Failed to update encashment request',
    );
  }

  Future<bool> submitRequest(int id) {
    return _runMutation(
      id,
      () => _repository.submitRequest(id),
      successMessage: 'Encashment request submitted for approval',
      failureMessage: 'Failed to submit encashment request',
    );
  }

  Future<bool> cancelRequest(int id) {
    return _runMutation(
      id,
      () => _repository.cancelRequest(id),
      successMessage: 'Encashment request cancelled successfully',
      failureMessage: 'Failed to cancel encashment request',
    );
  }

  /// Runs [action], toasts the outcome and, on success, re-fetches the record
  /// so the page never assumes what the server did.
  Future<bool> _runMutation(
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
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    if (success) await fetchDetails(id, force: true);
    return success;
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  /// Clears every field. A subclass resets its own state first, then calls this
  /// so listeners are notified once.
  void resetState() {
    _permissionStatus = DataUiStatus.initial;
    _permissions.clear();

    _detailsStatus = DataUiStatus.initial;
    _detailsError = null;
    _details = null;

    notifyListeners();
  }
}
