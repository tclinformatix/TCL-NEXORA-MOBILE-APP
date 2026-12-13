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
  DataUiStatus _listStatus = DataUiStatus.initial;
  DataUiStatus _historyByIdStatus = DataUiStatus.initial;

  String? _utilsError;
  String? _listError;
  String? _historyByIdError;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get listStatus => _listStatus;
  DataUiStatus get historyByIdStatus => _historyByIdStatus;

  String? get utilsError => _utilsError;
  String? get listError => _listError;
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

  List<OvertimeTypeListItemModel> _overtimeTypes = const [];
  List<OvertimeTypeListItemModel> get overtimeTypes => _overtimeTypes;

  String? _searchQuery;
  int? _currentPage;
  int? _totalPages;
  int _pageSize = 20;
  int? get currentPage => _currentPage;
  int? get totalPages => _totalPages;
  int get pageSize => _pageSize;

  bool get canGoPrevious => _currentPage != null && _currentPage! > 1;
  bool get canGoNext =>
      _currentPage != null &&
      _totalPages != null &&
      _currentPage! < _totalPages!;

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
      _overtimeTypes = const [];
      _listStatus = DataUiStatus.initial;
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

  Future<void> goToFirstPage() async {
    if (_currentPage == 1) return;
    await fetchOvertimeTypes(page: 1);
  }

  Future<void> goToPreviousPage() async {
    if (!canGoPrevious) return;
    await fetchOvertimeTypes(page: _currentPage! - 1);
  }

  Future<void> goToNextPage() async {
    if (!canGoNext) return;
    await fetchOvertimeTypes(page: _currentPage! + 1);
  }

  Future<void> goToLastPage() async {
    if (_currentPage == _totalPages) return;
    await fetchOvertimeTypes(page: _totalPages);
  }

  Future<void> jumpToPage(int page) async {
    if (_totalPages == null || page < 1 || page > (_totalPages ?? 1)) return;
    await fetchOvertimeTypes(page: page);
  }

  Future<void> changePageSize(int pageSize) async {
    if (_pageSize == pageSize) return;
    _pageSize = pageSize;
    notifyListeners();
    await fetchOvertimeTypes(page: 1);
  }

  // ── List CRUD ─────────────────────────────────────────────────────────────

  Future<void> fetchOvertimeTypes({int? page}) async {
    final restoredPage = _takeRestoredPage();
    if (page == null && restoredPage != null && restoredPage != 1) {
      await fetchOvertimeTypes(page: restoredPage);
      // The data may have shrunk since the page was left.
      if (_listStatus == DataUiStatus.error) await fetchOvertimeTypes(page: 1);
      return;
    }
    final companyId = _selectedCompanyId;
    if (companyId == null) return;

    if (_listStatus == DataUiStatus.loading) return;
    _listStatus = DataUiStatus.loading;
    _listError = null;
    notifyListeners();

    try {
      final response = await _repository.fetchOvertimeTypes(
        companyId: companyId,
        page: page,
        search: _searchQuery,
        pageSize: _pageSize,
      );
      _overtimeTypes = response.results;
      _currentPage = response.currentPage;
      _totalPages = response.totalPages;
      _listStatus = response.results.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _listStatus = DataUiStatus.error;
      _listError = e.message ?? 'Failed to load overtime types';
      notifyListeners();
    } catch (_) {
      _listStatus = DataUiStatus.error;
      _listError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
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
    if (success) await fetchOvertimeTypes();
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
    if (success) await fetchOvertimeTypes();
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

  /// The page the list was on, used once by the first list fetch after a
  /// restore (a page that no longer exists falls back to the first).
  int? _restoredPage;

  int? _takeRestoredPage() {
    final page = _restoredPage;
    _restoredPage = null;
    return page;
  }

  @override
  Map<String, Object?>? captureNavigationState() {
    return {
      'page': _currentPage ?? _restoredPage,
      'company': _selectedCompanyId,
      'search': _searchQuery,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as int?;
    _searchQuery = state['search'] as String?;
    _restoredPage = state['page'] as int?;
    notifyListeners();
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetDataAndState() {
    _restoredPage = null;
    _utilsStatus = DataUiStatus.initial;
    _listStatus = DataUiStatus.initial;
    _historyByIdStatus = DataUiStatus.initial;
    _utilsError = null;
    _listError = null;
    _historyByIdError = null;

    _companies = const [];
    _selectedCompanyId = null;
    _calculationTypes = const {};

    _overtimeTypes = const [];
    _searchQuery = null;
    _currentPage = null;
    _totalPages = null;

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
