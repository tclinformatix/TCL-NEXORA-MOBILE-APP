import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/attendance/holiday_models.dart';
import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/attendanceRepositories/holiday_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

class CompanyHolidayDetailsProvider extends SafeChangeNotifier {
  final HolidayRepository _repository;

  CompanyHolidayDetailsProvider({required HolidayRepository repository})
    : _repository = repository;

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  DataUiStatus _detailsStatus = DataUiStatus.initial;
  DataUiStatus _historyStatus = DataUiStatus.initial;
  String? _detailsError;
  String? _historyError;
  CompanyHolidayDetailModel? _details;
  AuditHistoryByIdResponse<CompanyHolidayHistoryData>? _history;

  bool _hasViewPermission = false;
  bool _hasUpdatePermission = false;
  bool _hasDeletePermission = false;
  bool _hasAuditViewPermission = false;

  DataUiStatus get permissionStatus => _permissionStatus;
  DataUiStatus get detailsStatus => _detailsStatus;
  DataUiStatus get historyStatus => _historyStatus;
  String? get detailsError => _detailsError;
  String? get historyError => _historyError;
  CompanyHolidayDetailModel? get details => _details;
  AuditHistoryByIdResponse<CompanyHolidayHistoryData>? get history => _history;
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
    final permissionProvider = context.read<PermissionsProvider>();
    final results = await permissionProvider.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(
          PermissionFeature.companyHoliday,
          PermissionAction.view,
        ),
        for (final action in const [
          PermissionAction.update,
          PermissionAction.delete,
        ])
          PermissionCheckRequest(PermissionFeature.company, action),
        PermissionCheckRequest(
          PermissionFeature.companyHoliday,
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
        case PermissionAction.update:
          _hasUpdatePermission = result.allowed;
        case PermissionAction.delete:
          _hasDeletePermission = result.allowed;
        case PermissionAction.auditView:
          _hasAuditViewPermission = result.allowed;
      }
    }
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  Future<void> fetchDetails(int id, {bool force = false}) async {
    if (!force && _detailsStatus == DataUiStatus.loading) return;
    _detailsStatus = DataUiStatus.loading;
    _detailsError = null;
    notifyListeners();
    try {
      _details = await _repository.fetchCompanyHolidayDetails(id);
      _detailsStatus = DataUiStatus.loaded;
    } on ApiException catch (error) {
      _detailsStatus = DataUiStatus.error;
      _detailsError = error.message ?? 'Failed to load holiday details';
    } catch (_) {
      _detailsStatus = DataUiStatus.error;
      _detailsError =
          'Network error. Please check your connection and try again.';
    }
    notifyListeners();
  }

  Future<bool> updateHoliday(int id, Map<String, dynamic> data) async {
    try {
      await _repository.updateCompanyHoliday(id, data);
      CustomToast.showToast(
        'Company holiday updated successfully',
        type: ToastType.success,
      );
      await fetchDetails(id, force: true);
      return true;
    } on ApiException catch (error) {
      CustomToast.showToast(
        error.message ?? 'Failed to update company holiday',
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

  Future<bool> deleteHoliday(int id) async {
    try {
      await _repository.deleteCompanyHoliday(id);
      CustomToast.showToast(
        'Company holiday deleted successfully',
        type: ToastType.success,
      );
      return true;
    } on ApiException catch (error) {
      CustomToast.showToast(
        error.message ?? 'Failed to delete company holiday',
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

  Future<void> fetchHistory(int id, {bool force = false}) async {
    if (!force && _historyStatus == DataUiStatus.loading) return;
    _historyStatus = DataUiStatus.loading;
    _historyError = null;
    notifyListeners();
    try {
      _history = await _repository.fetchCompanyHolidayHistory(id);
      _historyStatus = _history!.history.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (error) {
      _historyStatus = DataUiStatus.error;
      _historyError = error.message ?? 'Failed to load holiday history';
    } catch (_) {
      _historyStatus = DataUiStatus.error;
      _historyError =
          'Network error. Please check your connection and try again.';
    }
    notifyListeners();
  }

  void resetState() {
    _permissionStatus = DataUiStatus.initial;
    _detailsStatus = DataUiStatus.initial;
    _historyStatus = DataUiStatus.initial;
    _detailsError = null;
    _historyError = null;
    _details = null;
    _history = null;
    _hasViewPermission = false;
    _hasUpdatePermission = false;
    _hasDeletePermission = false;
    _hasAuditViewPermission = false;
    notifyListeners();
  }
}
