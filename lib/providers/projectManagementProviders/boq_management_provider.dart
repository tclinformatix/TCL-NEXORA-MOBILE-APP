import 'dart:developer';

import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/projectManagementRepositories/boq_management_and_items_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';

enum BoqManagementStatus { initial, loading, loaded, empty, error }

class BoqManagementProvider extends ChangeNotifier {
  final BoqManagementRepository _repository;

  BoqManagementProvider({required BoqManagementRepository repository})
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
  BoqManagementStatus _utilsStatus = BoqManagementStatus.initial;
  BoqManagementStatus _listStatus = BoqManagementStatus.initial;
  BoqManagementStatus _modelHistoryStatus = BoqManagementStatus.initial;
  BoqManagementStatus _historyByIdStatus = BoqManagementStatus.initial;

  BoqManagementStatus get utilsStatus => _utilsStatus;
  BoqManagementStatus get listStatus => _listStatus;
  BoqManagementStatus get modelHistoryStatus => _modelHistoryStatus;
  BoqManagementStatus get historyByIdStatus => _historyByIdStatus;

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

  // Utils / filter data
  List<BoqCompany> _companies = const [];
  List<String> _statuses = const [];
  List<BoqProject> _filterProjects = const [];
  List<BoqProjectWork> _filterProjectWorks = const [];

  List<BoqCompany> get companies => _companies;
  List<String> get statuses => _statuses;
  List<BoqProject> get filterProjects => _filterProjects;
  List<BoqProjectWork> get filterProjectWorks => _filterProjectWorks;

  // Filter selections
  String? _selectedCompanyId;
  String? _selectedProjectCode;
  String? _selectedProjectWorkId;
  String? _selectedStatus;

  String? get selectedCompanyId => _selectedCompanyId;
  String? get selectedProjectCode => _selectedProjectCode;
  String? get selectedProjectWorkId => _selectedProjectWorkId;
  String? get selectedStatus => _selectedStatus;

  BoqCompany? get selectedCompany {
    final id = _selectedCompanyId;
    if (id == null) return null;
    try {
      return _companies.firstWhere((c) => c.id == id);
    } catch (_) {
      return null;
    }
  }

  BoqProject? get selectedProject {
    final code = _selectedProjectCode;
    if (code == null) return null;
    try {
      return _filterProjects.firstWhere((p) => p.projectCode == code);
    } catch (_) {
      return null;
    }
  }

  BoqProjectWork? get selectedProjectWork {
    final id = _selectedProjectWorkId;
    if (id == null) return null;
    try {
      return _filterProjectWorks.firstWhere((w) => w.projectWorkId == id);
    } catch (_) {
      return null;
    }
  }

  // List data
  List<BoqHeaderListItem> _items = const [];
  List<BoqHeaderListItem>? _localSearchResults;
  bool _isApiSearch = false;
  String? _currentSearchQuery;

  List<BoqHeaderListItem> get items => _localSearchResults ?? _items;
  String? get currentSearchQuery => _currentSearchQuery;

  // History
  AuditHistoryResponse? _modelHistory;
  AuditHistoryByIdResponse<BoqHeaderHistoryByIdData>? _historyById;
  String? _lastHistoryByIdId;

  AuditHistoryResponse? get modelHistory => _modelHistory;
  AuditHistoryByIdResponse<BoqHeaderHistoryByIdData>? get historyById => _historyById;

  // ─── Permissions ───────────────────────────────────────────────────────────

  Future<void> checkActionPermissions({required BuildContext context, bool forceRefresh = false}) async {
    final permissionProvider = context.read<PermissionsProvider>();

    final results = await permissionProvider.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(PermissionFeature.boqManagement, PermissionAction.view),
        PermissionCheckRequest(PermissionFeature.boqManagement, PermissionAction.create),
        PermissionCheckRequest(PermissionFeature.boqManagement, PermissionAction.update),
        PermissionCheckRequest(PermissionFeature.boqManagement, PermissionAction.delete),
        PermissionCheckRequest(PermissionFeature.boqManagement, PermissionAction.auditView),
        PermissionCheckRequest(PermissionFeature.boqManagement, PermissionAction.auditViewModel),
      ],
      userId: permissionProvider.loadedUserId ?? context.read<AuthProvider>().currentUser!.username,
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

  // ─── Utils ─────────────────────────────────────────────────────────────────

  Future<void> fetchUtils({bool force = false}) async {
    if (!force && (_utilsStatus == BoqManagementStatus.loading || _utilsStatus == BoqManagementStatus.loaded)) {
      return;
    }

    _utilsStatus = BoqManagementStatus.loading;
    _utilsError = null;
    notifyListeners();

    try {
      final utils = await _repository.fetchBoqHeaderUtils();
      _companies = utils.companies;
      _statuses = utils.statuses;
      if (_selectedCompanyId == null && _companies.isNotEmpty) {
        _selectedCompanyId = _companies.first.id;
      }
      _utilsStatus = BoqManagementStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load utils', name: 'BoqManagementProvider.fetchUtils');
      _utilsStatus = BoqManagementStatus.error;
      _utilsError = e.message ?? 'Failed to load companies';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'BoqManagementProvider.fetchUtils.Exception');
      _utilsStatus = BoqManagementStatus.error;
      _utilsError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> fetchUtilsForCompany(String companyId) async {
    try {
      final utils = await _repository.fetchBoqHeaderUtils(companyId: companyId);
      _filterProjects = utils.projects;
      _filterProjectWorks = const [];
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load company filter data', name: 'BoqManagementProvider.fetchUtilsForCompany');
    } catch (e) {
      log(e.toString(), name: 'BoqManagementProvider.fetchUtilsForCompany.Exception');
    }
  }

  Future<void> fetchUtilsForProject(String companyId, String projectCode) async {
    try {
      final utils = await _repository.fetchBoqHeaderUtils(companyId: companyId, projectCode: projectCode);
      _filterProjectWorks = utils.projectWorks;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load project works', name: 'BoqManagementProvider.fetchUtilsForProject');
    } catch (e) {
      log(e.toString(), name: 'BoqManagementProvider.fetchUtilsForProject.Exception');
    }
  }

  // For modal use: fetch projects and project works for a company
  Future<List<BoqProject>> fetchProjectsForCompany(String companyId) async {
    try {
      final utils = await _repository.fetchBoqHeaderUtils(companyId: companyId);
      return utils.projects;
    } catch (_) {
      return const [];
    }
  }

  Future<List<BoqProjectWork>> fetchProjectWorksForProject(String companyId, String projectCode) async {
    try {
      final utils = await _repository.fetchBoqHeaderUtils(companyId: companyId, projectCode: projectCode);
      return utils.projectWorks;
    } catch (_) {
      return const [];
    }
  }

  // ─── Filter selection ──────────────────────────────────────────────────────

  Future<void> selectCompany(String? id) async {
    _selectedCompanyId = id;
    _selectedProjectCode = null;
    _selectedProjectWorkId = null;
    _filterProjects = const [];
    _filterProjectWorks = const [];
    _localSearchResults = null;
    _isApiSearch = false;
    _currentSearchQuery = null;
    notifyListeners();

    if (id == null) {
      _items = const [];
      _listStatus = BoqManagementStatus.empty;
      notifyListeners();
      return;
    }

    await Future.wait([
      fetchUtilsForCompany(id),
      fetchBoqHeaders(),
    ]);
  }

  Future<void> selectProject(String? code) async {
    _selectedProjectCode = code;
    _selectedProjectWorkId = null;
    _filterProjectWorks = const [];
    _localSearchResults = null;
    _isApiSearch = false;
    _currentSearchQuery = null;
    notifyListeners();

    if (code != null && _selectedCompanyId != null) {
      await fetchUtilsForProject(_selectedCompanyId!, code);
    }
    await fetchBoqHeaders();
  }

  Future<void> selectProjectWork(String? id) async {
    _selectedProjectWorkId = id;
    _localSearchResults = null;
    _isApiSearch = false;
    _currentSearchQuery = null;
    notifyListeners();
    await fetchBoqHeaders();
  }

  Future<void> selectStatus(String? status) async {
    _selectedStatus = status;
    _localSearchResults = null;
    _isApiSearch = false;
    _currentSearchQuery = null;
    notifyListeners();
    await fetchBoqHeaders();
  }

  Future<void> resetFilters() async {
    _selectedProjectCode = null;
    _selectedProjectWorkId = null;
    _selectedStatus = null;
    _filterProjectWorks = const [];
    _localSearchResults = null;
    _isApiSearch = false;
    _currentSearchQuery = null;
    await fetchBoqHeaders();
  }

  // ─── Search ────────────────────────────────────────────────────────────────

  Future<void> handleSearch(String query) async {
    if (query.isEmpty) {
      _localSearchResults = null;
      _isApiSearch = false;
      _currentSearchQuery = null;
      notifyListeners();
      await fetchBoqHeaders();
      return;
    }

    final lower = query.toLowerCase();
    final local = _items.where((item) =>
      item.code.toLowerCase().contains(lower) ||
      item.title.toLowerCase().contains(lower) ||
      item.projectName.toLowerCase().contains(lower) ||
      item.projectCode.toLowerCase().contains(lower) ||
      item.projectWorkName.toLowerCase().contains(lower) ||
      item.statusDisplay.toLowerCase().contains(lower),
    ).toList();

    if (local.isNotEmpty) {
      _localSearchResults = local;
      _isApiSearch = false;
      _currentSearchQuery = query;
      notifyListeners();
      return;
    }

    _localSearchResults = null;
    _isApiSearch = true;
    _currentSearchQuery = query;
    notifyListeners();
    await fetchBoqHeaders(searchQuery: query);
  }

  void clearSearch() {
    _localSearchResults = null;
    _isApiSearch = false;
    _currentSearchQuery = null;
    notifyListeners();
    fetchBoqHeaders();
  }

  // ─── BOQ Headers CRUD ──────────────────────────────────────────────────────

  Future<void> fetchBoqHeaders({int? page, String? searchQuery}) async {
    if (_listStatus == BoqManagementStatus.loading) return;

    _listStatus = BoqManagementStatus.loading;
    _listError = null;
    notifyListeners();

    try {
      final response = await _repository.fetchBoqHeaders(
        companyId: _selectedCompanyId ?? '',
        projectCode: _selectedProjectCode,
        projectWorkId: _selectedProjectWorkId,
        status: _selectedStatus,
        search: searchQuery ?? _currentSearchQuery,
        page: page,
      );
      _items = response.results;
      _currentPage = response.currentPage;
      _totalPages = response.totalPages;
      _listStatus = response.results.isEmpty ? BoqManagementStatus.empty : BoqManagementStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load BOQ headers', name: 'BoqManagementProvider.fetchBoqHeaders');
      _listStatus = BoqManagementStatus.error;
      _listError = e.message ?? 'Failed to load BOQ headers';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'BoqManagementProvider.fetchBoqHeaders.Exception');
      _listStatus = BoqManagementStatus.error;
      _listError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> goToFirstPage() async {
    if (_currentPage == 1) return;
    await fetchBoqHeaders(page: 1);
  }

  Future<void> goToPreviousPage() async {
    if (!canGoPrevious) return;
    await fetchBoqHeaders(page: _currentPage! - 1);
  }

  Future<void> goToNextPage() async {
    if (!canGoNext) return;
    await fetchBoqHeaders(page: _currentPage! + 1);
  }

  Future<void> goToLastPage() async {
    if (_currentPage == _totalPages) return;
    await fetchBoqHeaders(page: _totalPages);
  }

  Future<void> jumpToPage(int page) async {
    if (_totalPages == null || page < 1 || page > _totalPages!) return;
    await fetchBoqHeaders(page: page);
  }

  Future<BoqHeaderDetail?> fetchBoqHeaderById(int id) async {
    try {
      return await _repository.fetchBoqHeaderById(id);
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load BOQ header', name: 'BoqManagementProvider.fetchBoqHeaderById');
      CustomToast.showToast(e.message ?? 'Failed to load BOQ header details', type: ToastType.error);
      return null;
    } catch (e) {
      log(e.toString(), name: 'BoqManagementProvider.fetchBoqHeaderById.Exception');
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      return null;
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

  Future<void> createBoqHeader({required Map<String, dynamic> data}) async {
    _listStatus = BoqManagementStatus.loading;
    notifyListeners();

    try {
      await _repository.createBoqHeader(data: data);
      CustomToast.showToast('BOQ header created successfully', type: ToastType.success);
      _listStatus = BoqManagementStatus.loaded;
      await fetchBoqHeaders();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to create BOQ header', name: 'BoqManagementProvider.createBoqHeader');
      CustomToast.showToast(e.message ?? 'Failed to create BOQ header', type: ToastType.error);
      _listStatus = BoqManagementStatus.loaded;
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'BoqManagementProvider.createBoqHeader.Exception');
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      _listStatus = BoqManagementStatus.loaded;
      notifyListeners();
    }
  }

  Future<void> updateBoqHeader({required int id, required Map<String, dynamic> data}) async {
    _listStatus = BoqManagementStatus.loading;
    notifyListeners();

    try {
      await _repository.updateBoqHeader(id: id, data: data);
      CustomToast.showToast('BOQ header updated successfully', type: ToastType.success);
      _listStatus = BoqManagementStatus.loaded;
      await fetchBoqHeaders();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to update BOQ header', name: 'BoqManagementProvider.updateBoqHeader');
      CustomToast.showToast(e.message ?? 'Failed to update BOQ header', type: ToastType.error);
      _listStatus = BoqManagementStatus.loaded;
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'BoqManagementProvider.updateBoqHeader.Exception');
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      _listStatus = BoqManagementStatus.loaded;
      notifyListeners();
    }
  }

  Future<void> deleteBoqHeader(int id) async {
    _listStatus = BoqManagementStatus.loading;
    notifyListeners();

    try {
      final message = await _repository.deleteBoqHeader(id);
      CustomToast.showToast(message ?? 'BOQ header deleted successfully', type: ToastType.success);
      _listStatus = BoqManagementStatus.loaded;
      await fetchBoqHeaders();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to delete BOQ header', name: 'BoqManagementProvider.deleteBoqHeader');
      CustomToast.showToast(e.message ?? 'Failed to delete BOQ header', type: ToastType.error);
      _listStatus = BoqManagementStatus.loaded;
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'BoqManagementProvider.deleteBoqHeader.Exception');
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      _listStatus = BoqManagementStatus.loaded;
      notifyListeners();
    }
  }

  // ─── Model History ─────────────────────────────────────────────────────────

  Future<void> fetchModelHistory({bool force = false}) async {
    if (!force && (_modelHistoryStatus == BoqManagementStatus.loading || _modelHistoryStatus == BoqManagementStatus.loaded)) {
      return;
    }

    _modelHistoryStatus = BoqManagementStatus.loading;
    _modelHistoryError = null;
    notifyListeners();

    try {
      final history = await _repository.fetchBoqHeaderModelHistory();
      _modelHistory = history;
      _modelHistoryStatus = history.history.isNotEmpty ? BoqManagementStatus.loaded : BoqManagementStatus.empty;
      notifyListeners();
    } on ApiException catch (e) {
      _modelHistory = null;
      _modelHistoryStatus = BoqManagementStatus.error;
      _modelHistoryError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (_) {
      _modelHistory = null;
      _modelHistoryStatus = BoqManagementStatus.error;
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

  // ─── History By ID ─────────────────────────────────────────────────────────

  Future<void> fetchHistoryById({required String id, bool force = false}) async {
    if (!force && (_historyByIdStatus == BoqManagementStatus.loading ||
        (_historyByIdStatus == BoqManagementStatus.loaded && _lastHistoryByIdId == id))) {
      return;
    }

    _lastHistoryByIdId = id;
    _historyByIdStatus = BoqManagementStatus.loading;
    _historyByIdError = null;
    notifyListeners();

    try {
      final result = await _repository.fetchBoqHeaderHistoryById(int.parse(id));
      _historyById = result;
      _historyByIdStatus = result.history.isEmpty ? BoqManagementStatus.empty : BoqManagementStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _historyById = null;
      _historyByIdStatus = BoqManagementStatus.error;
      _historyByIdError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (_) {
      _historyById = null;
      _historyByIdStatus = BoqManagementStatus.error;
      _historyByIdError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }
}
