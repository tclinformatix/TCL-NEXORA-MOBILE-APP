import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../models/salary/salary_structure_models.dart';
import '../../models/salary/salary_type_common_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/salaryRepositories/salary_structure_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/pagination_utils.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import '../permissions_provider.dart';
import '../../routes/navigation_restorable.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The Salary Structures list screen's state.
///
/// Edit, delete, the components and the assigned employees live on the details
/// page; the list offers create, clone, the company analytics and comparison
/// (both need `analysis`) and the two audit trails.
class SalaryStructureProvider extends SafeChangeNotifier
    implements NavigationRestorable {
  final SalaryStructureRepository _repository;

  SalaryStructureProvider({required SalaryStructureRepository repository})
    : _repository = repository;

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  // ── Permissions ───────────────────────────────────────────────────────────

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;
  bool _hasAnalysisPermission = false;
  bool _hasAuditViewPermission = false;
  bool _hasAuditViewModelPermission = false;

  /// `loading` until the (forced) permission check has answered, so the screen
  /// shows a spinner instead of flashing the no-permission view.
  DataUiStatus get permissionStatus => _permissionStatus;
  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;
  bool get hasAnalysisPermission => _hasAnalysisPermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;
  bool get hasAuditViewModelPermission => _hasAuditViewModelPermission;

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();

    final permissionProvider = context.read<PermissionsProvider>();

    final results = await permissionProvider.bulkCheckPermissions(
      requests: [
        for (final action in [
          PermissionAction.view,
          PermissionAction.create,
          PermissionAction.analysis,
          PermissionAction.auditView,
          PermissionAction.auditViewModel,
        ])
          PermissionCheckRequest(PermissionFeature.salaryStructures, action),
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
        case PermissionAction.analysis:
          _hasAnalysisPermission = result.allowed;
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

  // ── Statuses / errors ─────────────────────────────────────────────────────

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  DataUiStatus _optionsStatus = DataUiStatus.initial;
  DataUiStatus _listStatus = DataUiStatus.initial;
  DataUiStatus _historyByIdStatus = DataUiStatus.initial;

  String? _utilsError;
  String? _listError;
  String? _historyByIdError;

  DataUiStatus get utilsStatus => _utilsStatus;

  /// The company-scoped salary grade list of the filter drawer. A failure here
  /// leaves that dropdown empty; it never blocks the list.
  DataUiStatus get optionsStatus => _optionsStatus;
  DataUiStatus get listStatus => _listStatus;
  DataUiStatus get historyByIdStatus => _historyByIdStatus;

  String? get utilsError => _utilsError;
  String? get listError => _listError;
  String? get historyByIdError => _historyByIdError;

  // ── Filters ───────────────────────────────────────────────────────────────

  List<SalaryTypeCompanyModel> _companies = const [];
  List<SalaryTypeChoice> _salaryTypes = defaultSalaryStructureTypes;
  int? _selectedCompanyId;
  int? _selectedGradeId;
  String? _selectedSalaryType;
  bool? _selectedStatus;
  String? _searchQuery;

  final PagedOptionList<SalaryStructureGradeOption> _grades =
      PagedOptionList<SalaryStructureGradeOption>();

  List<SalaryTypeCompanyModel> get filterCompanies => _companies;
  List<SalaryTypeChoice> get salaryTypes => _salaryTypes;
  int? get selectedCompanyId => _selectedCompanyId;
  int? get selectedGradeId => _selectedGradeId;
  String? get selectedSalaryType => _selectedSalaryType;
  bool? get selectedStatus => _selectedStatus;

  List<SalaryStructureGradeOption> get gradeOptions => _grades.items;
  bool get gradesHasMore => _grades.hasMore;
  bool get gradesLoadingMore => _grades.isLoadingMore;

  /// What the grade list is currently searched for (empty when it isn't).
  String get gradeSearchText => _grades.searchText;

  List<SalaryTypeFlagOption> get statusOptions => const [
    SalaryTypeFlagOption(true, 'Active'),
    SalaryTypeFlagOption(false, 'Inactive'),
  ];

  SalaryTypeCompanyModel? get selectedCompany {
    final id = _selectedCompanyId;
    if (id == null) return null;
    for (final c in _companies) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// Whether the list is narrowed by anything but the company.
  bool get hasActiveFilters =>
      _selectedGradeId != null ||
      _selectedSalaryType != null ||
      _selectedStatus != null ||
      _searchQuery != null;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedGradeId != null ? 1 : 0) +
      (_selectedSalaryType != null ? 1 : 0) +
      (_selectedStatus != null ? 1 : 0);

  // ── List data ─────────────────────────────────────────────────────────────

  List<SalaryStructureModel> _structures = const [];
  int? _currentPage;
  int? _totalPages;
  int _pageSize = PaginationUtils.defaultPageSize;

  /// Bumped per list request (and on reset): only the latest one may land, so
  /// a slow answer to an earlier filter can never overwrite a newer one.
  int _listToken = 0;

  List<SalaryStructureModel> get structures => _structures;
  int? get currentPage => _currentPage;
  int? get totalPages => _totalPages;
  int get pageSize => _pageSize;

  bool get canGoPrevious => _currentPage != null && _currentPage! > 1;
  bool get canGoNext =>
      _currentPage != null &&
      _totalPages != null &&
      _currentPage! < _totalPages!;

  // ── History ───────────────────────────────────────────────────────────────

  AuditHistoryByIdResponse<SalaryTypeHistoryByIdData>? _historyById;
  int? _lastHistoryByIdId;

  AuditHistoryByIdResponse<SalaryTypeHistoryByIdData>? get historyById =>
      _historyById;

  // ── Utils / company selection ─────────────────────────────────────────────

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
      final utils = await _repository.fetchUtils();
      _companies = utils.companies;
      if (utils.salaryTypes.isNotEmpty) _salaryTypes = utils.salaryTypes;

      if (_companies.isNotEmpty &&
          !_companies.any((c) => c.id == _selectedCompanyId)) {
        _selectedCompanyId = _companies.first.id;
      }

      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();

      if (_selectedCompanyId != null) {
        // The list is what the user is waiting for; the drawer's grades load
        // alongside it.
        await Future.wait([fetchStructures(), _loadScopedOptions()]);
      }
    } on ApiException catch (e) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load filters';
      notifyListeners();
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = _networkError;
      notifyListeners();
    }
  }

  /// The selected company's salary grades.
  Future<void> _loadScopedOptions() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;

    _optionsStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      final response = await _repository.fetchScopedOptions(
        companyId: companyId,
        grades: true,
      );
      // A company switched in the meantime has already reset the list.
      if (companyId != _selectedCompanyId) return;
      _grades.setPage(response.grades);
      _optionsStatus = DataUiStatus.loaded;
    } catch (_) {
      if (companyId != _selectedCompanyId) return;
      _optionsStatus = DataUiStatus.error;
    }
    notifyListeners();
  }

  void _resetScopedOptions() {
    _grades.reset();
    _optionsStatus = DataUiStatus.initial;
  }

  Future<UtilsPaginatedList<SalaryStructureGradeOption>?> _fetchGrades(
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return null;
    try {
      final response = await _repository.fetchScopedOptions(
        companyId: companyId,
        grades: true,
        gradeSearch: search,
        pageParams: pageParams,
      );
      return response.grades ??
          UtilsPaginatedList<SalaryStructureGradeOption>.initial();
    } catch (_) {
      return null;
    }
  }

  Future<void> searchGrades(String query) =>
      _grades.search(query, _fetchGrades, notifyListeners);
  Future<void> loadMoreGrades() =>
      _grades.loadMore(_fetchGrades, notifyListeners);

  Future<void> selectCompany(int? id) async {
    if (id == _selectedCompanyId) return;

    _selectedCompanyId = id;
    // Grades belong to the company; the rest of the filters don't.
    _selectedGradeId = null;
    _resetScopedOptions();
    clearHistoryById();
    notifyListeners();

    if (id != null) {
      await Future.wait([fetchStructures(), _loadScopedOptions()]);
    } else {
      _listToken++;
      _structures = const [];
      _listStatus = DataUiStatus.initial;
      notifyListeners();
    }
  }

  Future<void> selectGrade(int? id) async {
    if (id == _selectedGradeId) return;
    _selectedGradeId = id;
    notifyListeners();
    await fetchStructures();
  }

  Future<void> selectSalaryType(String? value) async {
    if (value == _selectedSalaryType) return;
    _selectedSalaryType = value;
    notifyListeners();
    await fetchStructures();
  }

  Future<void> selectStatus(bool? value) async {
    if (value == _selectedStatus) return;
    _selectedStatus = value;
    notifyListeners();
    await fetchStructures();
  }

  /// Clears every filter and the search, back to the first company.
  Future<void> resetFilters() async {
    _selectedGradeId = null;
    _selectedSalaryType = null;
    _selectedStatus = null;
    _searchQuery = null;
    final firstCompany = _companies.firstOrNull?.id;
    final companyChanged = firstCompany != _selectedCompanyId;
    _selectedCompanyId = firstCompany;
    // The grade list was searched by the user; start it over.
    _resetScopedOptions();
    clearHistoryById();
    notifyListeners();

    if (_selectedCompanyId != null) {
      await Future.wait([fetchStructures(), _loadScopedOptions()]);
    } else if (companyChanged) {
      _listToken++;
      _structures = const [];
      _listStatus = DataUiStatus.initial;
      notifyListeners();
    }
  }

  // ── Search ────────────────────────────────────────────────────────────────

  Future<void> handleSearch(String query) async {
    final next = query.isEmpty ? null : query;
    if (next == _searchQuery) return;
    _searchQuery = next;
    await fetchStructures();
  }

  Future<void> clearSearch() => handleSearch('');

  // ── Pagination ────────────────────────────────────────────────────────────

  Future<void> goToFirstPage() async {
    if (_currentPage == 1) return;
    await fetchStructures(page: 1);
  }

  Future<void> goToPreviousPage() async {
    if (!canGoPrevious) return;
    await fetchStructures(page: _currentPage! - 1);
  }

  Future<void> goToNextPage() async {
    if (!canGoNext) return;
    await fetchStructures(page: _currentPage! + 1);
  }

  Future<void> goToLastPage() async {
    if (_currentPage == _totalPages) return;
    await fetchStructures(page: _totalPages);
  }

  Future<void> jumpToPage(int page) async {
    if (_totalPages == null || page < 1 || page > (_totalPages ?? 1)) return;
    await fetchStructures(page: page);
  }

  Future<void> changePageSize(int pageSize) async {
    if (_pageSize == pageSize) return;
    _pageSize = pageSize;
    notifyListeners();
    await fetchStructures(page: 1);
  }

  // ── List ──────────────────────────────────────────────────────────────────

  Future<void> fetchStructures({int? page}) async {
    final restoredPage = _takeRestoredPage();
    if (page == null && restoredPage != null && restoredPage != 1) {
      await fetchStructures(page: restoredPage);
      // The data may have shrunk since the page was left.
      if (_listStatus == DataUiStatus.error) await fetchStructures(page: 1);
      return;
    }
    final companyId = _selectedCompanyId;
    if (companyId == null) return;

    final token = ++_listToken;
    _listStatus = DataUiStatus.loading;
    _listError = null;
    notifyListeners();

    try {
      final response = await _repository.fetchStructures(
        companyId: companyId,
        salaryGradeId: _selectedGradeId,
        salaryType: _selectedSalaryType,
        isActive: _selectedStatus,
        search: _searchQuery,
        page: page,
        pageSize: _pageSize,
      );
      if (token != _listToken) return;
      _structures = response.results;
      _currentPage = response.currentPage;
      _totalPages = response.totalPages;
      _listStatus = response.results.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      if (token != _listToken) return;
      _listStatus = DataUiStatus.error;
      _listError = e.message ?? 'Failed to load salary structures';
      notifyListeners();
    } catch (_) {
      if (token != _listToken) return;
      _listStatus = DataUiStatus.error;
      _listError = _networkError;
      notifyListeners();
    }
  }

  /// Reloads the page the list is on after the details page changed a record.
  /// After a delete, a page that held only that row steps back one page (the
  /// backend answers 404 for a page past the end).
  Future<void> refreshList({bool afterDelete = false}) {
    final page = _currentPage ?? 1;
    final emptiesPage = afterDelete && _structures.length == 1 && page > 1;
    return fetchStructures(page: emptiesPage ? page - 1 : page);
  }

  // ── Create / clone ────────────────────────────────────────────────────────

  /// The new record is listed newest-first, so the list goes back to its first
  /// page to show it.
  Future<bool> createStructure(Map<String, dynamic> data) async {
    bool success = false;
    try {
      await _repository.createStructure(data);
      CustomToast.showToast(
        'Salary structure created successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to create salary structure',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    if (success) await fetchStructures(page: 1);
    return success;
  }

  /// Copies [id] under [name]; the copy is the newest record, so the list goes
  /// back to its first page to show it.
  Future<bool> cloneStructure(int id, String name) async {
    bool success = false;
    try {
      await _repository.cloneStructure(id, {'structure_name': name});
      CustomToast.showToast(
        'Salary structure cloned successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to clone salary structure',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    if (success) await fetchStructures(page: 1);
    return success;
  }

  // ── History ───────────────────────────────────────────────────────────────

  Future<void> fetchHistoryById({required int id, bool force = false}) async {
    if (!force &&
        (_historyByIdStatus == DataUiStatus.loading ||
            (_historyByIdStatus == DataUiStatus.loaded &&
                _lastHistoryByIdId == id))) {
      return;
    }

    _lastHistoryByIdId = id;
    _historyByIdStatus = DataUiStatus.loading;
    _historyByIdError = null;
    notifyListeners();

    try {
      final result = await _repository.fetchHistoryById(id);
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
      _historyByIdError = _networkError;
      notifyListeners();
    }
  }

  void clearHistoryById() {
    _historyById = null;
    _historyByIdStatus = DataUiStatus.initial;
    _historyByIdError = null;
    _lastHistoryByIdId = null;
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
      'grade': _selectedGradeId,
      'salaryType': _selectedSalaryType,
      'status': _selectedStatus,
      'search': _searchQuery,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as int?;
    _selectedGradeId = state['grade'] as int?;
    _selectedSalaryType = state['salaryType'] as String?;
    _selectedStatus = state['status'] as bool?;
    _searchQuery = state['search'] as String?;
    _restoredPage = state['page'] as int?;
    notifyListeners();
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetDataAndState() {
    _restoredPage = null;
    _listToken++;

    _permissionStatus = DataUiStatus.initial;
    _utilsStatus = DataUiStatus.initial;
    _listStatus = DataUiStatus.initial;
    _historyByIdStatus = DataUiStatus.initial;
    _utilsError = null;
    _listError = null;
    _historyByIdError = null;

    _companies = const [];
    _salaryTypes = defaultSalaryStructureTypes;
    _selectedCompanyId = null;
    _selectedGradeId = null;
    _selectedSalaryType = null;
    _selectedStatus = null;
    _searchQuery = null;
    _resetScopedOptions();

    _structures = const [];
    _currentPage = null;
    _totalPages = null;

    _historyById = null;
    _lastHistoryByIdId = null;

    _hasViewPermission = false;
    _hasCreatePermission = false;
    _hasAnalysisPermission = false;
    _hasAuditViewPermission = false;
    _hasAuditViewModelPermission = false;

    notifyListeners();
  }
}
