import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/leaveManagement/my_encashment_request_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/leaveManagementRepositories/my_encashment_request_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';

/// State for a single My Encashment Request's details page: its own permission
/// check, the record, and the three actions the doc reserves for this page —
/// update, submit and cancel (each also gated on the response's `can_*` flag).
class MyEncashmentRequestDetailsProvider extends ChangeNotifier {
  final MyEncashmentRequestRepository _repository;

  MyEncashmentRequestDetailsProvider({
    required MyEncashmentRequestRepository repository,
  }) : _repository = repository;

  // ── Permissions ───────────────────────────────────────────────────────────

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  bool _hasViewPermission = false;
  bool _hasUpdatePermission = false;
  bool _hasCancelPermission = false;
  bool _hasSubmitPermission = false;

  DataUiStatus get permissionStatus => _permissionStatus;
  bool get hasViewPermission => _hasViewPermission;
  bool get hasUpdatePermission => _hasUpdatePermission;
  bool get hasCancelPermission => _hasCancelPermission;
  bool get hasSubmitPermission => _hasSubmitPermission;

  Future<void> checkPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();

    final permissionsProvider = context.read<PermissionsProvider>();
    const feature = PermissionFeature.myEncashmentRequests;
    final results = await permissionsProvider.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(feature, PermissionAction.view),
        PermissionCheckRequest(feature, PermissionAction.update),
        PermissionCheckRequest(feature, PermissionAction.cancel),
        PermissionCheckRequest(feature, PermissionAction.submit),
      ],
      userId:
          permissionsProvider.loadedUserId ??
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
        case PermissionAction.cancel:
          _hasCancelPermission = result.allowed;
          break;
        case PermissionAction.submit:
          _hasSubmitPermission = result.allowed;
          break;
      }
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

  /// The encashment summary the edit form validates against. Passes the
  /// request's id so the backend doesn't count it against itself, and the year
  /// it was raised in. Throws [ApiException] for the form to display.
  Future<MyEncashableModel> fetchEncashableForEdit(
    MyEncashmentDetailModel details,
  ) {
    return _repository.fetchEncashable(
      year: details.year,
      encashmentId: details.id,
    );
  }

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

  void resetState() {
    _permissionStatus = DataUiStatus.initial;
    _hasViewPermission = false;
    _hasUpdatePermission = false;
    _hasCancelPermission = false;
    _hasSubmitPermission = false;

    _detailsStatus = DataUiStatus.initial;
    _detailsError = null;
    _details = null;

    notifyListeners();
  }
}
