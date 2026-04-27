import 'package:flutter/cupertino.dart';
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
  List<String>? _filterStatuses = const [];

  List<BudgetCompany> get filterCompanies => _filterCompanies;
  List<ProjectListItem>? get filterProjects => _filterProjects;
  List<String>? get filterStatuses => _filterStatuses;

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

  String? _selectedStatus;
  String? get selectedStatus => _selectedStatus;

  String? _currentSearchQuery;
  String? get currentSearchQuery => _currentSearchQuery;

  List<BudgetHeaderListItem>? _localSearchResults = const [];

  // Data
  List<BudgetHeaderListItem> _items = const [];
  List<BudgetHeaderListItem> get items => _localSearchResults ?? _items;

  // Status
  BudgetManagementStatus _utilsStatus = BudgetManagementStatus.initial;
  BudgetManagementStatus _headerListStatus = BudgetManagementStatus.initial;
  BudgetManagementStatus _modelHistoryStatus = BudgetManagementStatus.initial;
  BudgetManagementStatus _historyByIdStatus = BudgetManagementStatus.initial;

  BudgetManagementStatus get utilsStatus => _utilsStatus;
  BudgetManagementStatus get headerListStatus => _headerListStatus;
  BudgetManagementStatus get modelHistoryStatus => _modelHistoryStatus;
  BudgetManagementStatus get historyByIdStatus => _historyByIdStatus;

  // Errors
  String? _utilsError;
  String? _headerListError;
  String? _modelHistoryError;
  String? _historyByIdError;

  String? get utilsError => _utilsError;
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

  void _clearSearch() {
    _localSearchResults = null;
    _currentSearchQuery = null;
  }

  Future<void> handleSearch(String query) async {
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
      _headerListStatus = BudgetManagementStatus.error;
      _headerListError = e.message ?? 'Failed to load headers';
      notifyListeners();
    } catch (e) {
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

  Future<void> fetchUtils() async {
    if (_utilsStatus == BudgetManagementStatus.loading) {
      return;
    }

    _utilsStatus = BudgetManagementStatus.loading;
    _utilsError = null;
    notifyListeners();

    try {
      final utils = await _repository.fetchBudgetHeaderUtils(_selectedCompanyId, _selectedProjectId);
      _filterCompanies = utils.companies;
      _filterProjects = utils.projects;
      _filterStatuses = utils.headerStatuses;

      if (_selectedCompanyId == null && _filterCompanies.isNotEmpty) {
        _selectedCompanyId = _filterCompanies.first.id;
      }
      _utilsStatus = BudgetManagementStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _utilsStatus = BudgetManagementStatus.error;
      _utilsError = e.message ?? 'Failed to load utils';
      notifyListeners();
    } catch (e) {
      _utilsStatus = BudgetManagementStatus.error;
      _utilsError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }


  // Model history
  Future<void> fetchModelHistory({bool force = false}) async {
    if (!force && (_modelHistoryStatus == BudgetManagementStatus.loading || _modelHistoryStatus == BudgetManagementStatus.loaded)) {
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

}