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

enum ProjectWorksStatus { initial, loading, loaded, empty, error }

class ProjectWorksProvider extends ChangeNotifier {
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
  ProjectWorksStatus _projectDetailStatus = ProjectWorksStatus.initial;
  String? _projectDetailError;

  ProjectDetail? get projectDetail => _projectDetail;
  ProjectWorksStatus get projectDetailStatus => _projectDetailStatus;
  String? get projectDetailError => _projectDetailError;

  // Works list
  List<ProjectWorkListItem> _works = const [];
  List<ProjectWorkListItem>? _localSearchResults;
  String? _currentSearchQuery;
  String? _selectedStatus;
  ProjectWorksStatus _worksStatus = ProjectWorksStatus.initial;
  String? _worksError;
  int? _currentPage;
  int? _totalPages;

  List<ProjectWorkListItem> get works => _localSearchResults ?? _works;
  String? get selectedStatus => _selectedStatus;
  ProjectWorksStatus get worksStatus => _worksStatus;
  String? get worksError => _worksError;
  int? get currentPage => _currentPage;
  int? get totalPages => _totalPages;
  bool get canGoPrevious => _currentPage != null && _currentPage! > 1;
  bool get canGoNext =>
      _currentPage != null && _totalPages != null && _currentPage! < _totalPages!;

  // Model history
  AuditHistoryResponse? _modelHistory;
  ProjectWorksStatus _modelHistoryStatus = ProjectWorksStatus.initial;
  String? _modelHistoryError;

  AuditHistoryResponse? get modelHistory => _modelHistory;
  ProjectWorksStatus get modelHistoryStatus => _modelHistoryStatus;
  String? get modelHistoryError => _modelHistoryError;

  // History by id
  AuditHistoryByIdResponse<ProjectWorkHistoryByIdData>? _historyById;
  ProjectWorksStatus _historyByIdStatus = ProjectWorksStatus.initial;
  String? _historyByIdError;
  String? _lastHistoryByIdId;

  AuditHistoryByIdResponse<ProjectWorkHistoryByIdData>? get historyById => _historyById;
  ProjectWorksStatus get historyByIdStatus => _historyByIdStatus;
  String? get historyByIdError => _historyByIdError;

  // Initialise for a specific project
  Future<void> initialize({
    required String projectCode,
    required String companyId,
    required BuildContext context,
  }) async {
    _projectCode = projectCode;
    _companyId = companyId;
    _works = const [];
    _localSearchResults = null;
    _currentSearchQuery = null;
    _selectedStatus = null;
    _projectDetail = null;
    _projectDetailStatus = ProjectWorksStatus.initial;
    _worksStatus = ProjectWorksStatus.initial;
    _modelHistory = null;
    _modelHistoryStatus = ProjectWorksStatus.initial;
    _historyById = null;
    _historyByIdStatus = ProjectWorksStatus.initial;
    notifyListeners();

    await checkActionPermissions(context: context);
    if (!context.mounted) return;
    await Future.wait([
      fetchProjectDetail(),
      fetchWorks(),
    ]);
  }

  Future<void> checkActionPermissions({required BuildContext context, bool forceRefresh = false}) async {
    final permissionProvider = context.read<PermissionsProvider>();

    final results = await permissionProvider.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(PermissionFeature.projectWorks, PermissionAction.view),
        PermissionCheckRequest(PermissionFeature.projectWorks, PermissionAction.create),
        PermissionCheckRequest(PermissionFeature.projectWorks, PermissionAction.update),
        PermissionCheckRequest(PermissionFeature.projectWorks, PermissionAction.delete),
        PermissionCheckRequest(PermissionFeature.projectWorks, PermissionAction.auditView),
        PermissionCheckRequest(PermissionFeature.projectWorks, PermissionAction.auditViewModel),
        PermissionCheckRequest(PermissionFeature.project, PermissionAction.view),
        PermissionCheckRequest(PermissionFeature.project, PermissionAction.update),
        PermissionCheckRequest(PermissionFeature.boqManagement, PermissionAction.create),
        PermissionCheckRequest(PermissionFeature.boqItems, PermissionAction.view),
      ],
      userId: permissionProvider.loadedUserId ?? context.read<AuthProvider>().currentUser!.username,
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

  Future<void> fetchProjectDetail() async {
    final code = _projectCode;
    if (code == null) return;

    _projectDetailStatus = ProjectWorksStatus.loading;
    _projectDetailError = null;
    notifyListeners();

    try {
      final detail = await _repository.fetchProjectById(projectCode: code);
      _projectDetail = detail;
      _projectDetailStatus = ProjectWorksStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load project detail', name: 'ProjectWorksProvider.fetchProjectDetail.ApiException');
      _projectDetailStatus = ProjectWorksStatus.error;
      _projectDetailError = e.message ?? 'Failed to load project details';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'ProjectWorksProvider.fetchProjectDetail.Exception');
      _projectDetailStatus = ProjectWorksStatus.error;
      _projectDetailError = 'Network error. Please check your connection and try again.';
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
      CustomToast.showToast('Project updated successfully', type: ToastType.success);
      await fetchProjectDetail();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to update project', name: 'ProjectWorksProvider.updateProject.ApiException');
      CustomToast.showToast(e.message ?? 'Failed to update project', type: ToastType.error);
    } catch (e) {
      log(e.toString(), name: 'ProjectWorksProvider.updateProject.Exception');
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
    }
  }

  // Works list

  Future<void> fetchWorks({int? page, String? searchQuery}) async {
    final code = _projectCode;
    final company = _companyId;
    if (code == null || company == null) return;
    if (_worksStatus == ProjectWorksStatus.loading) return;

    _worksStatus = ProjectWorksStatus.loading;
    _worksError = null;
    notifyListeners();

    try {
      final response = await _repository.fetchProjectWorks(
        companyId: company,
        projectCode: code,
        status: _selectedStatus,
        search: searchQuery,
        page: page,
      );
      _works = response.results;
      _currentPage = response.currentPage;
      _totalPages = response.totalPages;
      _worksStatus = response.results.isEmpty ? ProjectWorksStatus.empty : ProjectWorksStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load works', name: 'ProjectWorksProvider.fetchWorks.ApiException');
      _worksStatus = ProjectWorksStatus.error;
      _worksError = e.message ?? 'Failed to load project works';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'ProjectWorksProvider.fetchWorks.Exception');
      _worksStatus = ProjectWorksStatus.error;
      _worksError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> handleSearch(String query) async {
    if (query.isEmpty) {
      _clearSearch();
      notifyListeners();
      await fetchWorks();
      return;
    }

    final lower = query.toLowerCase();
    final local = _works.where((w) =>
      w.projectWorkName.toLowerCase().contains(lower) ||
      w.projectWorkId.toLowerCase().contains(lower) ||
      w.statusDisplay.toLowerCase().contains(lower) ||
      (w.parentWorkName?.toLowerCase().contains(lower) ?? false)
    ).toList();

    if (local.isNotEmpty) {
      _localSearchResults = local;
      _currentSearchQuery = query;
      notifyListeners();
      return;
    }

    _localSearchResults = null;
    _currentSearchQuery = query;
    notifyListeners();
    await fetchWorks(searchQuery: query);
  }

  void clearSearch() {
    _clearSearch();
    notifyListeners();
    fetchWorks();
  }

  void _clearSearch() {
    _localSearchResults = null;
    _currentSearchQuery = null;
  }

  Future<void> selectStatus(String? status) async {
    _selectedStatus = status;
    _clearSearch();
    notifyListeners();
    await fetchWorks();
  }

  Future<void> goToFirstPage() async {
    if (_currentPage == 1) return;
    await fetchWorks(page: 1);
  }

  Future<void> goToPreviousPage() async {
    if (!canGoPrevious) return;
    await fetchWorks(page: _currentPage! - 1);
  }

  Future<void> goToNextPage() async {
    if (!canGoNext) return;
    await fetchWorks(page: _currentPage! + 1);
  }

  Future<void> goToLastPage() async {
    if (_currentPage == _totalPages) return;
    await fetchWorks(page: _totalPages);
  }

  Future<void> jumpToPage(int page) async {
    if (_totalPages == null || page < 1 || page > _totalPages!) return;
    await fetchWorks(page: page);
  }

  // CRUD

  Future<void> createWork({required Map<String, dynamic> data}) async {
    _worksStatus = ProjectWorksStatus.loading;
    notifyListeners();

    try {
      await _repository.createProjectWork(data: data);
      CustomToast.showToast('Project work created successfully', type: ToastType.success);
      _worksStatus = ProjectWorksStatus.loaded;
      await Future.wait([fetchWorks(), fetchProjectDetail()]);
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to create work', name: 'ProjectWorksProvider.createWork.ApiException');
      CustomToast.showToast(e.message ?? 'Failed to create project work', type: ToastType.error);
      _worksStatus = ProjectWorksStatus.loaded;
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'ProjectWorksProvider.createWork.Exception');
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      _worksStatus = ProjectWorksStatus.loaded;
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

    _worksStatus = ProjectWorksStatus.loading;
    notifyListeners();

    try {
      final data = <String, dynamic>{};
      if (nameChanged) data['project_work_name'] = projectWorkName;
      if (statusChanged) data['project_work_status'] = status;

      await _repository.updateProjectWork(projectWorkId: projectWorkId, data: data);
      CustomToast.showToast('Project work updated successfully', type: ToastType.success);
      _worksStatus = ProjectWorksStatus.loaded;
      await Future.wait([fetchWorks(), fetchProjectDetail()]);
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to update work', name: 'ProjectWorksProvider.updateWork.ApiException');
      CustomToast.showToast(e.message ?? 'Failed to update project work', type: ToastType.error);
      _worksStatus = ProjectWorksStatus.loaded;
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'ProjectWorksProvider.updateWork.Exception');
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      _worksStatus = ProjectWorksStatus.loaded;
      notifyListeners();
    }
  }

  Future<void> deleteWork({required String projectWorkId}) async {
    _worksStatus = ProjectWorksStatus.loading;
    notifyListeners();

    try {
      final message = await _repository.deleteProjectWork(projectWorkId: projectWorkId);
      CustomToast.showToast(message ?? 'Project work deleted successfully', type: ToastType.success);
      _worksStatus = ProjectWorksStatus.loaded;
      await Future.wait([fetchWorks(), fetchProjectDetail()]);
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to delete work', name: 'ProjectWorksProvider.deleteWork.ApiException');
      CustomToast.showToast(e.message ?? 'Failed to delete project work', type: ToastType.error);
      _worksStatus = ProjectWorksStatus.loaded;
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'ProjectWorksProvider.deleteWork.Exception');
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      _worksStatus = ProjectWorksStatus.loaded;
      notifyListeners();
    }
  }

  // Model history

  Future<void> fetchModelHistory({bool force = false}) async {
    if (!force && (_modelHistoryStatus == ProjectWorksStatus.loading || _modelHistoryStatus == ProjectWorksStatus.loaded)) {
      return;
    }

    _modelHistoryStatus = ProjectWorksStatus.loading;
    _modelHistoryError = null;
    notifyListeners();

    try {
      final history = await _repository.fetchProjectWorksModelHistory();
      _modelHistory = history;
      _modelHistoryStatus = history.history.isNotEmpty ? ProjectWorksStatus.loaded : ProjectWorksStatus.empty;
      notifyListeners();
    } on ApiException catch (e) {
      _modelHistory = null;
      _modelHistoryStatus = ProjectWorksStatus.error;
      _modelHistoryError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (_) {
      _modelHistory = null;
      _modelHistoryStatus = ProjectWorksStatus.error;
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

  // History by id

  Future<void> fetchHistoryById({required String id, bool force = false}) async {
    if (!force && (_historyByIdStatus == ProjectWorksStatus.loading ||
        (_historyByIdStatus == ProjectWorksStatus.loaded && _lastHistoryByIdId == id))) {
      return;
    }

    _lastHistoryByIdId = id;
    _historyByIdStatus = ProjectWorksStatus.loading;
    _historyByIdError = null;
    notifyListeners();

    try {
      final result = await _repository.fetchProjectWorkHistoryById(projectWorkId: id);
      _historyById = result;
      _historyByIdStatus = result.history.isEmpty ? ProjectWorksStatus.empty : ProjectWorksStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _historyById = null;
      _historyByIdStatus = ProjectWorksStatus.error;
      _historyByIdError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (_) {
      _historyById = null;
      _historyByIdStatus = ProjectWorksStatus.error;
      _historyByIdError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> createBoqHeader({required Map<String, dynamic> data}) async {

    try {
      await _repository.createBoqHeader(data: data);
      CustomToast.showToast('BOQ header created successfully', type: ToastType.success);
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to create BOQ header', name: 'BoqManagementProvider.createBoqHeader');
      CustomToast.showToast(e.message ?? 'Failed to create BOQ header', type: ToastType.error);
    } catch (e) {
      log(e.toString(), name: 'BoqManagementProvider.createBoqHeader.Exception');
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
    }
  }

  Future<String?> previewBoqHeaderCode({required Map<String, dynamic> data}) async {
    try {
      return await _repository.previewBoqHeaderCode(data: data);
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to preview BOQ code', name: 'BoqManagementProvider.previewBoqHeaderCode');
      CustomToast.showToast(e.message ?? 'Failed to preview BOQ code', type: ToastType.error);
      return null;
    } catch (_) {
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      return null;
    }
  }

}
