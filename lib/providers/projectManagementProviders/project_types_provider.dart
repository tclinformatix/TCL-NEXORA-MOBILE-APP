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

class ProjectTypesProvider extends ChangeNotifier {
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
  ProjectTypesStatus _utilsStatus = ProjectTypesStatus.initial;
  ProjectTypesStatus _projectTypesStatus = ProjectTypesStatus.initial;
  ProjectTypesStatus _modelHistoryStatus = ProjectTypesStatus.initial;
  ProjectTypesStatus _historyByIdStatus = ProjectTypesStatus.initial;

  ProjectTypesStatus get utilsStatus => _utilsStatus;
  ProjectTypesStatus get projectTypesStatus => _projectTypesStatus;
  ProjectTypesStatus get modelHistoryStatus => _modelHistoryStatus;
  ProjectTypesStatus get historyByIdStatus => _historyByIdStatus;

  int? _currentPage;
  int? _totalPages;

  int? get currentPage => _currentPage;
  int? get totalPages => _totalPages;

  bool get canGoPrevious => _currentPage != null && _currentPage! > 1;
  bool get canGoNext => _currentPage != null && _currentPage! < _totalPages!;


  String? _utilsError;
  String? _listError;
  String? _modelHistoryError;
  String? _historyByIdError;

  String? get utilsError => _utilsError;
  String? get listError => _listError;
  String? get modelHistoryError => _modelHistoryError;
  String? get historyByIdError => _historyByIdError;

  // Data
  List<ProjectTypeCompanyModel> _companies = const [];
  List<ProjectTypeListItem> _projectTypes = const [];
  String? _selectedCompanyId;

  AuditHistoryResponse? _modelHistory;
  AuditHistoryByIdResponse<ProjectTypeHistoryByIdData>? _historyById;
  String? _lastHistoryByIdId;

  List<ProjectTypeCompanyModel> get companies => _companies;
  List<ProjectTypeListItem> get projectTypes => _projectTypes;
  String? get selectedCompanyId => _selectedCompanyId;

  ProjectTypeCompanyModel? get selectedCompany {
    final id = _selectedCompanyId;
    if (id == null) return null;
    try {
      return _companies.firstWhere((c) => c.id == id);
    } catch (_) {
      return null;
    }
  }

  AuditHistoryResponse? get modelHistory => _modelHistory;
  AuditHistoryByIdResponse<ProjectTypeHistoryByIdData>? get historyById => _historyById;

  // Permissions
  Future<void> checkActionPermissions({bool? forceRefresh, required BuildContext context}) async {
    final permissionProvider = context.read<PermissionsProvider>();

    final results = await permissionProvider.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(PermissionFeature.projectTypes, PermissionAction.view),
        PermissionCheckRequest(PermissionFeature.projectTypes, PermissionAction.create),
        PermissionCheckRequest(PermissionFeature.projectTypes, PermissionAction.update),
        PermissionCheckRequest(PermissionFeature.projectTypes, PermissionAction.delete),
        PermissionCheckRequest(PermissionFeature.projectTypes, PermissionAction.auditView),
        PermissionCheckRequest(PermissionFeature.projectTypes, PermissionAction.auditViewModel),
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

  // Utils
  Future<void> fetchUtils({bool force = false}) async {
    if (!force && (_utilsStatus == ProjectTypesStatus.loading || _utilsStatus == ProjectTypesStatus.loaded)) {
      return;
    }

    _utilsStatus = ProjectTypesStatus.loading;
    _utilsError = null;
    notifyListeners();

    try {
      final utils = await _repository.fetchUtils();
      _companies = utils.companies;
      if (_selectedCompanyId == null && _companies.isNotEmpty) {
        _selectedCompanyId = _companies.first.id;
      }
      _utilsStatus = ProjectTypesStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load utils', name: "ProjectTypesProvider.fetchUtils.ApiException");
      _utilsStatus = ProjectTypesStatus.error;
      _utilsError = e.message ?? 'Failed to load companies';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: "ProjectTypesProvider.fetchUtils.Exception");
      _utilsStatus = ProjectTypesStatus.error;
      _utilsError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  // Select company
  Future<void> selectCompany(String? id) async {
    _selectedCompanyId = id;
    notifyListeners();

    if (id == null) {
      _projectTypes = const [];
      _projectTypesStatus = ProjectTypesStatus.empty;
      notifyListeners();
      return;
    }

    await fetchProjectTypes();
  }

  // Fetch list
  Future<void> fetchProjectTypes({int? page}) async {
    if (_projectTypesStatus == ProjectTypesStatus.loading) return;

    _projectTypesStatus = ProjectTypesStatus.loading;
    _listError = null;
    notifyListeners();

    try {
      final response = await _repository.fetchProjectTypes(
        companyId: _selectedCompanyId ?? '',
        page: page
      );
      _projectTypes = response.results;
      _currentPage = response.currentPage;
      _totalPages = response.totalPages;
      _projectTypesStatus = response.results.isEmpty ? ProjectTypesStatus.empty : ProjectTypesStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load project types', name: "ProjectTypesProvider.fetchProjectTypes.ApiException");
      _projectTypesStatus = ProjectTypesStatus.error;
      _listError = e.message ?? 'Failed to load project types';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: "ProjectTypesProvider.fetchProjectTypes.Exception");
      _projectTypesStatus = ProjectTypesStatus.error;
      _listError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> goToFirstPage() async {
    if (_currentPage == 1) return;
    await fetchProjectTypes(page: 1);
  }

  Future<void> goToPreviousPage() async {
    if (!canGoPrevious) return;
    await fetchProjectTypes(page: _currentPage! - 1);
  }

  Future<void> goToNextPage() async {
    if (!canGoNext) return;
    await fetchProjectTypes(page: _currentPage! + 1);
  }

  Future<void> goToLastPage() async {
    if (_currentPage == _totalPages) return;
    await fetchProjectTypes(page: _totalPages);
  }

  Future<void> jumpToPage(int page) async {
    if (page < 1 || page > _totalPages!) return;
    await fetchProjectTypes(page: page);
  }

  // Fetch detail (for view modal)
  Future<ProjectTypeDetail?> fetchProjectTypeById({required String id}) async {
    try {
      return await _repository.fetchProjectTypeById(projectTypeId: id);
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load project type', name: "ProjectTypesProvider.fetchProjectTypeById.ApiException");
      CustomToast.showToast(e.message ?? 'Failed to load project type details', type: ToastType.error);
      return null;
    } catch (e) {
      log(e.toString(), name: "ProjectTypesProvider.fetchProjectTypeById.Exception");
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      return null;
    }
  }

  // Create
  Future<void> createProjectType({required Map<String, dynamic> data}) async {
    _projectTypesStatus = ProjectTypesStatus.loading;
    notifyListeners();

    try {
      await _repository.createProjectType(data: data);
      CustomToast.showToast('Project type created successfully', type: ToastType.success);
      _projectTypesStatus = ProjectTypesStatus.loaded;
      await fetchProjectTypes();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to create project type', name: "ProjectTypesProvider.createProjectType.ApiException");
      CustomToast.showToast(e.message ?? 'Failed to create project type', type: ToastType.error);
      _projectTypesStatus = ProjectTypesStatus.loaded;
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: "ProjectTypesProvider.createProjectType.Exception");
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      _projectTypesStatus = ProjectTypesStatus.loaded;
      notifyListeners();
    }
  }

  // Update
  Future<void> updateProjectType({required String id, required String typeName, required String originalTypeName}) async {
    if (typeName == originalTypeName) {
      CustomToast.showToast('No changes to update', type: ToastType.warning);
      return;
    }

    _projectTypesStatus = ProjectTypesStatus.loading;
    notifyListeners();

    try {
      await _repository.updateProjectType(projectTypeId: id, data: {'type_name': typeName});
      CustomToast.showToast('Project type updated successfully', type: ToastType.success);
      _projectTypesStatus = ProjectTypesStatus.loaded;
      await fetchProjectTypes();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to update project type', name: "ProjectTypesProvider.updateProjectType.ApiException");
      CustomToast.showToast(e.message ?? 'Failed to update project type', type: ToastType.error);
      _projectTypesStatus = ProjectTypesStatus.loaded;
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: "ProjectTypesProvider.updateProjectType.Exception");
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      _projectTypesStatus = ProjectTypesStatus.loaded;
      notifyListeners();
    }
  }

  // Delete
  Future<void> deleteProjectType({required String id}) async {
    _projectTypesStatus = ProjectTypesStatus.loading;
    notifyListeners();

    try {
      final message = await _repository.deleteProjectType(projectTypeId: id);
      CustomToast.showToast(message ?? 'Project type deleted successfully', type: ToastType.success);
      await fetchProjectTypes();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to delete project type', name: "ProjectTypesProvider.deleteProjectType.ApiException");
      CustomToast.showToast(e.message ?? 'Failed to delete project type', type: ToastType.error);
    } catch (e) {
      log(e.toString(), name: "ProjectTypesProvider.deleteProjectType.Exception");
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
    } finally {
      _projectTypesStatus = ProjectTypesStatus.loaded;
      notifyListeners();
    }
  }

  // Model history
  Future<void> fetchModelHistory({bool force = false}) async {
    if (!force && (_modelHistoryStatus == ProjectTypesStatus.loading || _modelHistoryStatus == ProjectTypesStatus.loaded)) {
      return;
    }

    _modelHistoryStatus = ProjectTypesStatus.loading;
    _modelHistoryError = null;
    notifyListeners();

    try {
      final history = await _repository.fetchProjectTypeModelHistory();
      _modelHistory = history;
      _modelHistoryStatus = history.history.isNotEmpty ? ProjectTypesStatus.loaded : ProjectTypesStatus.empty;
      notifyListeners();
    } on ApiException catch (e) {
      _modelHistory = null;
      _modelHistoryStatus = ProjectTypesStatus.error;
      _modelHistoryError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (_) {
      _modelHistory = null;
      _modelHistoryStatus = ProjectTypesStatus.error;
      _modelHistoryError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  // History helpers (same pattern as voucher type provider)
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
    if (!force && (_historyByIdStatus == ProjectTypesStatus.loading ||
        (_historyByIdStatus == ProjectTypesStatus.loaded && _lastHistoryByIdId == id))) {
      return;
    }

    _lastHistoryByIdId = id;
    _historyByIdStatus = ProjectTypesStatus.loading;
    _historyByIdError = null;
    notifyListeners();

    try {
      final result = await _repository.fetchProjectTypeHistoryById(projectTypeId: id);
      _historyById = result;
      _historyByIdStatus = result.history.isEmpty ? ProjectTypesStatus.empty : ProjectTypesStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _historyById = null;
      _historyByIdStatus = ProjectTypesStatus.error;
      _historyByIdError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (_) {
      _historyById = null;
      _historyByIdStatus = ProjectTypesStatus.error;
      _historyByIdError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }
}
