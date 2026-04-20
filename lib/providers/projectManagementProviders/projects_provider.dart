import 'dart:developer';

import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/projectManagementRepositories/project_types_and_works_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';

enum ProjectsStatus { initial, loading, loaded, empty, error }

class ProjectsProvider extends ChangeNotifier {
  final ProjectTypesAndWorksRepository _repository;

  ProjectsProvider({required ProjectTypesAndWorksRepository repository})
      : _repository = repository;

  // Permissions
  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;
  bool _hasEditPermission = false;
  bool _hasDeletePermission = false;
  bool _hasAuditViewPermission = false;
  bool _hasAuditViewModelPermission = false;

  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;
  bool get hasEditPermission => _hasEditPermission;
  bool get hasDeletePermission => _hasDeletePermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;
  bool get hasAuditViewModelPermission => _hasAuditViewModelPermission;

  // Status
  ProjectsStatus _utilsStatus = ProjectsStatus.initial;
  ProjectsStatus _projectsStatus = ProjectsStatus.initial;
  ProjectsStatus _modelHistoryStatus = ProjectsStatus.initial;
  ProjectsStatus _historyByIdStatus = ProjectsStatus.initial;

  ProjectsStatus get utilsStatus => _utilsStatus;
  ProjectsStatus get projectsStatus => _projectsStatus;
  ProjectsStatus get modelHistoryStatus => _modelHistoryStatus;
  ProjectsStatus get historyByIdStatus => _historyByIdStatus;

  // Pagination
  int? _currentPage;
  int? _totalPages;

  int? get currentPage => _currentPage;
  int? get totalPages => _totalPages;

  bool get canGoPrevious => _currentPage != null && _currentPage! > 1;
  bool get canGoNext => _currentPage != null && _totalPages != null && _currentPage! < _totalPages!;

  // Errors
  String? _utilsError;
  String? _listError;
  String? _modelHistoryError;
  String? _historyByIdError;

  String? get utilsError => _utilsError;
  String? get listError => _listError;
  String? get modelHistoryError => _modelHistoryError;
  String? get historyByIdError => _historyByIdError;

  // Filter/utils data
  List<ProjectTypeCompanyModel> _companies = const [];
  List<ProjectUtilsProjectType> _filterProjectTypes = const [];
  List<ProjectUtilsLocation> _filterLocations = const [];
  List<ProjectUtilsEmployee> _filterEmployees = const [];

  List<ProjectTypeCompanyModel> get companies => _companies;
  List<ProjectUtilsProjectType> get filterProjectTypes => _filterProjectTypes;
  List<ProjectUtilsLocation> get filterLocations => _filterLocations;
  List<ProjectUtilsEmployee> get filterEmployees => _filterEmployees;

  // Filter selections
  String? _selectedCompanyId;
  String? _selectedProjectTypeId;
  String? _selectedLocationId;
  String? _selectedManagerId;

  String? get selectedCompanyId => _selectedCompanyId;
  String? get selectedProjectTypeId => _selectedProjectTypeId;
  String? get selectedLocationId => _selectedLocationId;
  String? get selectedManagerId => _selectedManagerId;

  ProjectTypeCompanyModel? get selectedCompany {
    final id = _selectedCompanyId;
    if (id == null) return null;
    try {
      return _companies.firstWhere((c) => c.id == id);
    } catch (_) {
      return null;
    }
  }

  ProjectUtilsProjectType? get selectedProjectType {
    final id = _selectedProjectTypeId;
    if (id == null) return null;
    try {
      return _filterProjectTypes.firstWhere((t) => t.id == id);
    } catch (_) {
      return null;
    }
  }

  ProjectUtilsLocation? get selectedLocation {
    final id = _selectedLocationId;
    if (id == null) return null;
    try {
      return _filterLocations.firstWhere((l) => l.id == id);
    } catch (_) {
      return null;
    }
  }

  ProjectUtilsEmployee? get selectedManager {
    final id = _selectedManagerId;
    if (id == null) return null;
    try {
      return _filterEmployees.firstWhere((e) => e.employeeId == id);
    } catch (_) {
      return null;
    }
  }

  // Projects data
  List<ProjectListItem> _projects = const [];
  List<ProjectListItem>? _localSearchResults;
  bool _isApiSearch = false;
  String? _currentSearchQuery;

  List<ProjectListItem> get projects => _localSearchResults ?? _projects;
  bool get isLocalSearch => _localSearchResults != null;
  bool get isApiSearch => _isApiSearch;
  String? get currentSearchQuery => _currentSearchQuery;

  // History
  AuditHistoryResponse? _modelHistory;
  AuditHistoryByIdResponse<ProjectHistoryByIdData>? _historyById;
  String? _lastHistoryByIdId;

  AuditHistoryResponse? get modelHistory => _modelHistory;
  AuditHistoryByIdResponse<ProjectHistoryByIdData>? get historyById => _historyById;

  // Permissions
  Future<void> checkActionPermissions({bool? forceRefresh, required BuildContext context}) async {
    final permissionProvider = context.read<PermissionsProvider>();

    final results = await permissionProvider.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(PermissionFeature.project, PermissionAction.view),
        PermissionCheckRequest(PermissionFeature.project, PermissionAction.create),
        PermissionCheckRequest(PermissionFeature.project, PermissionAction.update),
        PermissionCheckRequest(PermissionFeature.project, PermissionAction.delete),
        PermissionCheckRequest(PermissionFeature.project, PermissionAction.auditView),
        PermissionCheckRequest(PermissionFeature.project, PermissionAction.auditViewModel),
      ],
      userId: permissionProvider.loadedUserId ?? context.read<AuthProvider>().currentUser!.username,
      forceRefresh: forceRefresh ?? false,
    );

    for (var result in results) {
      switch (result.action) {
        case PermissionAction.view:
          _hasViewPermission = result.allowed;
          break;
        case PermissionAction.create:
          _hasCreatePermission = result.allowed;
          break;
        case PermissionAction.update:
          _hasEditPermission = result.allowed;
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
    notifyListeners();
  }

  // Utils — initial load (no company_id) gets companies only
  Future<void> fetchUtils({bool force = false}) async {
    if (!force && (_utilsStatus == ProjectsStatus.loading || _utilsStatus == ProjectsStatus.loaded)) {
      return;
    }

    _utilsStatus = ProjectsStatus.loading;
    _utilsError = null;
    notifyListeners();

    try {
      final utils = await _repository.fetchProjectsUtils();
      _companies = utils.companies;
      if (_selectedCompanyId == null && _companies.isNotEmpty) {
        _selectedCompanyId = _companies.first.id;
      }
      _utilsStatus = ProjectsStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load utils', name: 'ProjectsProvider.fetchUtils.ApiException');
      _utilsStatus = ProjectsStatus.error;
      _utilsError = e.message ?? 'Failed to load companies';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'ProjectsProvider.fetchUtils.Exception');
      _utilsStatus = ProjectsStatus.error;
      _utilsError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  // Fetch filter data (project types & locations) for selected company
  Future<void> fetchUtilsForCompany(String companyId) => _fetchUtilsForCompany(companyId);

  Future<void> _fetchUtilsForCompany(String companyId) async {
    try {
      final utils = await _repository.fetchProjectsUtils(companyId: companyId);
      _filterProjectTypes = utils.projectTypes;
      _filterLocations = utils.locations;
      _filterEmployees = const [];
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load company filter data', name: 'ProjectsProvider._fetchUtilsForCompany');
    } catch (e) {
      log(e.toString(), name: 'ProjectsProvider._fetchUtilsForCompany.Exception');
    }
  }

  // Fetch employees for selected location
  Future<void> _fetchUtilsForLocation(String companyId, String locationId) async {
    try {
      final utils = await _repository.fetchProjectsUtils(companyId: companyId, locationId: locationId);
      _filterEmployees = utils.employees;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load location filter data', name: 'ProjectsProvider._fetchUtilsForLocation');
    } catch (e) {
      log(e.toString(), name: 'ProjectsProvider._fetchUtilsForLocation.Exception');
    }
  }

  // Fetch project types for a company (used by create/edit form)
  Future<List<ProjectUtilsProjectType>> fetchProjectTypesForCompany(String companyId) async {
    try {
      final utils = await _repository.fetchProjectsUtils(companyId: companyId);
      return utils.projectTypes;
    } catch (_) {
      return const [];
    }
  }

  // Select company — cascades to fetch project types & locations
  Future<void> selectCompany(String? id) async {
    _selectedCompanyId = id;
    _selectedProjectTypeId = null;
    _selectedLocationId = null;
    _selectedManagerId = null;
    _filterProjectTypes = const [];
    _filterLocations = const [];
    _filterEmployees = const [];
    _clearSearch();
    notifyListeners();

    if (id == null) {
      _projects = const [];
      _projectsStatus = ProjectsStatus.empty;
      notifyListeners();
      return;
    }

    await Future.wait([
      _fetchUtilsForCompany(id),
      fetchProjects(),
    ]);
  }

  // Select project type filter
  Future<void> selectProjectType(String? id) async {
    _selectedProjectTypeId = id;
    _clearSearch();
    notifyListeners();
    await fetchProjects();
  }

  // Select location filter — cascades to fetch employees
  Future<void> selectLocation(String? id) async {
    _selectedLocationId = id;
    _selectedManagerId = null;
    _filterEmployees = const [];
    _clearSearch();
    notifyListeners();

    if (id != null && _selectedCompanyId != null) {
      await _fetchUtilsForLocation(_selectedCompanyId!, id);
    }
    await fetchProjects();
  }

  // Select manager filter
  Future<void> selectManager(String? id) async {
    _selectedManagerId = id;
    _clearSearch();
    notifyListeners();
    await fetchProjects();
  }

  void _clearSearch() {
    _localSearchResults = null;
    _isApiSearch = false;
    _currentSearchQuery = null;
  }

  //

  // Search: match locally first, fallback to API
  Future<void> handleSearch(String query) async {
    if (query.isEmpty) {
      _clearSearch();
      notifyListeners();
      await fetchProjects();
      return;
    }

    final lower = query.toLowerCase();
    final local = _projects.where((p) =>
      p.projectName.toLowerCase().contains(lower) ||
      p.projectCode.toLowerCase().contains(lower) ||
      p.companyName.toLowerCase().contains(lower) ||
      p.projectTypeName.toLowerCase().contains(lower) ||
      (p.locationName?.toLowerCase().contains(lower) ?? false) ||
      (p.managerName?.toLowerCase().contains(lower) ?? false) ||
      (p.shortName?.toLowerCase().contains(lower) ?? false)
    ).toList();

    if (local.isNotEmpty) {
      _localSearchResults = local;
      _isApiSearch = false;
      _currentSearchQuery = query;
      notifyListeners();
      return;
    }

    // No local match — fetch from API with search param
    _localSearchResults = null;
    _isApiSearch = true;
    _currentSearchQuery = query;
    notifyListeners();
    await fetchProjects(searchQuery: query);
  }

  void clearSearch() {
    _clearSearch();
    notifyListeners();
    fetchProjects();
  }

  // Fetch list
  Future<void> fetchProjects({int? page, String? searchQuery}) async {
    if (_projectsStatus == ProjectsStatus.loading) return;

    _projectsStatus = ProjectsStatus.loading;
    _listError = null;
    notifyListeners();

    try {
      final response = await _repository.fetchProjects(
        companyId: _selectedCompanyId ?? '',
        projectTypeId: _selectedProjectTypeId,
        locationId: _selectedLocationId,
        managerId: _selectedManagerId,
        search: searchQuery,
        page: page,
      );
      _projects = response.results;
      _currentPage = response.currentPage;
      _totalPages = response.totalPages;
      _projectsStatus = response.results.isEmpty ? ProjectsStatus.empty : ProjectsStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load projects', name: 'ProjectsProvider.fetchProjects.ApiException');
      _projectsStatus = ProjectsStatus.error;
      _listError = e.message ?? 'Failed to load projects';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'ProjectsProvider.fetchProjects.Exception');
      _projectsStatus = ProjectsStatus.error;
      _listError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> goToFirstPage() async {
    if (_currentPage == 1) return;
    await fetchProjects(page: 1);
  }

  Future<void> goToPreviousPage() async {
    if (!canGoPrevious) return;
    await fetchProjects(page: _currentPage! - 1);
  }

  Future<void> goToNextPage() async {
    if (!canGoNext) return;
    await fetchProjects(page: _currentPage! + 1);
  }

  Future<void> goToLastPage() async {
    if (_currentPage == _totalPages) return;
    await fetchProjects(page: _totalPages);
  }

  Future<void> jumpToPage(int page) async {
    if (_totalPages == null || page < 1 || page > _totalPages!) return;
    await fetchProjects(page: page);
  }

  // Fetch detail (for view modal)
  Future<ProjectDetail?> fetchProjectById({required String projectCode}) async {
    try {
      return await _repository.fetchProjectById(projectCode: projectCode);
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load project', name: 'ProjectsProvider.fetchProjectById.ApiException');
      CustomToast.showToast(e.message ?? 'Failed to load project details', type: ToastType.error);
      return null;
    } catch (e) {
      log(e.toString(), name: 'ProjectsProvider.fetchProjectById.Exception');
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      return null;
    }
  }

  // Create
  Future<void> createProject({required Map<String, dynamic> data}) async {
    _projectsStatus = ProjectsStatus.loading;
    notifyListeners();

    try {
      await _repository.createProject(data: data);
      CustomToast.showToast('Project created successfully', type: ToastType.success);
      _projectsStatus = ProjectsStatus.loaded;
      await fetchProjects();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to create project', name: 'ProjectsProvider.createProject.ApiException');
      CustomToast.showToast(e.message ?? 'Failed to create project', type: ToastType.error);
      _projectsStatus = ProjectsStatus.loaded;
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'ProjectsProvider.createProject.Exception');
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      _projectsStatus = ProjectsStatus.loaded;
      notifyListeners();
    }
  }

  // Update
  Future<void> updateProject({
    required String projectCode,
    required String projectName,
    required String originalProjectName,
  }) async {
    if (projectName == originalProjectName) {
      CustomToast.showToast('No changes to update', type: ToastType.warning);
      return;
    }

    _projectsStatus = ProjectsStatus.loading;
    notifyListeners();

    try {
      await _repository.updateProject(
        projectCode: projectCode,
        data: {'project_name': projectName},
      );
      CustomToast.showToast('Project updated successfully', type: ToastType.success);
      _projectsStatus = ProjectsStatus.loaded;
      await fetchProjects();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to update project', name: 'ProjectsProvider.updateProject.ApiException');
      CustomToast.showToast(e.message ?? 'Failed to update project', type: ToastType.error);
      _projectsStatus = ProjectsStatus.loaded;
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'ProjectsProvider.updateProject.Exception');
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      _projectsStatus = ProjectsStatus.loaded;
      notifyListeners();
    }
  }

  // Delete
  Future<void> deleteProject({required String projectCode}) async {
    _projectsStatus = ProjectsStatus.loading;
    notifyListeners();

    try {
      final message = await _repository.deleteProject(projectCode: projectCode);
      CustomToast.showToast(message ?? 'Project deleted successfully', type: ToastType.success);
      _projectsStatus = ProjectsStatus.loaded;
      await fetchProjects();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to delete project', name: 'ProjectsProvider.deleteProject.ApiException');
      CustomToast.showToast(e.message ?? 'Failed to delete project', type: ToastType.error);
      _projectsStatus = ProjectsStatus.loaded;
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'ProjectsProvider.deleteProject.Exception');
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      _projectsStatus = ProjectsStatus.loaded;
      notifyListeners();
    }
  }

  // Reset all filters
  Future<void> resetFilters() async {
    _selectedProjectTypeId = null;
    _selectedLocationId = null;
    _selectedManagerId = null;
    _filterEmployees = const [];
    _clearSearch();
    await fetchProjects();
  }

  // Model history
  Future<void> fetchModelHistory({bool force = false}) async {
    if (!force && (_modelHistoryStatus == ProjectsStatus.loading || _modelHistoryStatus == ProjectsStatus.loaded)) {
      return;
    }

    _modelHistoryStatus = ProjectsStatus.loading;
    _modelHistoryError = null;
    notifyListeners();

    try {
      final history = await _repository.fetchProjectModelHistory();
      _modelHistory = history;
      _modelHistoryStatus = history.history.isNotEmpty ? ProjectsStatus.loaded : ProjectsStatus.empty;
      notifyListeners();
    } on ApiException catch (e) {
      _modelHistory = null;
      _modelHistoryStatus = ProjectsStatus.error;
      _modelHistoryError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (_) {
      _modelHistory = null;
      _modelHistoryStatus = ProjectsStatus.error;
      _modelHistoryError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  List<String> historyYears() {
    final h = _modelHistory;
    if (h == null) return const [];
    return h.history.map((y) => y.year).toList(growable: false);
  }

  int historyCountForYear(String year) {
    try {
      return _modelHistory!.history.firstWhere((y) => y.year == year).totalEntries;
    } catch (_) {
      return 0;
    }
  }

  List<String> historyMonths(String year) {
    try {
      return _modelHistory!.history.firstWhere((y) => y.year == year).months.map((m) => m.month).toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  int historyCountForMonth({required String year, required String month}) {
    try {
      final y = _modelHistory!.history.firstWhere((yy) => yy.year == year);
      return y.months.firstWhere((m) => m.month == month).totalEntries;
    } catch (_) {
      return 0;
    }
  }

  List<String> historyDates({required String year, required String month}) {
    try {
      final y = _modelHistory!.history.firstWhere((yy) => yy.year == year);
      final m = y.months.firstWhere((mm) => mm.month == month);
      return m.dates.map((d) => d.date).toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  int historyCountForDate({required String year, required String month, required String date}) {
    try {
      final y = _modelHistory!.history.firstWhere((yy) => yy.year == year);
      final m = y.months.firstWhere((mm) => mm.month == month);
      return m.dates.firstWhere((dd) => dd.date == date).entries.length;
    } catch (_) {
      return 0;
    }
  }

  List<AuditHistoryEntry> historyEntries({required String year, required String month, required String date}) {
    try {
      final y = _modelHistory!.history.firstWhere((yy) => yy.year == year);
      final m = y.months.firstWhere((mm) => mm.month == month);
      return m.dates.firstWhere((dd) => dd.date == date).entries;
    } catch (_) {
      return const [];
    }
  }

  // History by ID
  Future<void> fetchHistoryById({required String id, bool force = false}) async {
    if (!force && (_historyByIdStatus == ProjectsStatus.loading ||
        (_historyByIdStatus == ProjectsStatus.loaded && _lastHistoryByIdId == id))) {
      return;
    }

    _lastHistoryByIdId = id;
    _historyByIdStatus = ProjectsStatus.loading;
    _historyByIdError = null;
    notifyListeners();

    try {
      final result = await _repository.fetchProjectHistoryById(projectCode: id);
      _historyById = result;
      _historyByIdStatus = result.history.isEmpty ? ProjectsStatus.empty : ProjectsStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _historyById = null;
      _historyByIdStatus = ProjectsStatus.error;
      _historyByIdError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (_) {
      _historyById = null;
      _historyByIdStatus = ProjectsStatus.error;
      _historyByIdError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }
}