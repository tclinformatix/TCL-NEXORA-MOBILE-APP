import 'package:dio/dio.dart' show CancelToken;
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
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import '../permissions_provider.dart';
import '../../routes/navigation_restorable.dart';
import '../common/paged_list.dart';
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
  DataUiStatus _historyByIdStatus = DataUiStatus.initial;

  String? _utilsError;
  String? _historyByIdError;

  DataUiStatus get utilsStatus => _utilsStatus;

  /// The company-scoped salary grade list of the filter drawer. A failure here
  /// leaves that dropdown empty; it never blocks the list.
  DataUiStatus get optionsStatus => _optionsStatus;
  DataUiStatus get listStatus => list.status;
  DataUiStatus get historyByIdStatus => _historyByIdStatus;

  String? get utilsError => _utilsError;
  String? get listError => list.error;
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

  late final list = PagedList<SalaryStructureModel>(
    fetch: _fetchPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load salary structures',
  );

  List<SalaryStructureModel> get structures => list.items;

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
      list.reset();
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
      list.reset();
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

  // ── List ──────────────────────────────────────────────────────────────────

  /// Reads the list from the start, with the filters in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetchStructures({bool silent = false}) async {
    if (_selectedCompanyId == null) return;
    await list.refresh(silent: silent);
  }

  Future<PageResult<SalaryStructureModel>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final response = await _repository.fetchStructures(
      companyId: _selectedCompanyId!,
      salaryGradeId: _selectedGradeId,
      salaryType: _selectedSalaryType,
      isActive: _selectedStatus,
      search: _searchQuery,
      page: page,
      pageSize: pageSize,
      cancelToken: cancel,
    );
    return (
      items: response.results,
      count: response.count,
      totalPages: response.totalPages,
    );
  }

  /// Reads the loaded rows again and keeps the place on screen. The details
  /// provider shares no state with this one, so its screen calls this after a
  /// change there.
  Future<void> refreshList() {
    return fetchStructures(silent: true);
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
    if (success) await fetchStructures();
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
    if (success) await fetchStructures(silent: true);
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

  @override
  Map<String, Object?>? captureNavigationState() {
    return {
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
    notifyListeners();
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetDataAndState() {
    _permissionStatus = DataUiStatus.initial;
    _utilsStatus = DataUiStatus.initial;
    _historyByIdStatus = DataUiStatus.initial;
    _utilsError = null;
    _historyByIdError = null;

    _companies = const [];
    _salaryTypes = defaultSalaryStructureTypes;
    _selectedCompanyId = null;
    _selectedGradeId = null;
    _selectedSalaryType = null;
    _selectedStatus = null;
    _searchQuery = null;
    _resetScopedOptions();

    list.reset();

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
