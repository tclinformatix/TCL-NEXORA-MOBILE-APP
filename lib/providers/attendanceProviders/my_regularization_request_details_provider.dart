import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/attendance/employee_regularization_models.dart';
import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/attendanceRepositories/my_regularization_request_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

class MyRegularizationRequestDetailsProvider extends SafeChangeNotifier {
  final MyRegularizationRequestRepository _repository;

  MyRegularizationRequestDetailsProvider({
    required MyRegularizationRequestRepository repository,
  }) : _repository = repository;

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  bool _hasViewPermission = false;
  bool _hasUpdatePermission = false;
  bool _hasDeletePermission = false;
  bool _hasSubmitPermission = false;
  bool _hasAuditViewPermission = false;

  DataUiStatus get permissionStatus => _permissionStatus;
  bool get hasViewPermission => _hasViewPermission;
  bool get hasUpdatePermission => _hasUpdatePermission;
  bool get hasDeletePermission => _hasDeletePermission;
  bool get hasSubmitPermission => _hasSubmitPermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;

  Future<void> checkPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();
    final permissionProvider = context.read<PermissionsProvider>();
    final results = await permissionProvider.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(
          PermissionFeature.attendanceRegularizationRequest,
          PermissionAction.view,
        ),
        PermissionCheckRequest(
          PermissionFeature.attendanceRegularizationRequest,
          PermissionAction.update,
        ),
        PermissionCheckRequest(
          PermissionFeature.attendanceRegularizationRequest,
          PermissionAction.delete,
        ),
        PermissionCheckRequest(
          PermissionFeature.attendanceRegularizationRequest,
          PermissionAction.submit,
        ),
        PermissionCheckRequest(
          PermissionFeature.attendanceRegularizationRequest,
          PermissionAction.auditView,
        ),
      ],
      userId:
          permissionProvider.loadedUserId ??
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
        case PermissionAction.submit:
          _hasSubmitPermission = result.allowed;
          break;
        case PermissionAction.auditView:
          _hasAuditViewPermission = result.allowed;
          break;
      }
    }
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  String? _utilsError;
  Map<String, String> _attendanceChoices = const {};
  Map<String, String> _statusChoices = const {};

  DataUiStatus get utilsStatus => _utilsStatus;
  String? get utilsError => _utilsError;
  Map<String, String> get attendanceChoices => _attendanceChoices;
  Map<String, String> get statusChoices => _statusChoices;

  Future<void> fetchUtils({bool force = false}) async {
    if (!force &&
        (_utilsStatus == DataUiStatus.loading ||
            _utilsStatus == DataUiStatus.loaded)) {
      return;
    }
    _utilsStatus = DataUiStatus.loading;
    _utilsError = null;
    notifyListeners();
    try {
      final result = await _repository.fetchStaticUtils();
      _attendanceChoices = result.attendanceChoices;
      _statusChoices = result.statusChoices;
      _utilsStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load regularization choices';
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError =
          'Network error. Please check your connection and try again.';
    } finally {
      notifyListeners();
    }
  }

  DataUiStatus _detailsStatus = DataUiStatus.initial;
  String? _detailsError;
  EmployeeRegularizationDetailModel? _details;

  DataUiStatus get detailsStatus => _detailsStatus;
  String? get detailsError => _detailsError;
  EmployeeRegularizationDetailModel? get details => _details;

  Future<void> fetchDetails(int id, {bool force = false}) async {
    if (!force && _detailsStatus == DataUiStatus.loading) return;
    _detailsStatus = DataUiStatus.loading;
    _detailsError = null;
    notifyListeners();
    try {
      _details = await _repository.fetchDetails(id);
      _detailsStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _details = null;
      _detailsStatus = DataUiStatus.error;
      _detailsError = e.message ?? 'Failed to load regularization details';
    } catch (_) {
      _details = null;
      _detailsStatus = DataUiStatus.error;
      _detailsError =
          'Network error. Please check your connection and try again.';
    } finally {
      notifyListeners();
    }
  }

  Future<bool> updateRequest(int id, Map<String, dynamic> data) async {
    try {
      await _repository.updateRequest(id, data);
      CustomToast.showToast(
        'Regularization request updated successfully',
        type: ToastType.success,
      );
      await fetchDetails(id, force: true);
      return true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to update regularization request',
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

  Future<bool> deleteRequest(int id) async {
    try {
      final message = await _repository.deleteRequest(id);
      CustomToast.showToast(message, type: ToastType.success);
      return true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to delete regularization request',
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

  Future<bool> submitRequest(int id) async {
    try {
      await _repository.submitRequest(id);
      CustomToast.showToast(
        'Regularization request submitted successfully',
        type: ToastType.success,
      );
      await fetchDetails(id, force: true);
      return true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to submit regularization request',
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

  AuditHistoryByIdResponse<EmployeeRegularizationHistoryDataModel>?
  _historyById;
  DataUiStatus _historyByIdStatus = DataUiStatus.initial;
  String? _historyByIdError;

  AuditHistoryByIdResponse<EmployeeRegularizationHistoryDataModel>?
  get historyById => _historyById;
  DataUiStatus get historyByIdStatus => _historyByIdStatus;
  String? get historyByIdError => _historyByIdError;

  Future<void> fetchHistoryById(int id, {bool force = false}) async {
    if (!force &&
        (_historyByIdStatus == DataUiStatus.loading ||
            _historyByIdStatus == DataUiStatus.loaded)) {
      return;
    }
    _historyByIdStatus = DataUiStatus.loading;
    _historyByIdError = null;
    notifyListeners();
    try {
      _historyById = await _repository.fetchHistoryById(id);
      _historyByIdStatus = _historyById!.history.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (e) {
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError = e.message ?? 'Failed to load audit history';
    } catch (_) {
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError =
          'Network error. Please check your connection and try again.';
    } finally {
      notifyListeners();
    }
  }

  void resetState() {
    _permissionStatus = DataUiStatus.initial;
    _hasViewPermission = false;
    _hasUpdatePermission = false;
    _hasDeletePermission = false;
    _hasSubmitPermission = false;
    _hasAuditViewPermission = false;
    _utilsStatus = DataUiStatus.initial;
    _utilsError = null;
    _attendanceChoices = const {};
    _statusChoices = const {};
    _detailsStatus = DataUiStatus.initial;
    _detailsError = null;
    _details = null;
    _historyById = null;
    _historyByIdStatus = DataUiStatus.initial;
    _historyByIdError = null;
    notifyListeners();
  }
}
