import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/leaveManagement/leave_policy_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/leaveManagementRepositories/leave_policy_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/pagination_utils.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../../routes/navigation_restorable.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

class LeavePolicyProvider extends SafeChangeNotifier
    implements NavigationRestorable {
  final LeavePolicyRepository _repository;

  LeavePolicyProvider({required LeavePolicyRepository repository})
    : _repository = repository;

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;
  bool _hasDeletePermission = false;
  bool _hasAuditViewPermission = false;
  bool _hasAuditViewModelPermission = false;

  DataUiStatus get permissionStatus => _permissionStatus;
  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;
  bool get hasDeletePermission => _hasDeletePermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;
  bool get hasAuditViewModelPermission => _hasAuditViewModelPermission;

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();
    final permissions = context.read<PermissionsProvider>();
    final results = await permissions.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(
          PermissionFeature.leavePolicy,
          PermissionAction.view,
        ),
        PermissionCheckRequest(
          PermissionFeature.leavePolicy,
          PermissionAction.create,
        ),
        PermissionCheckRequest(
          PermissionFeature.leavePolicy,
          PermissionAction.delete,
        ),
        PermissionCheckRequest(
          PermissionFeature.leavePolicy,
          PermissionAction.auditView,
        ),
        PermissionCheckRequest(
          PermissionFeature.leavePolicy,
          PermissionAction.auditViewModel,
        ),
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
        case PermissionAction.create:
          _hasCreatePermission = result.allowed;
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

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  String? _utilsError;
  List<LeavePolicyCompanyModel> _companies = const [];
  int? _selectedCompanyId;
  bool? _selectedStatus;

  DataUiStatus get utilsStatus => _utilsStatus;
  String? get utilsError => _utilsError;
  List<LeavePolicyCompanyModel> get companies => _companies;
  int? get selectedCompanyId => _selectedCompanyId;
  bool? get selectedStatus => _selectedStatus;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount => (_selectedStatus != null ? 1 : 0);
  List<LeavePolicyStatusOption> get statusOptions => const [
    LeavePolicyStatusOption(true, 'Active'),
    LeavePolicyStatusOption(false, 'Inactive'),
  ];

  LeavePolicyCompanyModel? get selectedCompany {
    for (final company in _companies) {
      if (company.id == _selectedCompanyId) return company;
    }
    return null;
  }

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
      final result = await _repository.fetchUtils();
      _companies = result.companies;
      if (_selectedCompanyId == null && _companies.isNotEmpty) {
        _selectedCompanyId = _companies.first.id;
      }
      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
      if (_selectedCompanyId != null) await fetchLeavePolicies(force: true);
    } on ApiException catch (error) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = error.message ?? 'Failed to load companies';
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
    _currentPage = null;
    clearHistoryById();
    notifyListeners();
    if (id == null) {
      _policies = const [];
      _listStatus = DataUiStatus.initial;
      notifyListeners();
      return;
    }
    await fetchLeavePolicies(force: true);
  }

  Future<void> selectStatus(bool? value) async {
    if (value == _selectedStatus) return;
    _selectedStatus = value;
    notifyListeners();
    await fetchLeavePolicies(force: true);
  }

  Future<void> resetFilters() async {
    _selectedCompanyId = _companies.firstOrNull?.id;
    _selectedStatus = null;
    _searchQuery = null;
    notifyListeners();
    if (_selectedCompanyId != null) await fetchLeavePolicies(force: true);
  }

  DataUiStatus _listStatus = DataUiStatus.initial;
  String? _listError;
  List<LeavePolicyListItemModel> _policies = const [];
  String? _searchQuery;
  int? _currentPage;
  int? _totalPages;
  int _pageSize = PaginationUtils.defaultPageSize;

  DataUiStatus get listStatus => _listStatus;
  String? get listError => _listError;
  List<LeavePolicyListItemModel> get policies => _policies;
  int? get currentPage => _currentPage;
  int? get totalPages => _totalPages;
  int get pageSize => _pageSize;
  bool get canGoPrevious => _currentPage != null && _currentPage! > 1;
  bool get canGoNext =>
      _currentPage != null &&
      _totalPages != null &&
      _currentPage! < _totalPages!;

  Future<void> fetchLeavePolicies({int? page, bool force = false}) async {
    final restoredPage = _takeRestoredPage();
    if (page == null && restoredPage != null && restoredPage != 1) {
      await fetchLeavePolicies(force: force, page: restoredPage);
      // The data may have shrunk since the page was left.
      if (_listStatus == DataUiStatus.error) {
        await fetchLeavePolicies(force: force, page: 1);
      }
      return;
    }
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    if (!force && _listStatus == DataUiStatus.loading) return;
    _listStatus = DataUiStatus.loading;
    _listError = null;
    notifyListeners();
    try {
      final result = await _repository.fetchLeavePolicies(
        companyId: companyId,
        isActive: _selectedStatus,
        search: _searchQuery,
        page: page,
        pageSize: _pageSize,
      );
      _policies = result.results;
      _currentPage = result.currentPage;
      _totalPages = result.totalPages;
      _listStatus = _policies.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (error) {
      _listStatus = DataUiStatus.error;
      _listError = error.message ?? 'Failed to load leave policies';
    } catch (_) {
      _listStatus = DataUiStatus.error;
      _listError = 'Network error. Please check your connection and try again.';
    } finally {
      notifyListeners();
    }
  }

  Future<void> handleSearch(String value) async {
    _searchQuery = value.trim().isEmpty ? null : value.trim();
    await fetchLeavePolicies(force: true);
  }

  Future<void> clearSearch() async {
    _searchQuery = null;
    await fetchLeavePolicies(force: true);
  }

  Future<void> goToFirstPage() => fetchLeavePolicies(page: 1, force: true);
  Future<void> goToPreviousPage() =>
      fetchLeavePolicies(page: (_currentPage ?? 2) - 1, force: true);
  Future<void> goToNextPage() =>
      fetchLeavePolicies(page: (_currentPage ?? 0) + 1, force: true);
  Future<void> goToLastPage() =>
      fetchLeavePolicies(page: _totalPages, force: true);
  Future<void> jumpToPage(int page) =>
      fetchLeavePolicies(page: page, force: true);

  Future<void> changePageSize(int value) async {
    if (_pageSize == value) return;
    _pageSize = value;
    notifyListeners();
    await fetchLeavePolicies(page: 1, force: true);
  }

  Future<bool> createPolicy(Map<String, dynamic> data) async {
    try {
      await _repository.create(data);
      CustomToast.showToast(
        'Leave policy created successfully',
        type: ToastType.success,
      );
      await fetchLeavePolicies(force: true);
      return true;
    } on ApiException catch (error) {
      CustomToast.showToast(
        error.message ?? 'Failed to create leave policy',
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

  Future<bool> deletePolicy(int id) async {
    try {
      await _repository.delete(id);
      CustomToast.showToast(
        'Leave policy deleted successfully',
        type: ToastType.success,
      );
      await fetchLeavePolicies(force: true);
      return true;
    } on ApiException catch (error) {
      CustomToast.showToast(
        error.message ?? 'Failed to delete leave policy',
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
  AuditHistoryByIdResponse<LeavePolicyHistoryByIdData>? _historyById;
  int? _historyPolicyId;

  DataUiStatus get historyStatus => _historyStatus;
  String? get historyError => _historyError;
  AuditHistoryByIdResponse<LeavePolicyHistoryByIdData>? get historyById =>
      _historyById;

  Future<void> fetchHistoryById(int id, {bool force = false}) async {
    if (!force &&
        (_historyStatus == DataUiStatus.loading ||
            (_historyStatus == DataUiStatus.loaded &&
                _historyPolicyId == id))) {
      return;
    }
    _historyPolicyId = id;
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

  void clearHistoryById() {
    _historyStatus = DataUiStatus.initial;
    _historyError = null;
    _historyById = null;
    _historyPolicyId = null;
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
      'status': _selectedStatus,
      'search': _searchQuery,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as int?;
    _selectedStatus = state['status'] as bool?;
    _searchQuery = state['search'] as String?;
    _restoredPage = state['page'] as int?;
    notifyListeners();
  }

  void resetDataAndState() {
    _restoredPage = null;
    _permissionStatus = DataUiStatus.initial;
    _hasViewPermission = false;
    _hasCreatePermission = false;
    _hasDeletePermission = false;
    _hasAuditViewPermission = false;
    _hasAuditViewModelPermission = false;
    _utilsStatus = DataUiStatus.initial;
    _utilsError = null;
    _companies = const [];
    _selectedCompanyId = null;
    _selectedStatus = null;
    _listStatus = DataUiStatus.initial;
    _listError = null;
    _policies = const [];
    _searchQuery = null;
    _currentPage = null;
    _totalPages = null;
    _pageSize = PaginationUtils.defaultPageSize;
    clearHistoryById();
    notifyListeners();
  }
}
