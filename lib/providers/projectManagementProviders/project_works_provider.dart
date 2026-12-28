import 'dart:developer';

import 'package:dio/dio.dart' show CancelToken;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../models/projectManagement/project/project_models.dart';
import '../../models/projectManagement/project/project_types_models.dart';
import '../../models/projectManagement/project/project_works_models.dart';
import '../../repositories/projectManagementRepositories/project_types_and_works_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../common/paged_list.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

class ProjectWorksProvider extends SafeChangeNotifier {
  final ProjectTypesAndWorksRepository _repository;

  ProjectWorksProvider({required ProjectTypesAndWorksRepository repository})
    : _repository = repository;

  // Current context
  String? _projectCode;
  String? _companyId;

  String? get projectCode => _projectCode;
  String? get companyId => _companyId;

  // Permissions — project_works feature
  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;
  bool _hasEditPermission = false;
  bool _hasDeletePermission = false;
  bool _hasAuditViewPermission = false;
  bool _hasAuditViewModelPermission = false;
  // project feature
  bool _hasProjectViewPermission = false;
  bool _hasProjectUpdatePermission = false;
  // boq header create and boq items view permissions
  bool _hasBoqHeaderCreatePermission = false;
  bool _hasBoqItemsViewPermission = false;

  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;
  bool get hasEditPermission => _hasEditPermission;
  bool get hasDeletePermission => _hasDeletePermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;
  bool get hasAuditViewModelPermission => _hasAuditViewModelPermission;
  bool get hasProjectViewPermission => _hasProjectViewPermission;
  bool get hasProjectUpdatePermission => _hasProjectUpdatePermission;
  bool get hasBoqHeaderCreatePermission => _hasBoqHeaderCreatePermission;
  bool get hasBoqItemsViewPermission => _hasBoqItemsViewPermission;

  // Project detail
  ProjectDetail? _projectDetail;
  DataUiStatus _projectDetailStatus = DataUiStatus.initial;
  String? _projectDetailError;

  ProjectDetail? get projectDetail => _projectDetail;
  DataUiStatus get projectDetailStatus => _projectDetailStatus;
  String? get projectDetailError => _projectDetailError;

  late final list = PagedList<ProjectWorkListItem>(
    fetch: _fetchPage,
    idOf: (item) => item.projectWorkId,
    notify: notifyListeners,
    failure: 'Failed to load project works',
  );
  String? _searchQuery;
  String? _selectedStatus;

  List<ProjectWorkListItem> get works => list.items;
  String? get selectedStatus => _selectedStatus;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount => (_selectedStatus != null ? 1 : 0);
  DataUiStatus get worksStatus => list.status;
  String? get worksError => list.error;

  // History by id
  AuditHistoryByIdResponse<ProjectWorkHistoryByIdData>? _historyById;
  DataUiStatus _historyByIdStatus = DataUiStatus.initial;
  String? _historyByIdError;
  String? _lastHistoryByIdId;

  AuditHistoryByIdResponse<ProjectWorkHistoryByIdData>? get historyById =>
      _historyById;
  DataUiStatus get historyByIdStatus => _historyByIdStatus;
  String? get historyByIdError => _historyByIdError;

  // Initialise for a specific project
  Future<void> initialize({
    required String projectCode,
    required String companyId,
    required BuildContext context,
  }) async {
    _projectCode = projectCode;
    _companyId = companyId;
    list.reset();
    _searchQuery = null;
    _selectedStatus = null;
    _projectDetail = null;
    _projectDetailStatus = DataUiStatus.initial;
    _historyById = null;
    _historyByIdStatus = DataUiStatus.initial;
    notifyListeners();

    await checkActionPermissions(context: context);
    if (!context.mounted) return;
    await Future.wait([fetchProjectDetail(), fetchWorks()]);
  }

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    final permissionProvider = context.read<PermissionsProvider>();

    final results = await permissionProvider.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(
          PermissionFeature.projectWorks,
          PermissionAction.view,
        ),
        PermissionCheckRequest(
          PermissionFeature.projectWorks,
          PermissionAction.create,
        ),
        PermissionCheckRequest(
          PermissionFeature.projectWorks,
          PermissionAction.update,
        ),
        PermissionCheckRequest(
          PermissionFeature.projectWorks,
          PermissionAction.delete,
        ),
        PermissionCheckRequest(
          PermissionFeature.projectWorks,
          PermissionAction.auditView,
        ),
        PermissionCheckRequest(
          PermissionFeature.projectWorks,
          PermissionAction.auditViewModel,
        ),
        PermissionCheckRequest(
          PermissionFeature.project,
          PermissionAction.view,
        ),
        PermissionCheckRequest(
          PermissionFeature.project,
          PermissionAction.update,
        ),
        PermissionCheckRequest(
          PermissionFeature.boqManagement,
          PermissionAction.create,
        ),
        PermissionCheckRequest(
          PermissionFeature.boqItems,
          PermissionAction.view,
        ),
      ],
      userId:
          permissionProvider.loadedUserId ??
          context.read<AuthProvider>().currentUser!.username,
      forceRefresh: forceRefresh,
    );

    for (final result in results) {
      if (result.feature == PermissionFeature.projectWorks) {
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
      } else if (result.feature == PermissionFeature.project) {
        switch (result.action) {
          case PermissionAction.view:
            _hasProjectViewPermission = result.allowed;
            break;
          case PermissionAction.update:
            _hasProjectUpdatePermission = result.allowed;
            break;
        }
      } else if (result.feature == PermissionFeature.boqManagement) {
        switch (result.action) {
          case PermissionAction.create:
            _hasBoqHeaderCreatePermission = result.allowed;
            break;
        }
      } else if (result.feature == PermissionFeature.boqItems) {
        switch (result.action) {
          case PermissionAction.view:
            _hasBoqItemsViewPermission = result.allowed;
            break;
        }
      }
    }
    notifyListeners();
  }

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  String? _utilsError;

  DataUiStatus get utilsStatus => _utilsStatus;
  String? get utilsError => _utilsError;

  List<ProjectTypeUtilsCompanyModel> _companies = const [];
  List<ProjectTypeUtilsCompanyModel> get companies => _companies;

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

  Future<void> fetchProjectDetail() async {
    final code = _projectCode;
    if (code == null) return;

    _projectDetailStatus = DataUiStatus.loading;
    _projectDetailError = null;
    notifyListeners();

    try {
      final detail = await _repository.fetchProjectById(projectCode: code);
      _projectDetail = detail;
      _projectDetailStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(
        e.message ?? 'Failed to load project detail',
        name: 'ProjectWorksProvider.fetchProjectDetail.ApiException',
      );
      _projectDetailStatus = DataUiStatus.error;
      _projectDetailError = e.message ?? 'Failed to load project details';
      notifyListeners();
    } catch (e) {
      log(
        e.toString(),
        name: 'ProjectWorksProvider.fetchProjectDetail.Exception',
      );
      _projectDetailStatus = DataUiStatus.error;
      _projectDetailError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> updateProject({
    required String projectCode,
    required String projectName,
    required String originalProjectName,
  }) async {
    if (projectName == originalProjectName) {
      CustomToast.showToast('No changes to update', type: ToastType.warning);
      return;
    }

    try {
      await _repository.updateProject(
        projectCode: projectCode,
        data: {'project_name': projectName},
      );
      CustomToast.showToast(
        'Project updated successfully',
        type: ToastType.success,
      );
      await fetchProjectDetail();
    } on ApiException catch (e) {
      log(
        e.message ?? 'Failed to update project',
        name: 'ProjectWorksProvider.updateProject.ApiException',
      );
      CustomToast.showToast(
        e.message ?? 'Failed to update project',
        type: ToastType.error,
      );
    } catch (e) {
      log(e.toString(), name: 'ProjectWorksProvider.updateProject.Exception');
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
  }

  // Works list

  /// Reads the list from the start, with the filters in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetchWorks({bool silent = false}) async {
    if (_projectCode == null || _companyId == null) return;
    await list.refresh(silent: silent);
  }

  Future<PageResult<ProjectWorkListItem>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final response = await _repository.fetchProjectWorks(
      companyId: _companyId!,
      projectCode: _projectCode!,
      status: _selectedStatus,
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

  Future<void> handleSearch(String query) async {
    _searchQuery = query.trim().isEmpty ? null : query.trim();
    await fetchWorks();
  }

  void clearSearch() => handleSearch('');

  Future<void> selectStatus(String? status) async {
    _selectedStatus = status;
    _searchQuery = null;
    notifyListeners();
    await fetchWorks();
  }

  // CRUD

  Future<void> createWork({required Map<String, dynamic> data}) async {
    list.isSaving = true;

    try {
      await _repository.createProjectWork(data: data);
      CustomToast.showToast(
        'Project work created successfully',
        type: ToastType.success,
      );
      list.isSaving = false;
      await Future.wait([fetchWorks(), fetchProjectDetail()]);
    } on ApiException catch (e) {
      log(
        e.message ?? 'Failed to create work',
        name: 'ProjectWorksProvider.createWork.ApiException',
      );
      CustomToast.showToast(
        e.message ?? 'Failed to create project work',
        type: ToastType.error,
      );
      list.isSaving = false;
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'ProjectWorksProvider.createWork.Exception');
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
      list.isSaving = false;
      notifyListeners();
    }
  }

  Future<void> updateWork({
    required String projectWorkId,
    required String projectWorkName,
    required String originalName,
    String? status,
    String? originalStatus,
  }) async {
    final nameChanged = projectWorkName != originalName;
    final statusChanged = status != null && status != originalStatus;
    if (!nameChanged && !statusChanged) {
      CustomToast.showToast('No changes to update', type: ToastType.warning);
      return;
    }

    list.isSaving = true;

    try {
      final data = <String, dynamic>{};
      if (nameChanged) data['project_work_name'] = projectWorkName;
      if (statusChanged) data['project_work_status'] = status;

      await _repository.updateProjectWork(
        projectWorkId: projectWorkId,
        data: data,
      );
      CustomToast.showToast(
        'Project work updated successfully',
        type: ToastType.success,
      );
      list.isSaving = false;
      await Future.wait([fetchWorks(silent: true), fetchProjectDetail()]);
    } on ApiException catch (e) {
      log(
        e.message ?? 'Failed to update work',
        name: 'ProjectWorksProvider.updateWork.ApiException',
      );
      CustomToast.showToast(
        e.message ?? 'Failed to update project work',
        type: ToastType.error,
      );
      list.isSaving = false;
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'ProjectWorksProvider.updateWork.Exception');
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
      list.isSaving = false;
      notifyListeners();
    }
  }

  Future<void> deleteWork({required String projectWorkId}) async {
    list.isSaving = true;

    try {
      final message = await _repository.deleteProjectWork(
        projectWorkId: projectWorkId,
      );
      CustomToast.showToast(
        message ?? 'Project work deleted successfully',
        type: ToastType.success,
      );
      list.isSaving = false;
      await Future.wait([fetchWorks(silent: true), fetchProjectDetail()]);
    } on ApiException catch (e) {
      log(
        e.message ?? 'Failed to delete work',
        name: 'ProjectWorksProvider.deleteWork.ApiException',
      );
      CustomToast.showToast(
        e.message ?? 'Failed to delete project work',
        type: ToastType.error,
      );
      list.isSaving = false;
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'ProjectWorksProvider.deleteWork.Exception');
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
      list.isSaving = false;
      notifyListeners();
    }
  }

  // History by id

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
      final result = await _repository.fetchProjectWorkHistoryById(
        projectWorkId: id,
      );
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

  Future<void> createBoqHeader({required Map<String, dynamic> data}) async {
    try {
      await _repository.createBoqHeader(data: data);
      CustomToast.showToast(
        'BOQ header created successfully',
        type: ToastType.success,
      );
    } on ApiException catch (e) {
      log(
        e.message ?? 'Failed to create BOQ header',
        name: 'BoqManagementProvider.createBoqHeader',
      );
      CustomToast.showToast(
        e.message ?? 'Failed to create BOQ header',
        type: ToastType.error,
      );
    } catch (e) {
      log(
        e.toString(),
        name: 'BoqManagementProvider.createBoqHeader.Exception',
      );
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
  }

  Future<String?> previewBoqHeaderCode({
    required Map<String, dynamic> data,
  }) async {
    try {
      return await _repository.previewBoqHeaderCode(data: data);
    } on ApiException catch (e) {
      log(
        e.message ?? 'Failed to preview BOQ code',
        name: 'BoqManagementProvider.previewBoqHeaderCode',
      );
      CustomToast.showToast(
        e.message ?? 'Failed to preview BOQ code',
        type: ToastType.error,
      );
      return null;
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
      return null;
    }
  }
}
