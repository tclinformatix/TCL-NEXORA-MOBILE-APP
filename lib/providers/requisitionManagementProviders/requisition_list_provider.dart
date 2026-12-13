import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../models/requisitionManagement/requisition_models.dart';
import '../../models/requisitionManagement/requisition_utils_models.dart';
import '../../models/utils_company_model.dart';
import '../../repositories/requisitionManagementRepositories/requisition_repository.dart';
import '../../routes/navigation_restorable.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/pagination_utils.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import '../permissions_provider.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// A paginated requisition list with its filters. The Requisition List page
/// uses it as is; [ApprovedRequisitionListProvider] narrows it to approved
/// requisitions.
class RequisitionListProvider extends SafeChangeNotifier
    implements NavigationRestorable {
  final RequisitionRepository repository;

  RequisitionListProvider({required this.repository});

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  /// The permission feature whose `view` opens this list.
  String get viewFeature => PermissionFeature.requisitionList;

  /// A status this list is limited to, which the user cannot change.
  String? get fixedStatus => null;

  // ── Permissions ───────────────────────────────────────────────────────────

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;
  bool _hasDeletePermission = false;
  bool _hasAuditViewPermission = false;
  bool _hasAuditViewModelPermission = false;
  bool _hasRaiseForPoPermission = false;

  DataUiStatus get permissionStatus => _permissionStatus;
  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;
  bool get hasDeletePermission => _hasDeletePermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;
  bool get hasAuditViewModelPermission => _hasAuditViewModelPermission;
  bool get hasRaiseForPoPermission => _hasRaiseForPoPermission;

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();

    final permissions = context.read<PermissionsProvider>();
    _ownCompanyReference = context
        .read<AuthProvider>()
        .currentUser
        ?.companyId
        ?.toString();
    const list = PermissionFeature.requisitionList;
    final view = PermissionCheckRequest(viewFeature, PermissionAction.view);
    final create = PermissionCheckRequest(list, PermissionAction.create);
    final delete = PermissionCheckRequest(list, PermissionAction.delete);
    final audit = PermissionCheckRequest(list, PermissionAction.auditView);
    final modelAudit = PermissionCheckRequest(
      list,
      PermissionAction.auditViewModel,
    );
    final raise = PermissionCheckRequest(
      PermissionFeature.raisedRequisitionsForPurchase,
      PermissionAction.create,
    );

    final results = await permissions.bulkCheckPermissions(
      requests: [view, create, delete, audit, modelAudit, raise],
      userId:
          permissions.loadedUserId ??
          context.read<AuthProvider>().currentUser!.username,
      forceRefresh: forceRefresh,
    );

    bool allowed(PermissionCheckRequest request) => results.any(
      (r) =>
          r.feature == request.feature &&
          r.action == request.action &&
          r.allowed,
    );

    _hasViewPermission = allowed(view);
    _hasCreatePermission = allowed(create);
    _hasDeletePermission = allowed(delete);
    _hasAuditViewPermission = allowed(audit);
    _hasAuditViewModelPermission = allowed(modelAudit);
    _hasRaiseForPoPermission = allowed(raise);
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  // ── Utils ─────────────────────────────────────────────────────────────────

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  String? _utilsError;

  DataUiStatus get utilsStatus => _utilsStatus;
  String? get utilsError => _utilsError;

  /// The user's own company. The ERP only ever lists its requisitions, so
  /// there is no company to choose: it scopes the pickers and new records.
  UtilsCompanyModel? _company;
  String? _ownCompanyReference;
  Map<String, String> _statusMap = const {};
  Map<String, String> _priorityMap = const {};

  UtilsCompanyModel? get company => _company;
  Map<String, String> get statusMap => _statusMap;
  Map<String, String> get priorityMap => _priorityMap;

  final projectOptions = PagedOptionList<RequisitionProjectOption>();
  final employeeOptions = PagedOptionList<RequisitionOption>();

  /// Statuses and companies, then the selected company's projects and
  /// employees.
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
      final utils = await repository.fetchStaticUtils();
      final companies = utils.companies;
      _statusMap = utils.statuses;
      _priorityMap = utils.priorities;
      _company =
          companies
              .where((c) => c.referenceId == _ownCompanyReference)
              .firstOrNull ??
          companies.firstOrNull;
      await _loadCompanyOptions();
      _utilsStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load requisition filters';
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = _networkError;
    }
    notifyListeners();
  }

  Future<void> _loadCompanyOptions() async {
    final companyId = _company?.id;
    if (companyId == null) return;
    final blocks = await repository.fetchUtilsBlocks(
      companyId: companyId,
      keys: const ['projects', 'employees'],
    );
    projectOptions.setPage(
      requisitionUtilsPage(blocks['projects'], RequisitionOption.project),
    );
    employeeOptions.setPage(
      requisitionUtilsPage(blocks['employees'], RequisitionOption.employee),
    );
  }

  PagedOptionFetcher<T> _fetcher<T extends RequisitionOption>(
    String key,
    T Function(Map<String, dynamic>) parse,
  ) => (search, pageParams) async {
    final companyId = _company?.id;
    if (companyId == null) return null;
    try {
      return await repository.fetchUtilsPage(
        companyId: companyId,
        key: key,
        parse: parse,
        search: search,
        pageParams: pageParams,
      );
    } catch (_) {
      return null;
    }
  };

  Future<void> searchProjects(String query) => projectOptions.search(
    query,
    _fetcher('projects', RequisitionOption.project),
    notifyListeners,
  );

  Future<void> loadMoreProjects() => projectOptions.loadMore(
    _fetcher('projects', RequisitionOption.project),
    notifyListeners,
  );

  Future<void> searchEmployees(String query) => employeeOptions.search(
    query,
    _fetcher('employees', RequisitionOption.employee),
    notifyListeners,
  );

  Future<void> loadMoreEmployees() => employeeOptions.loadMore(
    _fetcher('employees', RequisitionOption.employee),
    notifyListeners,
  );

  // ── Filters ───────────────────────────────────────────────────────────────

  String? _selectedProjectCode;
  String? _selectedStatus;
  String? _selectedPriority;
  String? _selectedCreatedById;
  String? _dateFrom;
  String? _dateTo;
  bool? _selectedRaisedForPo;
  String? _approvalDateFrom;
  String? _approvalDateTo;
  String? _searchQuery;

  String? get selectedProjectCode => _selectedProjectCode;
  String? get selectedStatus => _selectedStatus;
  String? get selectedPriority => _selectedPriority;
  String? get selectedCreatedById => _selectedCreatedById;
  String? get dateFrom => _dateFrom;
  String? get dateTo => _dateTo;
  bool? get selectedRaisedForPo => _selectedRaisedForPo;
  String? get approvalDateFrom => _approvalDateFrom;
  String? get approvalDateTo => _approvalDateTo;

  /// How many filters the drawer has set (search excluded).
  int get activeFilterCount => [
    _selectedProjectCode,
    _selectedStatus,
    _selectedPriority,
    _selectedCreatedById,
    _dateFrom,
    _dateTo,
    _selectedRaisedForPo,
    _approvalDateFrom,
    _approvalDateTo,
  ].nonNulls.length;

  bool get hasActiveFilters => activeFilterCount > 0 || _searchQuery != null;

  Future<void> _applyFilter() async {
    notifyListeners();
    await fetchRequisitions(page: 1);
  }

  Future<void> selectProject(String? code) {
    _selectedProjectCode = code;
    return _applyFilter();
  }

  Future<void> selectStatus(String? status) {
    _selectedStatus = status;
    return _applyFilter();
  }

  Future<void> selectPriority(String? priority) {
    _selectedPriority = priority;
    return _applyFilter();
  }

  Future<void> selectCreatedBy(String? employeeId) {
    _selectedCreatedById = employeeId;
    return _applyFilter();
  }

  Future<void> selectRaisedForPo(bool? raised) {
    _selectedRaisedForPo = raised;
    return _applyFilter();
  }

  Future<void> selectDateFrom(String? date) {
    _dateFrom = date;
    return _applyFilter();
  }

  Future<void> selectDateTo(String? date) {
    _dateTo = date;
    return _applyFilter();
  }

  Future<void> selectApprovalDateFrom(String? date) {
    _approvalDateFrom = date;
    return _applyFilter();
  }

  Future<void> selectApprovalDateTo(String? date) {
    _approvalDateTo = date;
    return _applyFilter();
  }

  void _clearFilters() {
    _selectedProjectCode = null;
    _selectedStatus = null;
    _selectedPriority = null;
    _selectedCreatedById = null;
    _dateFrom = null;
    _dateTo = null;
    _selectedRaisedForPo = null;
    _approvalDateFrom = null;
    _approvalDateTo = null;
    _searchQuery = null;
  }

  /// Clears every filter and the search.
  Future<void> resetFilters() {
    _clearFilters();
    return _applyFilter();
  }

  Future<void> handleSearch(String query) async {
    final next = query.trim().isEmpty ? null : query.trim();
    if (next == _searchQuery) return;
    _searchQuery = next;
    await fetchRequisitions(page: 1);
  }

  // ── List ──────────────────────────────────────────────────────────────────

  DataUiStatus _listStatus = DataUiStatus.initial;
  String? _listError;
  List<RequisitionListItem> _requisitions = const [];
  RequisitionStatisticsModel? _statistics;
  int? _currentPage;
  int? _totalPages;
  int _pageSize = PaginationUtils.defaultPageSize;

  /// Only the latest list request may land.
  int _listToken = 0;

  DataUiStatus get listStatus => _listStatus;
  String? get listError => _listError;
  List<RequisitionListItem> get requisitions => _requisitions;
  RequisitionStatisticsModel? get statistics => _statistics;
  int? get currentPage => _currentPage;
  int? get totalPages => _totalPages;
  int get pageSize => _pageSize;
  bool get canGoPrevious => (_currentPage ?? 1) > 1;
  bool get canGoNext => (_currentPage ?? 1) < (_totalPages ?? 1);

  Future<void> goToFirstPage() => fetchRequisitions(page: 1);
  Future<void> goToLastPage() => fetchRequisitions(page: _totalPages);
  Future<void> goToPreviousPage() async {
    if (canGoPrevious) await fetchRequisitions(page: _currentPage! - 1);
  }

  Future<void> goToNextPage() async {
    if (canGoNext) await fetchRequisitions(page: _currentPage! + 1);
  }

  Future<void> jumpToPage(int page) async {
    if (page < 1 || page > (_totalPages ?? 1)) return;
    await fetchRequisitions(page: page);
  }

  Future<void> changePageSize(int size) async {
    if (size == _pageSize) return;
    _pageSize = size;
    notifyListeners();
    await fetchRequisitions(page: 1);
  }

  Future<void> fetchRequisitions({int? page}) async {
    final restoredPage = _takeRestoredPage();
    if (page == null && restoredPage != null && restoredPage != 1) {
      await fetchRequisitions(page: restoredPage);
      // The data may have shrunk since the page was left.
      if (_listStatus == DataUiStatus.error) await fetchRequisitions(page: 1);
      return;
    }

    final token = ++_listToken;
    _listStatus = DataUiStatus.loading;
    _listError = null;
    notifyListeners();

    try {
      final response = await repository.fetchRequisitions(
        project: _selectedProjectCode,
        status: fixedStatus ?? _selectedStatus,
        priority: _selectedPriority,
        createdBy: _selectedCreatedById,
        dateFrom: _dateFrom,
        dateTo: _dateTo,
        raisedForPo: _selectedRaisedForPo,
        approvalDateFrom: _approvalDateFrom,
        approvalDateTo: _approvalDateTo,
        search: _searchQuery,
        page: page,
        pageSize: _pageSize,
      );
      if (token != _listToken) return;
      _requisitions = response.results;
      _statistics = response.statistics;
      _currentPage = response.currentPage;
      _totalPages = response.totalPages;
      _listStatus = response.results.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (token != _listToken) return;
      _listStatus = DataUiStatus.error;
      _listError = e.message ?? 'Failed to load requisitions';
    } catch (_) {
      if (token != _listToken) return;
      _listStatus = DataUiStatus.error;
      _listError = _networkError;
    }
    notifyListeners();
  }

  /// Re-fetches the current page after a change made elsewhere. Does nothing
  /// if the list was never loaded (a details page opened by a link).
  /// [afterDelete] steps back when the deleted row was the page's only one.
  Future<void> refreshList({bool afterDelete = false}) async {
    if (_listStatus == DataUiStatus.initial) return;
    final page = _currentPage ?? 1;
    final emptiesPage = afterDelete && _requisitions.length == 1 && page > 1;
    await fetchRequisitions(page: emptiesPage ? page - 1 : page);
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<bool> _run(
    Future<void> Function() action, {
    required String success,
    required String failure,
  }) async {
    try {
      await action();
      CustomToast.showToast(success, type: ToastType.success);
      return true;
    } on ApiException catch (e) {
      CustomToast.showToast(e.message ?? failure, type: ToastType.error);
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    return false;
  }

  /// Creates a draft and returns its id, or null if it was refused.
  Future<String?> createRequisition(Map<String, dynamic> data) async {
    String? id;
    final created = await _run(
      () async => id = await repository.createRequisition(data),
      success: 'Requisition created as a draft',
      failure: 'Failed to create requisition',
    );
    if (created) await fetchRequisitions(page: 1);
    return id;
  }

  Future<bool> deleteRequisition(String id) async {
    final deleted = await _run(
      () => repository.deleteRequisition(id),
      success: 'Requisition deleted',
      failure: 'Failed to delete requisition',
    );
    if (deleted) await refreshList(afterDelete: true);
    return deleted;
  }

  /// All of the requisition's lines when [lineIds] is null.
  Future<bool> raiseForPo(
    String requisitionId,
    String remarks, {
    List<String>? lineIds,
  }) async {
    final raised = await _run(
      () => repository.raiseForPo(
        requisitionId: requisitionId,
        lineItemIds: lineIds,
        remarks: remarks,
      ),
      success: 'Requisition raised for purchase order',
      failure: 'Failed to raise for purchase order',
    );
    if (raised) await refreshList();
    return raised;
  }

  // ── History ───────────────────────────────────────────────────────────────

  DataUiStatus _historyStatus = DataUiStatus.initial;
  String? _historyError;
  AuditHistoryByIdResponse<RequisitionHistoryByIdData>? _history;

  DataUiStatus get historyStatus => _historyStatus;
  String? get historyError => _historyError;
  AuditHistoryByIdResponse<RequisitionHistoryByIdData>? get history => _history;

  Future<void> fetchHistory(String id) async {
    _history = null;
    _historyStatus = DataUiStatus.loading;
    _historyError = null;
    notifyListeners();
    try {
      _history = await repository.fetchHistoryById(id);
      _historyStatus = _history!.history.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (e) {
      _historyStatus = DataUiStatus.error;
      _historyError = e.message ?? 'Failed to load history';
    } catch (_) {
      _historyStatus = DataUiStatus.error;
      _historyError = _networkError;
    }
    notifyListeners();
  }

  // ── Back navigation ───────────────────────────────────────────────────────

  int? _restoredPage;

  int? _takeRestoredPage() {
    final page = _restoredPage;
    _restoredPage = null;
    return page;
  }

  @override
  Map<String, Object?>? captureNavigationState() => {
    'page': _currentPage ?? _restoredPage,
    'project': _selectedProjectCode,
    'status': _selectedStatus,
    'priority': _selectedPriority,
    'createdBy': _selectedCreatedById,
    'dateFrom': _dateFrom,
    'dateTo': _dateTo,
    'raisedForPo': _selectedRaisedForPo,
    'approvalDateFrom': _approvalDateFrom,
    'approvalDateTo': _approvalDateTo,
    'search': _searchQuery,
  };

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedProjectCode = state['project'] as String?;
    _selectedStatus = state['status'] as String?;
    _selectedPriority = state['priority'] as String?;
    _selectedCreatedById = state['createdBy'] as String?;
    _dateFrom = state['dateFrom'] as String?;
    _dateTo = state['dateTo'] as String?;
    _selectedRaisedForPo = state['raisedForPo'] as bool?;
    _approvalDateFrom = state['approvalDateFrom'] as String?;
    _approvalDateTo = state['approvalDateTo'] as String?;
    _searchQuery = state['search'] as String?;
    _restoredPage = state['page'] as int?;
    notifyListeners();
  }

  void resetDataAndState() {
    _listToken++;
    _restoredPage = null;
    _permissionStatus = DataUiStatus.initial;
    _hasViewPermission = false;
    _hasCreatePermission = false;
    _hasDeletePermission = false;
    _hasAuditViewPermission = false;
    _hasAuditViewModelPermission = false;
    _hasRaiseForPoPermission = false;
    _utilsStatus = DataUiStatus.initial;
    _utilsError = null;
    _company = null;
    _statusMap = const {};
    _priorityMap = const {};
    projectOptions.reset();
    employeeOptions.reset();
    _clearFilters();
    _listStatus = DataUiStatus.initial;
    _listError = null;
    _requisitions = const [];
    _statistics = null;
    _currentPage = null;
    _totalPages = null;
    _history = null;
    _historyStatus = DataUiStatus.initial;
    _historyError = null;
    notifyListeners();
  }
}
