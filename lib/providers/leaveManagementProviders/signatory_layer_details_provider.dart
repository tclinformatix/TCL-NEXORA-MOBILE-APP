import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/leaveManagement/signatory_layer_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/leaveManagementRepositories/signatory_layer_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

class SignatoryLayerDetailsProvider extends SafeChangeNotifier {
  final SignatoryLayerRepository _repository;

  SignatoryLayerDetailsProvider({required SignatoryLayerRepository repository})
    : _repository = repository;

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  bool _hasViewPermission = false;
  bool _hasUpdatePermission = false;
  bool _hasDeletePermission = false;
  bool _hasAuditViewPermission = false;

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
          PermissionCheckRequest(PermissionFeature.signatoryLayers, action),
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

  DataUiStatus _detailsStatus = DataUiStatus.initial;
  String? _detailsError;
  SignatoryLayerDetailModel? _details;

  DataUiStatus get detailsStatus => _detailsStatus;
  String? get detailsError => _detailsError;
  SignatoryLayerDetailModel? get details => _details;

  Future<void> fetchDetails(int id, {bool force = false}) async {
    if (!force && _detailsStatus == DataUiStatus.loading) return;
    _detailsStatus = DataUiStatus.loading;
    _detailsError = null;
    notifyListeners();
    try {
      _details = await _repository.fetchDetail(id);
      _detailsStatus = DataUiStatus.loaded;
    } on ApiException catch (error) {
      _detailsStatus = DataUiStatus.error;
      _detailsError = error.message ?? 'Failed to load signatory layer details';
    } catch (_) {
      _detailsStatus = DataUiStatus.error;
      _detailsError =
          'Network error. Please check your connection and try again.';
    } finally {
      notifyListeners();
    }
  }

  Future<bool> updateLayer(int id, Map<String, dynamic> data) async {
    try {
      await _repository.update(id, data);
      CustomToast.showToast(
        'Signatory layer updated successfully',
        type: ToastType.success,
      );
      await fetchDetails(id, force: true);
      return true;
    } on ApiException catch (error) {
      CustomToast.showToast(
        error.message ?? 'Failed to update signatory layer',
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

  Future<bool> deleteLayer(int id) async {
    try {
      await _repository.delete(id);
      CustomToast.showToast(
        'Signatory layer deleted successfully',
        type: ToastType.success,
      );
      return true;
    } on ApiException catch (error) {
      CustomToast.showToast(
        error.message ?? 'Failed to delete signatory layer',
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

  DataUiStatus _historyStatus = DataUiStatus.initial;
  String? _historyError;
  AuditHistoryByIdResponse<SignatoryLayerHistoryByIdData>? _historyById;

  DataUiStatus get historyStatus => _historyStatus;
  String? get historyError => _historyError;
  AuditHistoryByIdResponse<SignatoryLayerHistoryByIdData>? get historyById =>
      _historyById;

  Future<void> fetchHistoryById(int id, {bool force = false}) async {
    if (!force && _historyStatus == DataUiStatus.loading) return;
    _historyStatus = DataUiStatus.loading;
    _historyError = null;
    notifyListeners();
    try {
      _historyById = await _repository.fetchHistoryById(id);
      _historyStatus = _historyById!.history.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (error) {
      _historyById = null;
      _historyStatus = DataUiStatus.error;
      _historyError = error.message ?? 'Failed to load history';
    } catch (_) {
      _historyById = null;
      _historyStatus = DataUiStatus.error;
      _historyError =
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
    _hasAuditViewPermission = false;
    _detailsStatus = DataUiStatus.initial;
    _detailsError = null;
    _details = null;
    _historyStatus = DataUiStatus.initial;
    _historyError = null;
    _historyById = null;
    notifyListeners();
  }
}
