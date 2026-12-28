import 'dart:developer';

import 'package:dio/dio.dart' show CancelToken;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../models/projectManagement/project/project_models.dart';
import '../../models/projectManagement/project/project_types_models.dart';
import '../../repositories/projectManagementRepositories/project_types_and_works_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../common/paged_list.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

class ProjectsProvider extends SafeChangeNotifier {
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
  DataUiStatus _utilsStatus = DataUiStatus.initial;
  DataUiStatus _historyByIdStatus = DataUiStatus.initial;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get projectsStatus => list.status;
  DataUiStatus get historyByIdStatus => _historyByIdStatus;

  // Errors
  String? _utilsError;
  String? _historyByIdError;

  String? get utilsError => _utilsError;
  String? get listError => list.error;
  String? get historyByIdError => _historyByIdError;

  // Filter/utils data
  List<ProjectTypeUtilsCompanyModel> _companies = const [];
  List<ProjectUtilsProjectType> _filterProjectTypes = const [];
  List<ProjectUtilsLocation> _filterLocations = const [];
  List<ProjectUtilsEmployee> _filterEmployees = const [];

  List<ProjectTypeUtilsCompanyModel> get companies => _companies;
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

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedProjectTypeId != null ? 1 : 0) +
      (_selectedLocationId != null ? 1 : 0) +
      (_selectedManagerId != null ? 1 : 0);
  String? get selectedLocationId => _selectedLocationId;
  String? get selectedManagerId => _selectedManagerId;

  ProjectTypeUtilsCompanyModel? get selectedCompany {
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

  late final list = PagedList<ProjectListItem>(
    fetch: _fetchPage,
    idOf: (item) => item.projectCode,
    notify: notifyListeners,
    failure: 'Failed to load projects',
  );
  String? _currentSearchQuery;

  List<ProjectListItem> get projects => list.items;
  String? get currentSearchQuery => _currentSearchQuery;

  // History
  AuditHistoryByIdResponse<ProjectHistoryByIdData>? _historyById;
  String? _lastHistoryByIdId;

  AuditHistoryByIdResponse<ProjectHistoryByIdData>? get historyById =>
      _historyById;

  // Permissions
  Future<void> checkActionPermissions({
    bool? forceRefresh,
    required BuildContext context,
  }) async {
    final permissionProvider = context.read<PermissionsProvider>();

    final results = await permissionProvider.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(
          PermissionFeature.project,
          PermissionAction.view,
        ),
        PermissionCheckRequest(
          PermissionFeature.project,
          PermissionAction.create,
        ),
        PermissionCheckRequest(
          PermissionFeature.project,
          PermissionAction.update,
        ),
        PermissionCheckRequest(
          PermissionFeature.project,
          PermissionAction.delete,
        ),
        PermissionCheckRequest(
          PermissionFeature.project,
          PermissionAction.auditView,
        ),
        PermissionCheckRequest(
          PermissionFeature.project,
          PermissionAction.auditViewModel,
        ),
      ],
      userId:
          permissionProvider.loadedUserId ??
          context.read<AuthProvider>().currentUser!.username,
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
    if (!force &&
        (_utilsStatus == DataUiStatus.loading ||
            _utilsStatus == DataUiStatus.loaded)) {
      return;
    }

    _utilsStatus = DataUiStatus.loading;
    _utilsError = null;
    notifyListeners();

    try {
      final utils = await _repository.fetchProjectsUtils();
      _companies = utils.companies;
      if (_selectedCompanyId == null && _companies.isNotEmpty) {
        _selectedCompanyId = _companies.first.id;
      }
      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(
        e.message ?? 'Failed to load utils',
        name: 'ProjectsProvider.fetchUtils.ApiException',
      );
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load companies';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'ProjectsProvider.fetchUtils.Exception');
      _utilsStatus = DataUiStatus.error;
      _utilsError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  // Fetch filter data (project types & locations) for selected company
  Future<void> fetchFilterUtilsForCompany(String companyId) =>
      _fetchUtilsForCompany(companyId);

  Future<void> _fetchUtilsForCompany(String companyId) async {
    _utilsStatus = DataUiStatus.loading;
    _utilsError = null;
    notifyListeners();

    try {
      final utils = await _repository.fetchProjectsUtils(companyId: companyId);
      _filterProjectTypes = utils.projectTypes;
      _filterLocations = utils.locations;
      _filterEmployees = const [];
      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(
        e.message ?? 'Failed to load company filter data',
        name: 'ProjectsProvider._fetchUtilsForCompany',
      );
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load company filter data';
      notifyListeners();
    } catch (e) {
      log(
        e.toString(),
        name: 'ProjectsProvider._fetchUtilsForCompany.Exception',
      );
      _utilsStatus = DataUiStatus.error;
      _utilsError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  // Fetch employees for selected location
  Future<void> _fetchUtilsForLocation(
    String companyId,
    String locationId,
  ) async {
    _utilsStatus = DataUiStatus.loading;
    _utilsError = null;
    notifyListeners();
    try {
      final utils = await _repository.fetchProjectsUtils(
        companyId: companyId,
        locationId: locationId,
      );
      _filterEmployees = utils.employees;
      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(
        e.message ?? 'Failed to load location filter data',
        name: 'ProjectsProvider._fetchUtilsForLocation',
      );
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load location filter data';
      notifyListeners();
    } catch (e) {
      log(
        e.toString(),
        name: 'ProjectsProvider._fetchUtilsForLocation.Exception',
      );
      _utilsStatus = DataUiStatus.error;
      _utilsError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  // Fetch project types and location for a company (used by create/edit form)
  Future<ProjectsUtilsModel?> fetchUtilsForCompanyAndLocation({
    required String companyId,
    String? locationId,
  }) async {
    try {
      final utils = await _repository.fetchProjectsUtils(
        companyId: companyId,
        locationId: locationId,
      );
      return utils;
    } catch (_) {
      return null;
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
    _currentSearchQuery = null;
    notifyListeners();

    if (id == null) {
      list.reset();
      notifyListeners();
      return;
    }

    await Future.wait([_fetchUtilsForCompany(id), fetchProjects()]);
  }

  // Select project type filter
  void setSelectedProjectTypeId(String? id) {
    _selectedProjectTypeId = id;
    notifyListeners();
  }

  Future<void> selectProjectType(String? id) async {
    _selectedProjectTypeId = id;
    _currentSearchQuery = null;
    notifyListeners();
    await fetchProjects();
  }

  // Select location filter — cascades to fetch employees
  Future<void> selectLocation(String? id) async {
    _selectedLocationId = id;
    _selectedManagerId = null;
    _filterEmployees = const [];
    _currentSearchQuery = null;
    notifyListeners();

    if (id != null && _selectedCompanyId != null) {
      await _fetchUtilsForLocation(_selectedCompanyId!, id);
    }
    await fetchProjects();
  }

  // Select manager filter
  Future<void> selectManager(String? id) async {
    _selectedManagerId = id;
    _currentSearchQuery = null;
    notifyListeners();
    await fetchProjects();
  }

  //

  Future<void> handleSearch(String query) async {
    _currentSearchQuery = query.trim().isEmpty ? null : query.trim();
    await fetchProjects();
  }

  void clearSearch() => handleSearch('');

  /// Reads the list from the start, with the filters in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetchProjects({bool silent = false}) async {
    await list.refresh(silent: silent);
  }

  Future<PageResult<ProjectListItem>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final response = await _repository.fetchProjects(
      companyId: _selectedCompanyId ?? '',
      projectTypeId: _selectedProjectTypeId,
      locationId: _selectedLocationId,
      managerId: _selectedManagerId,
      search: _currentSearchQuery,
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

  // Fetch detail (for view modal)
  Future<ProjectDetail?> fetchProjectById({required String projectCode}) async {
    try {
      return await _repository.fetchProjectById(projectCode: projectCode);
    } on ApiException catch (e) {
      log(
        e.message ?? 'Failed to load project',
        name: 'ProjectsProvider.fetchProjectById.ApiException',
      );
      CustomToast.showToast(
        e.message ?? 'Failed to load project details',
        type: ToastType.error,
      );
      return null;
    } catch (e) {
      log(e.toString(), name: 'ProjectsProvider.fetchProjectById.Exception');
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
      return null;
    }
  }

  // Create
  Future<void> createProject({required Map<String, dynamic> data}) async {
    list.isSaving = true;

    try {
      await _repository.createProject(data: data);
      CustomToast.showToast(
        'Project created successfully',
        type: ToastType.success,
      );
      list.isSaving = false;
      await fetchProjects();
    } on ApiException catch (e) {
      log(
        e.message ?? 'Failed to create project',
        name: 'ProjectsProvider.createProject.ApiException',
      );
      CustomToast.showToast(
        e.message ?? 'Failed to create project',
        type: ToastType.error,
      );
      list.isSaving = false;
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'ProjectsProvider.createProject.Exception');
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
      list.isSaving = false;
      notifyListeners();
    }
  }

  // Update
  Future<void> updateProject({
    required String projectCode,
    required Map<String, dynamic> data,
  }) async {
    list.isSaving = true;

    try {
      await _repository.updateProject(projectCode: projectCode, data: data);
      CustomToast.showToast(
        'Project updated successfully',
        type: ToastType.success,
      );
      list.isSaving = false;
      await fetchProjects(silent: true);
    } on ApiException catch (e) {
      log(
        e.message ?? 'Failed to update project',
        name: 'ProjectsProvider.updateProject.ApiException',
      );
      CustomToast.showToast(
        e.message ?? 'Failed to update project',
        type: ToastType.error,
      );
      list.isSaving = false;
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'ProjectsProvider.updateProject.Exception');
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
      list.isSaving = false;
      notifyListeners();
    }
  }

  // Delete
  Future<void> deleteProject({required String projectCode}) async {
    list.isSaving = true;

    try {
      final message = await _repository.deleteProject(projectCode: projectCode);
      CustomToast.showToast(
        message ?? 'Project deleted successfully',
        type: ToastType.success,
      );
      list.isSaving = false;
      await fetchProjects(silent: true);
    } on ApiException catch (e) {
      log(
        e.message ?? 'Failed to delete project',
        name: 'ProjectsProvider.deleteProject.ApiException',
      );
      CustomToast.showToast(
        e.message ?? 'Failed to delete project',
        type: ToastType.error,
      );
      list.isSaving = false;
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'ProjectsProvider.deleteProject.Exception');
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
      list.isSaving = false;
      notifyListeners();
    }
  }

  // Reset all filters
  Future<void> resetFilters() async {
    _selectedProjectTypeId = null;
    _selectedLocationId = null;
    _selectedManagerId = null;
    _filterEmployees = const [];
    _currentSearchQuery = null;
    await fetchProjects();
  }

  // History by ID
  Future<void> fetchHistoryById({
    required String id,
    bool force = false,
  }) async {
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
      final result = await _repository.fetchProjectHistoryById(projectCode: id);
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
}
