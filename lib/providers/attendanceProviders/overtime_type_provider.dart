import 'package:dio/dio.dart' show CancelToken;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/attendance/overtime_models.dart';
import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/attendanceRepositories/overtime_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../../routes/navigation_restorable.dart';
import '../common/paged_list.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

class OvertimeTypeProvider extends SafeChangeNotifier
    implements NavigationRestorable {
  final OvertimeRepository _repository;

  OvertimeTypeProvider({required OvertimeRepository repository})
    : _repository = repository;

  // ── Permissions ───────────────────────────────────────────────────────────

  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;
  bool _hasUpdatePermission = false;
  bool _hasDeletePermission = false;
  bool _hasAuditViewPermission = false;
  bool _hasAuditViewModelPermission = false;
  DataUiStatus _actionPermissionStatus = DataUiStatus.initial;

  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;
  bool get hasUpdatePermission => _hasUpdatePermission;
  bool get hasDeletePermission => _hasDeletePermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;
  bool get hasAuditViewModelPermission => _hasAuditViewModelPermission;
  DataUiStatus get actionPermissionStatus => _actionPermissionStatus;

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _actionPermissionStatus = DataUiStatus.loading;
    notifyListeners();
    final permissionProvider = context.read<PermissionsProvider>();

    final results = await permissionProvider.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(
          PermissionFeature.overtimeType,
          PermissionAction.view,
        ),
        PermissionCheckRequest(
          PermissionFeature.overtimeType,
          PermissionAction.create,
        ),
        PermissionCheckRequest(
          PermissionFeature.overtimeType,
          PermissionAction.update,
        ),
        PermissionCheckRequest(
          PermissionFeature.overtimeType,
          PermissionAction.delete,
        ),
        PermissionCheckRequest(
          PermissionFeature.overtimeType,
          PermissionAction.auditView,
        ),
        PermissionCheckRequest(
          PermissionFeature.overtimeType,
          PermissionAction.auditViewModel,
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
        case PermissionAction.create:
          _hasCreatePermission = result.allowed;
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
    _actionPermissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  // ── Statuses / errors ─────────────────────────────────────────────────────

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  DataUiStatus _historyByIdStatus = DataUiStatus.initial;

  String? _utilsError;
  String? _historyByIdError;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get listStatus => list.status;
  DataUiStatus get historyByIdStatus => _historyByIdStatus;

  String? get utilsError => _utilsError;
  String? get listError => list.error;
  String? get historyByIdError => _historyByIdError;

  // ── Company filter ────────────────────────────────────────────────────────

  List<OvertimeCompanyModel> _companies = const [];
  int? _selectedCompanyId;

  List<OvertimeCompanyModel> get companies => _companies;
  int? get selectedCompanyId => _selectedCompanyId;

  OvertimeCompanyModel? get selectedCompany {
    final id = _selectedCompanyId;
    if (id == null) return null;
    for (final c in _companies) {
      if (c.id == id) return c;
    }
    return null;
  }

  Map<String, String> _calculationTypes = const {};
  Map<String, String> get calculationTypes => _calculationTypes;
  List<KeyLabelOption> get calculationTypeOptions =>
      keyLabelOptionsFromMap(_calculationTypes);

  // ── List data ─────────────────────────────────────────────────────────────

  late final list = PagedList<OvertimeTypeListItemModel>(
    fetch: _fetchPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load overtime types',
  );
  List<OvertimeTypeListItemModel> get overtimeTypes => list.items;

  String? _searchQuery;

  // ── History ───────────────────────────────────────────────────────────────

  AuditHistoryByIdResponse<OvertimeTypeHistoryByIdData>? _historyById;
  AuditHistoryByIdResponse<OvertimeTypeHistoryByIdData>? get historyById =>
      _historyById;

  // ── Utils / company selection ────────────────────────────────────────────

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
      final staticUtils = await _repository.fetchOvertimeTypeUtils(
        static_: true,
      );
      _companies = staticUtils.companies;
      _calculationTypes = staticUtils.calculationTypes;

      if (_selectedCompanyId == null && _companies.isNotEmpty) {
        _selectedCompanyId = _companies.first.id;
      }

      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();

      if (_selectedCompanyId != null) {
        await fetchOvertimeTypes();
      }
    } on ApiException catch (e) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load companies';
      notifyListeners();
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> selectCompany(int? id) async {
    if (id == _selectedCompanyId) return;
    _selectedCompanyId = id;
    clearHistoryById();
    notifyListeners();

    if (id != null) {
      await fetchOvertimeTypes();
    } else {
      list.reset();
      notifyListeners();
    }
  }

  Future<void> resetFilters() async {
    _searchQuery = null;
    final firstCompany = _companies.firstOrNull;
    _selectedCompanyId = firstCompany?.id;
    notifyListeners();

    if (_selectedCompanyId != null) {
      await fetchOvertimeTypes();
    }
  }

  // ── Search ────────────────────────────────────────────────────────────────

  Future<void> handleSearch(String query) async {
    _searchQuery = query.isEmpty ? null : query;
    await fetchOvertimeTypes();
  }

  Future<void> clearSearch() async {
    _searchQuery = null;
    await fetchOvertimeTypes();
  }

  // ── Pagination ────────────────────────────────────────────────────────────

  // ── List CRUD ─────────────────────────────────────────────────────────────

  /// Reads the list from the start, with the filters in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetchOvertimeTypes({bool silent = false}) async {
    if (_selectedCompanyId == null) return;
    await list.refresh(silent: silent);
  }

  Future<PageResult<OvertimeTypeListItemModel>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final response = await _repository.fetchOvertimeTypes(
      companyId: _selectedCompanyId!,
      page: page,
      search: _searchQuery,
      pageSize: pageSize,
      cancelToken: cancel,
    );
    return (
      items: response.results,
      count: response.count,
      totalPages: response.totalPages,
    );
  }

  Future<bool> createOvertimeType(Map<String, dynamic> data) async {
    bool success = false;
    try {
      await _repository.createOvertimeType(data);
      CustomToast.showToast(
        'Overtime type created successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to create overtime type',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    if (success) await fetchOvertimeTypes();
    return success;
  }

  Future<bool> updateOvertimeType(int id, Map<String, dynamic> data) async {
    bool success = false;
    try {
      await _repository.updateOvertimeType(id, data);
      CustomToast.showToast(
        'Overtime type updated successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to update overtime type',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    if (success) await fetchOvertimeTypes(silent: true);
    return success;
  }

  Future<bool> deleteOvertimeType(int id) async {
    bool success = false;
    try {
      final message = await _repository.deleteOvertimeType(id);
      CustomToast.showToast(
        message ?? 'Overtime type deleted successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to delete overtime type',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    if (success) await fetchOvertimeTypes(silent: true);
    return success;
  }

  // ── History ───────────────────────────────────────────────────────────────

  Future<void> fetchHistoryById({required int id, bool force = false}) async {
    if (!force && _historyByIdStatus == DataUiStatus.loading) return;

    _historyByIdStatus = DataUiStatus.loading;
    _historyByIdError = null;
    notifyListeners();

    try {
      final result = await _repository.fetchOvertimeTypeHistoryById(id);
      _historyById = result;
      _historyByIdStatus = result.history.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (_) {
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  void clearHistoryById() {
    _historyById = null;
    _historyByIdStatus = DataUiStatus.initial;
    _historyByIdError = null;
  }

  // ── Back navigation ───────────────────────────────────────────────────────

  @override
  Map<String, Object?>? captureNavigationState() {
    return {'company': _selectedCompanyId, 'search': _searchQuery};
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as int?;
    _searchQuery = state['search'] as String?;
    notifyListeners();
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetDataAndState() {
    _utilsStatus = DataUiStatus.initial;
    _historyByIdStatus = DataUiStatus.initial;
    _utilsError = null;
    _historyByIdError = null;

    _companies = const [];
    _selectedCompanyId = null;
    _calculationTypes = const {};

    list.reset();
    _searchQuery = null;

    _historyById = null;

    _hasViewPermission = false;
    _hasCreatePermission = false;
    _hasUpdatePermission = false;
    _hasDeletePermission = false;
    _hasAuditViewPermission = false;
    _hasAuditViewModelPermission = false;
    _actionPermissionStatus = DataUiStatus.initial;

    notifyListeners();
  }
}
