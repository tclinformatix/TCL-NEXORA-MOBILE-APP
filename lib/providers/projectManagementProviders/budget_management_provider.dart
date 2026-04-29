import 'dart:developer';

import 'package:flutter/cupertino.dart';
import 'package:nexora/repositories/projectManagementRepositories/boq_management_and_items_repository.dart';
import 'package:nexora/repositories/projectManagementRepositories/budget_repository.dart';
import 'package:nexora/repositories/projectManagementRepositories/project_types_and_works_repository.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../utils/api_exception.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';

enum BudgetManagementStatus { initial, loading, loaded, empty, error }

class BudgetManagementProvider extends ChangeNotifier {
  final BudgetRepository _repository;

  BudgetManagementProvider({required BudgetRepository repository})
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

  // Filters
  List<BudgetCompany> _filterCompanies = const [];
  List<ProjectListItem>? _filterProjects = const [];
  List<BoqHeaderListItem>? _filterBoqHeaders = const [];

  List<ProjectListItem>? _filterProjectsForModal = const [];
  List<BoqHeaderListItem>? _filterBoqHeadersForModal = const [];
  List<BoqLineItemListItem>? _filterBoqItemsForModal = const [];
  final List<String> _filterStatuses = const ['Draft', 'Submitted', 'Approved', 'Rejected', 'Deleted'];

  List<BudgetCompany> get filterCompanies => _filterCompanies;
  List<ProjectListItem>? get filterProjects => _filterProjects;
  List<BoqHeaderListItem>? get filterBoqHeaders => _filterBoqHeaders;

  List<String>? get filterStatuses => _filterStatuses;

  List<ProjectListItem>? get filterProjectsForModal => _filterProjectsForModal;
  List<BoqHeaderListItem>? get filterBoqHeadersForModal => _filterBoqHeadersForModal;
  List<BoqLineItemListItem>? get filterBoqItemsForModal => _filterBoqItemsForModal;

  String? _selectedCompanyId;
  String? get selectedCompanyId => _selectedCompanyId;
  BudgetCompany? get selectedCompany {
    final id = _selectedCompanyId;
    if (id == null) return null;
    try {
      return _filterCompanies.firstWhere((c) => c.id == id);
    } catch (_) {
      return null;
    }
  }
  selectCompany(String? id) async {
    if (id != _selectedCompanyId) {
      _selectedCompanyId = id;
      _selectedProjectId = null;
      _selectedBoqHeaderCode = null;
      _selectedStatus = null;
      _filterProjects = null;
      _filterBoqHeaders = null;

      notifyListeners();

      if (id == null) {
        _items = const [];
        _headerListStatus = BudgetManagementStatus.empty;
        notifyListeners();
        return;
      }

      await Future.wait([
        fetchUtils(),
        fetchBudgetHeaders(),
      ]);
    }
  }

  String? _selectedProjectId;
  String? get selectedProjectId => _selectedProjectId;
  ProjectListItem? get selectedProject {
    final id = _selectedProjectId;
    if (id == null) return null;
    try {
      return _filterProjects?.where((p) => p.projectCode == id).firstOrNull;
    }
    catch (_) {
      return null;
    }
  }
  selectProject(String? id) async {
    if (id != _selectedProjectId) {
      _selectedProjectId = id;
      _selectedBoqHeaderCode = null;
      _filterBoqHeaders = null;

      notifyListeners();

      await Future.wait([
        fetchUtils(),
        fetchBudgetHeaders(),
      ]);
    }
  }

  String? _selectedBoqHeaderCode;
  String? get selectedBoqHeaderCode => _selectedBoqHeaderCode;
  BoqHeaderListItem? get selectedBoqHeader {
    final code = _selectedBoqHeaderCode;
    if (code == null) return null;
    try {
      return _filterBoqHeaders?.where((h) => h.code == code).firstOrNull;
    }
    catch (_) {
      return null;
    }
  }
  selectBoqHeader(String? code) async {
    if (code != _selectedBoqHeaderCode) {
      _selectedBoqHeaderCode = code;

      notifyListeners();

      await fetchBudgetHeaders();
    }
  }

  _clearFilters() {
    _selectedProjectId = null;
    _selectedBoqHeaderCode = null;
    _selectedStatus = null;
    _filterProjects = null;
    _filterBoqHeaders = null;

    notifyListeners();
  }
  clearFilters() {
    _clearFilters();
    fetchBudgetHeaders();
  }

  String? _selectedProjectIdForModal;
  String? get selectedProjectIdForModal => _selectedProjectIdForModal;
  ProjectListItem? get selectedProjectForModal {
    final id = _selectedProjectIdForModal;
    if (id == null) return null;
    try {
      return _filterProjectsForModal?.where((p) => p.projectCode == id).firstOrNull;
    }
    catch (_) {
      return null;
    }
  }
  selectProjectForModal(String? id) async {
    if (id != _selectedProjectIdForModal) {
      _selectedProjectIdForModal = id;
      _filterBoqHeadersForModal = null;
      _filterBoqItemsForModal = null;
      _selectedBoqHeaderIdForModal = null;
      _selectedBoqItemForModalId = null;

      notifyListeners();

      await fetchUtilsForModal();
    }
  }

  int? _selectedBoqHeaderIdForModal;
  int? get selectedBoqHeaderIdForModal => _selectedBoqHeaderIdForModal;
  BoqHeaderListItem? get selectedBoqHeaderForModal {
    final id = _selectedBoqHeaderIdForModal;
    if (id == null) return null;
    try {
      return _filterBoqHeadersForModal?.where((h) => h.id == id).firstOrNull;
    }
    catch (_) {
      return null;
    }
  }
  selectBoqHeaderForModal(int? id) async {
    if (id != _selectedBoqHeaderIdForModal) {
      _selectedBoqHeaderIdForModal = id;
      _selectedBoqItemForModalId = null;
      _filterBoqItemsForModal = null;

      notifyListeners();

      await fetchUtilsForModal();
    }
  }

  int? _selectedBoqItemForModalId;
  int? get selectedBoqItemIdForModal => _selectedBoqItemForModalId;
  BoqLineItemListItem? get selectedBoqItemForModal {
    final id = _selectedBoqItemForModalId;
    if (id == null) return null;
    try {
      return _filterBoqItemsForModal?.where((i) => i.id == id).firstOrNull;
    }
    catch (e) {
      log(e.toString());
      return null;
    }
  }
  selectBoqItemForModal(int? id) async {
    if (id != _selectedBoqItemForModalId) {
      _selectedBoqItemForModalId = id;

      notifyListeners();
    }
  }

  setModalValues(String? projectId, int? boqHeaderId) {
    _selectedProjectIdForModal = projectId;
    _selectedBoqHeaderIdForModal = boqHeaderId;

    notifyListeners();
    fetchUtilsForModal();
  }

  clearFiltersForModal() {
    _selectedProjectIdForModal = null;
    _selectedBoqHeaderIdForModal = null;
    _selectedBoqItemForModalId = null;

    notifyListeners();
    fetchUtilsForModal();
  }

  String? _selectedStatus;
  String? get selectedStatus => _selectedStatus;
  selectStatus(String? status) async {
    if (status != _selectedStatus) {
      _selectedStatus = status?.toLowerCase();

      notifyListeners();

      await fetchBudgetHeaders();
    }
  }

  String? _currentSearchQuery;
  String? get currentSearchQuery => _currentSearchQuery;

  List<BudgetHeaderListItem>? _localSearchResults;

  // Data
  List<BudgetHeaderListItem> _items = const [];
  List<BudgetHeaderListItem> get items => _localSearchResults ?? _items;

  // Status
  BudgetManagementStatus _utilsStatus = BudgetManagementStatus.initial;
  BudgetManagementStatus _utilsStatusForModal = BudgetManagementStatus.initial;
  BudgetManagementStatus _headerListStatus = BudgetManagementStatus.initial;
  BudgetManagementStatus _modelHistoryStatus = BudgetManagementStatus.initial;
  BudgetManagementStatus _historyByIdStatus = BudgetManagementStatus.initial;

  BudgetManagementStatus get utilsStatus => _utilsStatus;
  BudgetManagementStatus get utilsStatusForModal => _utilsStatusForModal;
  BudgetManagementStatus get headerListStatus => _headerListStatus;
  BudgetManagementStatus get modelHistoryStatus => _modelHistoryStatus;
  BudgetManagementStatus get historyByIdStatus => _historyByIdStatus;

  // Errors
  String? _utilsError;
  String? _utilsErrorForModal;
  String? _headerListError;
  String? _modelHistoryError;
  String? _historyByIdError;

  String? get utilsError => _utilsError;
  String? get utilsErrorForModal => _utilsErrorForModal;
  String? get headerListError => _headerListError;
  String? get modelHistoryError => _modelHistoryError;
  String? get historyByIdError => _historyByIdError;


  // Pagination
  int? _currentPage;
  int? _totalPages;

  int? get currentPage => _currentPage;
  int? get totalPages => _totalPages;

  bool get canGoPrevious => _currentPage != null && _currentPage! > 1;
  bool get canGoNext =>
      _currentPage != null && _totalPages != null && _currentPage! < _totalPages!;

  // History
  AuditHistoryResponse? _modelHistory;
  AuditHistoryByIdResponse<BudgetHeaderHistoryByIdData>? _historyById;
  String? _lastHistoryByIdId;

  AuditHistoryResponse? get modelHistory => _modelHistory;
  AuditHistoryByIdResponse<BudgetHeaderHistoryByIdData>? get historyById => _historyById;

  Future<void> checkActionPermissions({bool? forceRefresh, required BuildContext context}) async {
    final permissionProvider = context.read<PermissionsProvider>();

    final results = await permissionProvider.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(PermissionFeature.budgetManagement, PermissionAction.view),
        PermissionCheckRequest(PermissionFeature.budgetManagement, PermissionAction.create),
        PermissionCheckRequest(PermissionFeature.budgetManagement, PermissionAction.update),
        PermissionCheckRequest(PermissionFeature.budgetManagement, PermissionAction.delete),
        PermissionCheckRequest(PermissionFeature.budgetManagement, PermissionAction.auditView),
        PermissionCheckRequest(PermissionFeature.budgetManagement, PermissionAction.auditViewModel),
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

  void _clearSearch() {
    _localSearchResults = null;
    _currentSearchQuery = null;
  }

  Future<void> handleSearch(String query) async {
    if (_selectedCompanyId == null) return;

    if (query.isEmpty) {
      _clearSearch();
      notifyListeners();
      await fetchBudgetHeaders();
      return;
    }

    final lower = query.toLowerCase();
    final local = _items.where((p) {
      return p.title.toLowerCase().contains(lower) ||
        p.boqHeaderCode.toLowerCase().contains(lower) ||
        p.boqHeaderProjectCode.toLowerCase().contains(lower) ||
        p.statusDisplay.toLowerCase().contains(lower);
    }).toList();

    if (local.isNotEmpty) {
      _localSearchResults = local;
      _currentSearchQuery = query;
      notifyListeners();
      return;
    }

    // No local match — fetch from API with search param
    _localSearchResults = null;
    _currentSearchQuery = query;
    notifyListeners();
    await fetchBudgetHeaders(searchQuery: query);
  }

  void clearSearch() {
    _clearSearch();
    notifyListeners();

    if (_selectedCompanyId == null) return;
    fetchBudgetHeaders();
  }

  Future<void> fetchBudgetHeaders({String? searchQuery, int? page}) async {
    if (_headerListStatus == BudgetManagementStatus.loading) return;

    _headerListStatus = BudgetManagementStatus.loading;
    _headerListError = null;
    notifyListeners();

    try {
      final response = await _repository.fetchBudgetHeaders(
        companyId: _selectedCompanyId ?? '',
        projectCode: _selectedProjectId,
        boqHeaderCode: _selectedBoqHeaderCode?.toString(),
        status: _selectedStatus,
        searchText: searchQuery,
        page: page,
      );

      _items = response.results;
      _currentPage = response.currentPage;
      _totalPages = response.totalPages;
      _headerListStatus = response.results.isEmpty ? BudgetManagementStatus.empty : BudgetManagementStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load headers', name: 'BudgetManagementProvider.fetchBudgetHeaders.ApiException');
      _headerListStatus = BudgetManagementStatus.error;
      _headerListError = e.message ?? 'Failed to load headers';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'BudgetManagementProvider.fetchBudgetHeaders.Exception');
      _headerListStatus = BudgetManagementStatus.error;
      _headerListError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> goToFirstPage() async {
    if (_currentPage == 1) return;
    await fetchBudgetHeaders(page: 1);
  }

  Future<void> goToPreviousPage() async {
    if (!canGoPrevious) return;
    await fetchBudgetHeaders(page: _currentPage! - 1);
  }

  Future<void> goToNextPage() async {
    if (!canGoNext) return;
    await fetchBudgetHeaders(page: _currentPage! + 1);
  }

  Future<void> goToLastPage() async {
    if (_currentPage == _totalPages) return;
    await fetchBudgetHeaders(page: _totalPages);
  }

  Future<void> jumpToPage(int page) async {
    if (_totalPages == null || page < 1 || page > _totalPages!) return;
    await fetchBudgetHeaders(page: page);
  }

  Future<void> createBudgetHeader({required String boqItemId, required String title}) async {
    _headerListStatus = BudgetManagementStatus.loading;
    notifyListeners();

    try {
      await _repository.createBudgetHeader(data: {
        'boq_header_line': boqItemId,
        'title': title,
      });
      CustomToast.showToast('Budget header created successfully', type: ToastType.success);
      _headerListStatus = BudgetManagementStatus.loaded;
      await fetchBudgetHeaders();
    } on ApiException catch (e) {
      _headerListStatus = BudgetManagementStatus.loaded;
      CustomToast.showToast(e.message ?? 'Failed to create budget header', type: ToastType.error);
      notifyListeners();
    } catch (e) {
      _headerListStatus = BudgetManagementStatus.loaded;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      notifyListeners();
    }
  }

  Future<void> updateBudgetHeader({required String id, required String title}) async {
    _headerListStatus = BudgetManagementStatus.loading;
    notifyListeners();

    try {
      await _repository.updateBudgetHeader(
        id: id,
        data: {'title': title,}
      );

      CustomToast.showToast('Budget header updated successfully', type: ToastType.success);
      _headerListStatus = BudgetManagementStatus.loaded;
      await fetchBudgetHeaders();
    } on ApiException catch (e) {
      _headerListStatus = BudgetManagementStatus.loaded;
      CustomToast.showToast(e.message ?? 'Failed to update budget header', type: ToastType.error);
      notifyListeners();
    } catch (e) {
      _headerListStatus = BudgetManagementStatus.loaded;
      CustomToast.showToast(
          'Network error. Please check your connection and try again.',
          type: ToastType.error);
      notifyListeners();
    }
  }

  Future<void> deleteBudgetHeader({required String id}) async {
    _headerListStatus = BudgetManagementStatus.loading;
    notifyListeners();

    try {
      final message = await _repository.deleteBudgetHeader(id: id);
      CustomToast.showToast(message.isNotEmpty ? message : 'Budget header deleted successfully', type: ToastType.success);
      _headerListStatus = BudgetManagementStatus.loaded;
      await fetchBudgetHeaders();
    } on ApiException catch (e) {
      _headerListStatus = BudgetManagementStatus.loaded;
      CustomToast.showToast(
          e.message ?? 'Failed to delete budget header', type: ToastType.error);
      notifyListeners();
    } catch (e) {
      _headerListStatus = BudgetManagementStatus.loaded;
      CustomToast.showToast(
          'Network error. Please check your connection and try again.',
          type: ToastType.error);
      notifyListeners();
    }
  }

  Future<void> fetchUtils() async {
    if (_utilsStatus == BudgetManagementStatus.loading) {
      return;
    }

    _utilsStatus = BudgetManagementStatus.loading;
    _utilsError = null;
    notifyListeners();

    try {
      final utils = await _repository.fetchBudgetHeaderUtils(_selectedCompanyId, _selectedProjectId, selectedBoqHeader?.id);
      _filterCompanies = utils.companies;
      _filterProjects = utils.projects;
      _filterBoqHeaders = utils.boqHeaders;

      if (_selectedCompanyId == null && _filterCompanies.isNotEmpty) {
        _selectedCompanyId = _filterCompanies.first.id;

      }
      _utilsStatus = BudgetManagementStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load utils', name: 'BudgetManagementProvider.fetchUtils');
      _utilsStatus = BudgetManagementStatus.error;
      _utilsError = e.message ?? 'Failed to load utils';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'BudgetManagementProvider.fetchUtils');
      _utilsStatus = BudgetManagementStatus.error;
      _utilsError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> fetchUtilsForModal() async {
    if (_utilsStatusForModal == BudgetManagementStatus.loading || _selectedCompanyId == null || filterCompanies.isEmpty) {
      return;
    }

    _utilsStatusForModal = BudgetManagementStatus.loading;
    _utilsErrorForModal = null;
    notifyListeners();

    try {
      final utils = await _repository.fetchBudgetHeaderUtils(_selectedCompanyId, _selectedProjectIdForModal, _selectedBoqHeaderIdForModal);
      _filterProjectsForModal = utils.projects;
      _filterBoqHeadersForModal = utils.boqHeaders;
      _filterBoqItemsForModal = utils.boqItems;
      _utilsStatusForModal = BudgetManagementStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load utils', name: 'BudgetManagementProvider.fetchUtilsForModal.ApiException');
      _utilsStatusForModal = BudgetManagementStatus.error;
      _utilsErrorForModal = e.message ?? 'Failed to load utils';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'BudgetManagementProvider.fetchUtilsForModal.Exception');
      _utilsStatusForModal = BudgetManagementStatus.error;
      _utilsErrorForModal = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  // Model history
  Future<void> fetchModelHistory({bool force = false}) async {
    if (!force && (_modelHistoryStatus == BudgetManagementStatus.loading)) {
      return;
    }

    _modelHistoryStatus = BudgetManagementStatus.loading;
    _modelHistoryError = null;
    notifyListeners();

    try {
      final history = await _repository.fetchBudgetHeaderModelHistory();
      _modelHistory = history;
      _modelHistoryStatus = history.history.isNotEmpty ? BudgetManagementStatus.loaded : BudgetManagementStatus.empty;
      notifyListeners();
    } on ApiException catch (e) {
      _modelHistory = null;
      _modelHistoryStatus = BudgetManagementStatus.error;
      _modelHistoryError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (_) {
      _modelHistory = null;
      _modelHistoryStatus = BudgetManagementStatus.error;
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

  Future<void> fetchHistoryById({required String id, bool force = false}) async {
    if (!force && (_historyByIdStatus == BudgetManagementStatus.loading ||
        (_historyByIdStatus == BudgetManagementStatus.loaded && _lastHistoryByIdId == id))) {
      return;
    }

    _lastHistoryByIdId = id;
    _historyByIdStatus = BudgetManagementStatus.loading;
    _historyByIdError = null;
    notifyListeners();

    try {
      final result = await _repository.fetchBudgetHeaderHistoryById(id);
      _historyById = result;
      _historyByIdStatus = result.history.isEmpty ? BudgetManagementStatus.empty : BudgetManagementStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _historyById = null;
      _historyByIdStatus = BudgetManagementStatus.error;
      _historyByIdError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (_) {
      _historyById = null;
      _historyByIdStatus = BudgetManagementStatus.error;
      _historyByIdError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }
}