import 'dart:developer';

import 'package:dio/dio.dart' show CancelToken;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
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

class ProjectTypesProvider extends SafeChangeNotifier {
  final ProjectTypesAndWorksRepository _repository;

  ProjectTypesProvider({required ProjectTypesAndWorksRepository repository})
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
  DataUiStatus get projectTypesStatus => list.status;
  DataUiStatus get historyByIdStatus => _historyByIdStatus;

  String? _utilsError;
  String? _historyByIdError;

  String? get utilsError => _utilsError;
  String? get listError => list.error;
  String? get historyByIdError => _historyByIdError;

  // Data
  List<ProjectTypeUtilsCompanyModel> _companies = const [];
  late final list = PagedList<ProjectTypeListItem>(
    fetch: _fetchPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load project types',
  );
  String? _currentSearchQuery;
  String? _selectedCompanyId;

  AuditHistoryByIdResponse<ProjectTypeHistoryByIdData>? _historyById;
  String? _lastHistoryByIdId;

  List<ProjectTypeUtilsCompanyModel> get companies => _companies;
  List<ProjectTypeListItem> get projectTypes => list.items;
  String? get currentSearchQuery => _currentSearchQuery;
  String? get selectedCompanyId => _selectedCompanyId;

  ProjectTypeUtilsCompanyModel? get selectedCompany {
    final id = _selectedCompanyId;
    if (id == null) return null;
    try {
      return _companies.firstWhere((c) => c.id == id);
    } catch (_) {
      return null;
    }
  }

  AuditHistoryByIdResponse<ProjectTypeHistoryByIdData>? get historyById =>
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
          PermissionFeature.projectTypes,
          PermissionAction.view,
        ),
        PermissionCheckRequest(
          PermissionFeature.projectTypes,
          PermissionAction.create,
        ),
        PermissionCheckRequest(
          PermissionFeature.projectTypes,
          PermissionAction.update,
        ),
        PermissionCheckRequest(
          PermissionFeature.projectTypes,
          PermissionAction.delete,
        ),
        PermissionCheckRequest(
          PermissionFeature.projectTypes,
          PermissionAction.auditView,
        ),
        PermissionCheckRequest(
          PermissionFeature.projectTypes,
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

  // Utils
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
      if (_selectedCompanyId == null && _companies.isNotEmpty) {
        _selectedCompanyId = _companies.first.id;
      }
      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(
        e.message ?? 'Failed to load utils',
        name: "ProjectTypesProvider.fetchUtils.ApiException",
      );
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load companies';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: "ProjectTypesProvider.fetchUtils.Exception");
      _utilsStatus = DataUiStatus.error;
      _utilsError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  // Select company
  Future<void> selectCompany(String? id) async {
    _selectedCompanyId = id;
    _currentSearchQuery = null;
    notifyListeners();

    if (id == null) {
      list.reset();
      notifyListeners();
      return;
    }

    await fetchProjectTypes();
  }

  Future<void> handleSearch(String query) async {
    _currentSearchQuery = query.trim().isEmpty ? null : query.trim();
    await fetchProjectTypes();
  }

  void clearSearch() => handleSearch('');

  /// Reads the list from the start, with the filters in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetchProjectTypes({bool silent = false}) async {
    await list.refresh(silent: silent);
  }

  Future<PageResult<ProjectTypeListItem>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final response = await _repository.fetchProjectTypes(
      companyId: _selectedCompanyId ?? '',
      page: page,
      search: _currentSearchQuery,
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
  Future<ProjectTypeDetail?> fetchProjectTypeById({required String id}) async {
    try {
      return await _repository.fetchProjectTypeById(projectTypeId: id);
    } on ApiException catch (e) {
      log(
        e.message ?? 'Failed to load project type',
        name: "ProjectTypesProvider.fetchProjectTypeById.ApiException",
      );
      CustomToast.showToast(
        e.message ?? 'Failed to load project type details',
        type: ToastType.error,
      );
      return null;
    } catch (e) {
      log(
        e.toString(),
        name: "ProjectTypesProvider.fetchProjectTypeById.Exception",
      );
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
      return null;
    }
  }

  // Create
  Future<void> createProjectType({required Map<String, dynamic> data}) async {
    list.isSaving = true;

    try {
      await _repository.createProjectType(data: data);
      CustomToast.showToast(
        'Project type created successfully',
        type: ToastType.success,
      );
      list.isSaving = false;
      await fetchProjectTypes();
    } on ApiException catch (e) {
      log(
        e.message ?? 'Failed to create project type',
        name: "ProjectTypesProvider.createProjectType.ApiException",
      );
      CustomToast.showToast(
        e.message ?? 'Failed to create project type',
        type: ToastType.error,
      );
      list.isSaving = false;
      notifyListeners();
    } catch (e) {
      log(
        e.toString(),
        name: "ProjectTypesProvider.createProjectType.Exception",
      );
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
      list.isSaving = false;
      notifyListeners();
    }
  }

  // Update
  Future<void> updateProjectType({
    required String id,
    required String typeName,
    required String originalTypeName,
  }) async {
    if (typeName == originalTypeName) {
      CustomToast.showToast('No changes to update', type: ToastType.warning);
      return;
    }

    list.isSaving = true;

    try {
      await _repository.updateProjectType(
        projectTypeId: id,
        data: {'type_name': typeName},
      );
      CustomToast.showToast(
        'Project type updated successfully',
        type: ToastType.success,
      );
      list.isSaving = false;
      await fetchProjectTypes(silent: true);
    } on ApiException catch (e) {
      log(
        e.message ?? 'Failed to update project type',
        name: "ProjectTypesProvider.updateProjectType.ApiException",
      );
      CustomToast.showToast(
        e.message ?? 'Failed to update project type',
        type: ToastType.error,
      );
      list.isSaving = false;
      notifyListeners();
    } catch (e) {
      log(
        e.toString(),
        name: "ProjectTypesProvider.updateProjectType.Exception",
      );
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
      list.isSaving = false;
      notifyListeners();
    }
  }

  // Delete
  Future<void> deleteProjectType({required String id}) async {
    list.isSaving = true;

    try {
      final message = await _repository.deleteProjectType(projectTypeId: id);
      CustomToast.showToast(
        message ?? 'Project type deleted successfully',
        type: ToastType.success,
      );
      await fetchProjectTypes(silent: true);
    } on ApiException catch (e) {
      log(
        e.message ?? 'Failed to delete project type',
        name: "ProjectTypesProvider.deleteProjectType.ApiException",
      );
      CustomToast.showToast(
        e.message ?? 'Failed to delete project type',
        type: ToastType.error,
      );
    } catch (e) {
      log(
        e.toString(),
        name: "ProjectTypesProvider.deleteProjectType.Exception",
      );
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    } finally {
      list.isSaving = false;
      notifyListeners();
    }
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
      final result = await _repository.fetchProjectTypeHistoryById(
        projectTypeId: id,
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
}
