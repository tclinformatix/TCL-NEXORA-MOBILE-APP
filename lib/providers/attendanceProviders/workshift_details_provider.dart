import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/attendance/workshifts_models.dart';
import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/attendanceRepositories/workshifts_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

class WorkshiftDetailsProvider extends SafeChangeNotifier {
  final WorkshiftsRepository _repository;

  WorkshiftDetailsProvider({required WorkshiftsRepository repository}) : _repository = repository;

  // ── Permissions ───────────────────────────────────────────────────────────

  // Tracked separately from `_detailsStatus` etc. so the screen can tell
  // "still checking permission" apart from "checked, and denied" — without
  // it, `hasViewPermission` defaults to false and the no-permission view
  // flashes before the (forced, so never cache-instant) permission check
  // resolves.
  DataUiStatus _permissionStatus = DataUiStatus.initial;
  DataUiStatus get permissionStatus => _permissionStatus;

  bool _hasViewPermission = false;
  bool _hasUpdatePermission = false;
  bool _hasDeletePermission = false;
  bool _hasAuditViewPermission = false;
  bool _hasAuditViewModelPermission = false;

  bool get hasViewPermission => _hasViewPermission;
  bool get hasUpdatePermission => _hasUpdatePermission;
  bool get hasDeletePermission => _hasDeletePermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;
  bool get hasAuditViewModelPermission => _hasAuditViewModelPermission;

  Future<void> checkPermissions({required BuildContext context, bool forceRefresh = false}) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();

    final permissionProvider = context.read<PermissionsProvider>();

    final results = await permissionProvider.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(PermissionFeature.workshifts, PermissionAction.view),
        PermissionCheckRequest(PermissionFeature.workshifts, PermissionAction.update),
        PermissionCheckRequest(PermissionFeature.workshifts, PermissionAction.delete),
        PermissionCheckRequest(PermissionFeature.workshifts, PermissionAction.auditView),
        PermissionCheckRequest(PermissionFeature.workshifts, PermissionAction.auditViewModel),
      ],
      userId: permissionProvider.loadedUserId ?? context.read<AuthProvider>().currentUser!.username,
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
        case PermissionAction.auditViewModel:
          _hasAuditViewModelPermission = result.allowed;
          break;
      }
    }
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  // ── Details ───────────────────────────────────────────────────────────────

  DataUiStatus _detailsStatus = DataUiStatus.initial;
  String? _detailsError;
  WorkshiftDetailModel? _details;

  DataUiStatus get detailsStatus => _detailsStatus;
  String? get detailsError => _detailsError;
  WorkshiftDetailModel? get details => _details;

  Future<void> fetchDetails(int id, {bool force = false}) async {
    if (!force && _detailsStatus == DataUiStatus.loading) return;

    _detailsStatus = DataUiStatus.loading;
    _detailsError = null;
    notifyListeners();

    try {
      _details = await _repository.fetchWorkshiftDetail(id);
      _detailsStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _detailsStatus = DataUiStatus.error;
      _detailsError = e.message ?? 'Failed to load workshift details';
    } catch (_) {
      _detailsStatus = DataUiStatus.error;
      _detailsError = 'Network error. Please check your connection and try again.';
    } finally {
      notifyListeners();
    }
  }

  Future<bool> updateWorkshift(int id, Map<String, dynamic> data) async {
    bool success = false;
    try {
      await _repository.updateWorkshift(id, data);
      CustomToast.showToast('Workshift updated successfully', type: ToastType.success);
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(e.message ?? 'Failed to update workshift', type: ToastType.error);
    } catch (_) {
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
    }
    if (success) await fetchDetails(id, force: true);
    return success;
  }

  Future<bool> deleteWorkshift(int id) async {
    bool success = false;
    try {
      final message = await _repository.deleteWorkshift(id);
      CustomToast.showToast(message ?? 'Workshift deleted successfully', type: ToastType.success);
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(e.message ?? 'Failed to delete workshift', type: ToastType.error);
    } catch (_) {
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
    }
    return success;
  }

  // ── Assigned Employees ────────────────────────────────────────────────────

  DataUiStatus _employeesStatus = DataUiStatus.initial;
  String? _employeesError;
  List<WorkshiftEmployeeModel> _employees = const [];
  String? _employeesSearchQuery;
  int? _employeesCurrentPage;
  int? _employeesTotalPages;
  int _employeesPageSize = 20;

  DataUiStatus get employeesStatus => _employeesStatus;
  String? get employeesError => _employeesError;
  List<WorkshiftEmployeeModel> get employees => _employees;
  int? get employeesCurrentPage => _employeesCurrentPage;
  int? get employeesTotalPages => _employeesTotalPages;
  int get employeesPageSize => _employeesPageSize;

  bool get employeesCanGoPrevious => _employeesCurrentPage != null && _employeesCurrentPage! > 1;
  bool get employeesCanGoNext =>
      _employeesCurrentPage != null && _employeesTotalPages != null && _employeesCurrentPage! < _employeesTotalPages!;

  Future<void> fetchEmployees(int workshiftId, {int? page}) async {
    if (_employeesStatus == DataUiStatus.loading) return;
    _employeesStatus = DataUiStatus.loading;
    _employeesError = null;
    notifyListeners();

    try {
      final response = await _repository.fetchWorkshiftEmployees(
        workshiftId: workshiftId,
        search: _employeesSearchQuery,
        page: page,
        pageSize: _employeesPageSize,
      );
      _employees = response.results;
      _employeesCurrentPage = response.currentPage;
      _employeesTotalPages = response.totalPages;
      _employeesStatus = response.results.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
    } on ApiException catch (e) {
      _employeesStatus = DataUiStatus.error;
      _employeesError = e.message ?? 'Failed to load assigned employees';
    } catch (_) {
      _employeesStatus = DataUiStatus.error;
      _employeesError = 'Network error. Please check your connection and try again.';
    } finally {
      notifyListeners();
    }
  }

  Future<void> searchEmployees(int workshiftId, String query) async {
    _employeesSearchQuery = query.isEmpty ? null : query;
    await fetchEmployees(workshiftId);
  }

  Future<void> goToFirstEmployeesPage(int workshiftId) async {
    if (_employeesCurrentPage == 1) return;
    await fetchEmployees(workshiftId, page: 1);
  }

  Future<void> goToPreviousEmployeesPage(int workshiftId) async {
    if (!employeesCanGoPrevious) return;
    await fetchEmployees(workshiftId, page: _employeesCurrentPage! - 1);
  }

  Future<void> goToNextEmployeesPage(int workshiftId) async {
    if (!employeesCanGoNext) return;
    await fetchEmployees(workshiftId, page: _employeesCurrentPage! + 1);
  }

  Future<void> goToLastEmployeesPage(int workshiftId) async {
    if (_employeesCurrentPage == _employeesTotalPages) return;
    await fetchEmployees(workshiftId, page: _employeesTotalPages);
  }

  Future<void> jumpToEmployeesPage(int workshiftId, int page) async {
    if (_employeesTotalPages == null || page < 1 || page > _employeesTotalPages!) return;
    await fetchEmployees(workshiftId, page: page);
  }

  Future<void> changeEmployeesPageSize(int workshiftId, int pageSize) async {
    if (_employeesPageSize == pageSize) return;
    _employeesPageSize = pageSize;
    notifyListeners();
    await fetchEmployees(workshiftId, page: 1);
  }

  // ── History ───────────────────────────────────────────────────────────────

  AuditHistoryByIdResponse<WorkshiftsHistoryByIdData>? _historyById;
  DataUiStatus _historyByIdStatus = DataUiStatus.initial;
  String? _historyByIdError;

  AuditHistoryByIdResponse<WorkshiftsHistoryByIdData>? get historyById => _historyById;
  DataUiStatus get historyByIdStatus => _historyByIdStatus;
  String? get historyByIdError => _historyByIdError;

  Future<void> fetchHistoryById(int id, {bool force = false}) async {
    if (!force && (_historyByIdStatus == DataUiStatus.loading || _historyByIdStatus == DataUiStatus.loaded)) {
      return;
    }

    _historyByIdStatus = DataUiStatus.loading;
    _historyByIdError = null;
    notifyListeners();

    try {
      final result = await _repository.fetchHistoryById(id);
      _historyById = result;
      _historyByIdStatus = result.history.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
    } on ApiException catch (e) {
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError = e.message ?? 'Failed to load history';
    } catch (_) {
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError = 'Network error. Please check your connection and try again.';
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
    _hasAuditViewModelPermission = false;

    _detailsStatus = DataUiStatus.initial;
    _detailsError = null;
    _details = null;

    _employeesStatus = DataUiStatus.initial;
    _employeesError = null;
    _employees = const [];
    _employeesSearchQuery = null;
    _employeesCurrentPage = null;
    _employeesTotalPages = null;

    _historyById = null;
    _historyByIdStatus = DataUiStatus.initial;
    _historyByIdError = null;

    notifyListeners();
  }
}
