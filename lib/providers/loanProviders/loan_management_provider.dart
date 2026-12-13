import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/loan/loan_management_models.dart';
import '../../models/permission_models.dart';
import '../../models/salaryAdvance/salary_advance_management_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/loanRepositories/loan_management_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/pagination_utils.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import '../permissions_provider.dart';
import '../salaryAdvanceProviders/salary_advance_erp_pickers_mixin.dart';
import '../selection_mode_mixin.dart';
import '../../routes/navigation_restorable.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// State of the Loan Management list: permissions, the company-scoped filters,
/// the paginated list, selection mode for bulk disburse, the create form's
/// option lists, the Loan Overview and the Pay Period Detail panel.
///
/// The structure is the Salary Advance Management provider's (the two screens
/// are twins); what differs is that the loan list filters on a pay period
/// server-side, that there is a loan-type filter and form field, and that
/// anything APPROVED, DISBURSED or ACTIVE can still be paid out.
class LoanManagementProvider extends SafeChangeNotifier
    with SelectionModeMixin<int>, SalaryAdvanceErpPickersMixin
    implements NavigationRestorable {
  final LoanManagementRepository _repository;

  LoanManagementProvider({required LoanManagementRepository repository})
    : _repository = repository;

  @override
  LoanManagementRepository get erpRepository => _repository;

  // ── Permissions ───────────────────────────────────────────────────────────

  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;
  bool _hasDeletePermission = false;
  bool _hasAuditViewPermission = false;
  bool _hasAuditViewModelPermission = false;
  bool _hasDisbursePermission = false;
  // `export` gates "Export Reports", which just opens the Loan Reports feature
  // (which has its own permission and its own check).
  bool _hasExportPermission = false;
  DataUiStatus _actionPermissionStatus = DataUiStatus.initial;

  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;
  bool get hasDeletePermission => _hasDeletePermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;
  bool get hasAuditViewModelPermission => _hasAuditViewModelPermission;
  bool get hasDisbursePermission => _hasDisbursePermission;
  bool get hasExportPermission => _hasExportPermission;
  DataUiStatus get actionPermissionStatus => _actionPermissionStatus;

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _actionPermissionStatus = DataUiStatus.loading;
    notifyListeners();
    final permissionProvider = context.read<PermissionsProvider>();

    final results = await permissionProvider.bulkCheckPermissions(
      requests: [
        for (final action in const [
          PermissionAction.view,
          PermissionAction.create,
          PermissionAction.delete,
          PermissionAction.auditView,
          PermissionAction.auditViewModel,
          PermissionAction.disburse,
          PermissionAction.export,
        ])
          PermissionCheckRequest(PermissionFeature.loanManagement, action),
      ],
      userId:
          permissionProvider.loadedUserId ??
          context.read<AuthProvider>().currentUser!.username,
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
        case PermissionAction.delete:
          _hasDeletePermission = result.allowed;
          break;
        case PermissionAction.auditView:
          _hasAuditViewPermission = result.allowed;
          break;
        case PermissionAction.auditViewModel:
          _hasAuditViewModelPermission = result.allowed;
          break;
        case PermissionAction.disburse:
          _hasDisbursePermission = result.allowed;
          break;
        case PermissionAction.export:
          _hasExportPermission = result.allowed;
          break;
      }
    }
    _actionPermissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  // ── Statuses / errors ─────────────────────────────────────────────────────

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  DataUiStatus _listStatus = DataUiStatus.initial;
  DataUiStatus _historyByIdStatus = DataUiStatus.initial;

  String? _utilsError;
  String? _listError;
  String? _historyByIdError;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get listStatus => _listStatus;
  DataUiStatus get historyByIdStatus => _historyByIdStatus;

  String? get utilsError => _utilsError;
  String? get listError => _listError;
  String? get historyByIdError => _historyByIdError;

  // ── Company (filter) ──────────────────────────────────────────────────────

  List<SalaryAdvanceCompanyModel> _companies = const [];
  int? _selectedCompanyId;

  List<SalaryAdvanceCompanyModel> get filterCompanies => _companies;
  int? get selectedCompanyId => _selectedCompanyId;

  SalaryAdvanceCompanyModel? get selectedCompany {
    final id = _selectedCompanyId;
    if (id == null) return null;
    for (final c in _companies) {
      if (c.id == id) return c;
    }
    return null;
  }

  Map<String, String> _status = const {};
  Map<String, String> get statusMap => _status;
  List<SalaryAdvanceStatusOption> get statusOptions =>
      salaryAdvanceStatusOptionsFromMap(_status);

  // ── Filters: employee / loan type / pay period (company-scoped) ───────────

  final PagedOptionList<SalaryAdvanceEmployeeOptionModel> _filterEmployees =
      PagedOptionList<SalaryAdvanceEmployeeOptionModel>();
  final PagedOptionList<LoanTypeOptionModel> _filterLoanTypes =
      PagedOptionList<LoanTypeOptionModel>();
  final PagedOptionList<SalaryAdvancePayPeriodModel> _filterPayPeriods =
      PagedOptionList<SalaryAdvancePayPeriodModel>();

  String? _selectedEmployeeId;
  int? _selectedLoanTypeId;
  int? _selectedPayPeriodId;
  SalaryAdvancePayPeriodModel? _selectedPayPeriod;
  String? _selectedStatus;
  String? _selectedStartDate;
  String? _selectedEndDate;

  List<SalaryAdvanceEmployeeOptionModel> get filterEmployees =>
      _filterEmployees.items;
  bool get filterEmployeesHasMore => _filterEmployees.hasMore;
  bool get filterEmployeesLoadingMore => _filterEmployees.isLoadingMore;

  List<LoanTypeOptionModel> get filterLoanTypes => _filterLoanTypes.items;

  List<SalaryAdvancePayPeriodModel> get filterPayPeriods =>
      _filterPayPeriods.items;
  bool get filterPayPeriodsHasMore => _filterPayPeriods.hasMore;
  bool get filterPayPeriodsLoadingMore => _filterPayPeriods.isLoadingMore;

  String? get selectedEmployeeId => _selectedEmployeeId;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedEmployeeId != null ? 1 : 0) +
      (_selectedLoanTypeId != null ? 1 : 0) +
      (_selectedPayPeriodId != null ? 1 : 0) +
      (_selectedStatus != null ? 1 : 0) +
      (_selectedStartDate != null ? 1 : 0) +
      (_selectedEndDate != null ? 1 : 0);
  int? get selectedLoanTypeId => _selectedLoanTypeId;
  int? get selectedPayPeriodId => _selectedPayPeriodId;

  /// The picked pay period, kept apart from the (searchable, pageable) option
  /// list so the Pay Period Detail title survives that list changing.
  SalaryAdvancePayPeriodModel? get selectedPayPeriod => _selectedPayPeriod;
  String? get selectedStatus => _selectedStatus;
  String? get selectedStartDate => _selectedStartDate;
  String? get selectedEndDate => _selectedEndDate;

  // ── List data ─────────────────────────────────────────────────────────────

  List<LoanListItemModel> _loans = const [];
  List<LoanListItemModel> get loans => _loans;

  String? _searchQuery;
  int? _currentPage;
  int? _totalPages;
  int _pageSize = PaginationUtils.defaultPageSize;
  int? get currentPage => _currentPage;
  int? get totalPages => _totalPages;
  int get pageSize => _pageSize;

  bool get canGoPrevious => _currentPage != null && _currentPage! > 1;
  bool get canGoNext =>
      _currentPage != null &&
      _totalPages != null &&
      _currentPage! < _totalPages!;

  // ── Selection mode (bulk disburse) ────────────────────────────────────────
  //
  // Selection state itself lives in SelectionModeMixin<int>; these are this
  // feature's own "which rows are eligible" + guarded entry points. A loan that
  // is approved, or already part paid out, can be disbursed.

  List<int> get selectableIds => _loans
      .where((l) => l.isDisbursable)
      .map((l) => l.id)
      .toList(growable: false);

  bool isItemSelectable(LoanListItemModel item) => item.isDisbursable;

  /// Long-press entry point. Silently no-ops without `disburse` permission
  /// (long-press has no visible affordance, so there is nothing to explain), but
  /// toasts for a loan that cannot be paid out — the expected, frequent case for
  /// an authorised user pressing the "wrong" row.
  void startSelectionMode(LoanListItemModel item) {
    if (!hasDisbursePermission) return;
    if (!isItemSelectable(item)) {
      _warnNotDisbursable();
      return;
    }
    enterSelectionMode(item.id);
  }

  void toggleItemSelection(LoanListItemModel item) {
    if (!isItemSelectable(item)) {
      _warnNotDisbursable();
      return;
    }
    toggleSelection(item.id);
  }

  void _warnNotDisbursable() => CustomToast.showToast(
    'Only an approved loan with money still to pay out can be disbursed',
    type: ToastType.warning,
  );

  void toggleSelectAll() {
    if (selectedCount >= selectableIds.length) {
      deselectAll();
    } else {
      selectAll(selectableIds);
    }
  }

  List<LoanListItemModel> get selectedItems =>
      _loans.where((l) => selectedIds.contains(l.id)).toList(growable: false);

  /// On success, clears the selection and refetches the list so the newly
  /// DISBURSED rows show their new status.
  Future<bool> disburseSelected(Map<String, dynamic> data) async {
    var success = false;
    try {
      final result = await _repository.disburseBatch(data);
      CustomToast.showToast(
        result.message.isNotEmpty
            ? result.message
            : 'Loans disbursed successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to disburse the selected loans',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    if (success) {
      exitSelectionMode();
      await fetchLoans();
    }
    return success;
  }

  // ── Loan Overview ─────────────────────────────────────────────────────────

  DataUiStatus _overviewStatus = DataUiStatus.initial;
  String? _overviewError;
  SalaryAdvanceOverviewResponse? _overview;

  DataUiStatus get overviewStatus => _overviewStatus;
  String? get overviewError => _overviewError;
  SalaryAdvanceOverviewResponse? get overview => _overview;

  Future<void> fetchOverview({
    required int companyId,
    bool force = false,
  }) async {
    if (!force &&
        (_overviewStatus == DataUiStatus.loading ||
            _overviewStatus == DataUiStatus.loaded)) {
      return;
    }
    _overviewStatus = DataUiStatus.loading;
    _overviewError = null;
    notifyListeners();

    try {
      _overview = await _repository.fetchOverview(companyId: companyId);
      _overviewStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _overviewStatus = DataUiStatus.error;
      _overviewError = e.message ?? 'Failed to load the loan overview';
    } catch (_) {
      _overviewStatus = DataUiStatus.error;
      _overviewError =
          'Network error. Please check your connection and try again.';
    }
    notifyListeners();
  }

  void clearOverview() {
    _overviewStatus = DataUiStatus.initial;
    _overviewError = null;
    _overview = null;
  }

  // ── History ───────────────────────────────────────────────────────────────

  AuditHistoryByIdResponse<SalaryAdvanceHistoryByIdData>? _historyById;
  AuditHistoryByIdResponse<SalaryAdvanceHistoryByIdData>? get historyById =>
      _historyById;

  Future<void> fetchHistoryById({required int id, bool force = false}) async {
    if (!force && _historyByIdStatus == DataUiStatus.loading) return;

    _historyByIdStatus = DataUiStatus.loading;
    _historyByIdError = null;
    notifyListeners();

    try {
      final result = await _repository.fetchHistoryById(id);
      _historyById = result;
      _historyByIdStatus = result.history.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (e) {
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError = e.message ?? 'Failed to load history';
    } catch (_) {
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError =
          'Network error. Please check your connection and try again.';
    }
    notifyListeners();
  }

  void clearHistoryById() {
    _historyById = null;
    _historyByIdStatus = DataUiStatus.initial;
    _historyByIdError = null;
  }

  // ── Utils / company selection ─────────────────────────────────────────────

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
      final staticUtils = await _repository.fetchUtils(static_: true);
      _companies = staticUtils.companies;
      _status = staticUtils.status;

      if (_selectedCompanyId == null && _companies.isNotEmpty) {
        _selectedCompanyId = _companies.first.id;
      }

      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();

      if (_selectedCompanyId != null) await _loadCompanyScopedData();
    } on ApiException catch (e) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load companies';
      notifyListeners();
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> _loadCompanyScopedData() async {
    await _fetchFilterOptions();
    await fetchLoans();
  }

  void _clearScopedFilters() {
    _selectedEmployeeId = null;
    _selectedLoanTypeId = null;
    _selectedPayPeriodId = null;
    _selectedPayPeriod = null;
    _selectedStartDate = null;
    _selectedEndDate = null;
    clearPayPeriodStatistics();
    _filterEmployees.reset();
    _filterLoanTypes.reset();
    _filterPayPeriods.reset();
  }

  Future<void> selectCompany(int? id) async {
    if (id == _selectedCompanyId) return;

    _selectedCompanyId = id;
    _clearScopedFilters();
    clearHistoryById();
    clearOverview();
    // Selection is scoped to the current page/company; switching companies
    // invalidates it.
    resetSelectionMode();
    notifyListeners();

    if (id != null) {
      await _loadCompanyScopedData();
    } else {
      _loans = const [];
      _listStatus = DataUiStatus.initial;
      notifyListeners();
    }
  }

  Future<void> resetFilters() async {
    _clearScopedFilters();
    _selectedStatus = null;
    _searchQuery = null;
    _selectedCompanyId = _companies.firstOrNull?.id;
    notifyListeners();

    if (_selectedCompanyId != null) await _loadCompanyScopedData();
  }

  // ── Filter options (batched, company-scoped) ──────────────────────────────

  /// One utils call for all three lists: they share the company scope.
  Future<void> _fetchFilterOptions() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        employee: true,
        payPeriod: true,
        loanType: true,
      );
      _filterEmployees.setPage(result.employees);
      _filterPayPeriods.setPage(result.payPeriods);
      _filterLoanTypes.setPage(result.loanTypes);
    } catch (_) {
      // Non-fatal: the filter fields just show fewer/no options.
    } finally {
      notifyListeners();
    }
  }

  Future<UtilsPaginatedList<SalaryAdvanceEmployeeOptionModel>?> _employeePage(
    int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        employee: true,
        employeeSearch: search,
        employeePageParams: pageParams,
      );
      return result.employees ?? UtilsPaginatedList.initial();
    } catch (_) {
      return null;
    }
  }

  Future<UtilsPaginatedList<SalaryAdvancePayPeriodModel>?> _payPeriodPage(
    int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        payPeriod: true,
        payPeriodSearch: search,
        payPeriodPageParams: pageParams,
      );
      return result.payPeriods ?? UtilsPaginatedList.initial();
    } catch (_) {
      return null;
    }
  }

  Future<void> searchFilterEmployees(String query) {
    final companyId = _selectedCompanyId;
    if (companyId == null) return Future.value();
    return _filterEmployees.search(
      query,
      (s, p) => _employeePage(companyId, s, p),
      notifyListeners,
    );
  }

  Future<void> loadMoreFilterEmployees() {
    final companyId = _selectedCompanyId;
    if (companyId == null) return Future.value();
    return _filterEmployees.loadMore(
      (s, p) => _employeePage(companyId, s, p),
      notifyListeners,
    );
  }

  Future<void> searchFilterPayPeriods(String query) {
    final companyId = _selectedCompanyId;
    if (companyId == null) return Future.value();
    return _filterPayPeriods.search(
      query,
      (s, p) => _payPeriodPage(companyId, s, p),
      notifyListeners,
    );
  }

  Future<void> loadMoreFilterPayPeriods() {
    final companyId = _selectedCompanyId;
    if (companyId == null) return Future.value();
    return _filterPayPeriods.loadMore(
      (s, p) => _payPeriodPage(companyId, s, p),
      notifyListeners,
    );
  }

  // ── Filter selections ─────────────────────────────────────────────────────

  Future<void> selectEmployee(String? id) async {
    if (id == _selectedEmployeeId) return;
    _selectedEmployeeId = id;
    notifyListeners();
    await fetchLoans(page: 1);
  }

  Future<void> selectLoanType(int? id) async {
    if (id == _selectedLoanTypeId) return;
    _selectedLoanTypeId = id;
    notifyListeners();
    await fetchLoans(page: 1);
  }

  Future<void> selectStatus(String? status) async {
    if (status == _selectedStatus) return;
    _selectedStatus = status;
    notifyListeners();
    await fetchLoans(page: 1);
  }

  /// The backend lists a pay period's loans by that period's own dates and
  /// ignores `start_date` / `end_date` when one is sent, so a pick clears the
  /// date range rather than leave dates on screen that do nothing.
  Future<void> selectPayPeriod(int? id) async {
    if (id == _selectedPayPeriodId) return;
    _selectedPayPeriodId = id;
    _selectedPayPeriod = id == null
        ? null
        : _filterPayPeriods.items.where((p) => p.id == id).firstOrNull;
    if (id != null) {
      _selectedStartDate = null;
      _selectedEndDate = null;
    }
    clearPayPeriodStatistics();
    notifyListeners();
    await fetchLoans(page: 1);
  }

  /// A date range and a pay period are alternatives — see [selectPayPeriod].
  Future<void> selectStartDate(String? date) async {
    if (date == _selectedStartDate) return;
    _selectedStartDate = date;
    if (date != null) _dropPayPeriodForDates();
    notifyListeners();
    await fetchLoans(page: 1);
  }

  Future<void> selectEndDate(String? date) async {
    if (date == _selectedEndDate) return;
    _selectedEndDate = date;
    if (date != null) _dropPayPeriodForDates();
    notifyListeners();
    await fetchLoans(page: 1);
  }

  void _dropPayPeriodForDates() {
    _selectedPayPeriodId = null;
    _selectedPayPeriod = null;
    clearPayPeriodStatistics();
  }

  // ── Form (create): employee / loan type ───────────────────────────────────
  //
  // Independent of the filter drawer's own lists: the form can pick a different
  // company than the one currently filtered. Both are company-scoped, so one
  // utils call loads them together.

  final PagedOptionList<SalaryAdvanceEmployeeOptionModel> _formEmployees =
      PagedOptionList<SalaryAdvanceEmployeeOptionModel>();
  final PagedOptionList<LoanTypeOptionModel> _formLoanTypes =
      PagedOptionList<LoanTypeOptionModel>();
  bool _formLoading = false;

  List<SalaryAdvanceEmployeeOptionModel> get formEmployees =>
      _formEmployees.items;
  bool get formEmployeesHasMore => _formEmployees.hasMore;
  bool get formEmployeesLoadingMore => _formEmployees.isLoadingMore;
  List<LoanTypeOptionModel> get formLoanTypes => _formLoanTypes.items;
  bool get formLoading => _formLoading;

  Future<void> loadFormEntities({required int companyId}) async {
    _formEmployees.reset();
    _formLoanTypes.reset();
    _formLoading = true;
    notifyListeners();

    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        employee: true,
        loanType: true,
      );
      _formEmployees.setPage(result.employees);
      _formLoanTypes.setPage(result.loanTypes);
    } catch (_) {
      // Non-fatal: the dropdowns just show no options.
    } finally {
      _formLoading = false;
      notifyListeners();
    }
  }

  Future<void> searchFormEmployees({
    required int companyId,
    required String query,
  }) => _formEmployees.search(
    query,
    (s, p) => _employeePage(companyId, s, p),
    notifyListeners,
  );

  Future<void> loadMoreFormEmployees({required int companyId}) => _formEmployees
      .loadMore((s, p) => _employeePage(companyId, s, p), notifyListeners);

  /// When repayment of a new loan could start; null if there is no suggestion.
  Future<DateTime?> suggestRepaymentStart({
    required int loanTypeId,
    required String employeeId,
  }) async {
    final suggestion = await _repository.fetchSuggestedStart(
      loanTypeId: loanTypeId,
      employeeId: employeeId,
    );
    return suggestion?.startDate;
  }

  // ── Pay Period Detail (company-statistics) ────────────────────────────────
  //
  // Shown by the "Pay Period Detail" action, which only exists while a pay
  // period filter is set. Fetched when the panel opens, and again after a
  // create or delete while it is open.

  DataUiStatus _payPeriodStatsStatus = DataUiStatus.initial;
  String? _payPeriodStatsError;
  LoanPayPeriodStatistics? _payPeriodStats;

  DataUiStatus get payPeriodStatsStatus => _payPeriodStatsStatus;
  String? get payPeriodStatsError => _payPeriodStatsError;
  LoanPayPeriodStatistics? get payPeriodStats => _payPeriodStats;

  Future<void> fetchPayPeriodStatistics({bool force = false}) async {
    final companyId = _selectedCompanyId;
    final payPeriodId = _selectedPayPeriodId;
    if (companyId == null || payPeriodId == null) return;
    if (!force &&
        (_payPeriodStatsStatus == DataUiStatus.loading ||
            _payPeriodStatsStatus == DataUiStatus.loaded)) {
      return;
    }

    _payPeriodStatsStatus = DataUiStatus.loading;
    _payPeriodStatsError = null;
    notifyListeners();

    try {
      final stats = await _repository.fetchPayPeriodStatistics(
        companyId: companyId,
        payPeriodId: payPeriodId,
      );
      // The pay period changed while this was in flight.
      if (payPeriodId != _selectedPayPeriodId) return;
      _payPeriodStats = stats;
      _payPeriodStatsStatus = stats == null
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (e) {
      _payPeriodStatsStatus = DataUiStatus.error;
      _payPeriodStatsError = e.message ?? 'Failed to load pay period details';
    } catch (_) {
      _payPeriodStatsStatus = DataUiStatus.error;
      _payPeriodStatsError =
          'Network error. Please check your connection and try again.';
    }
    notifyListeners();
  }

  void clearPayPeriodStatistics() {
    _payPeriodStatsStatus = DataUiStatus.initial;
    _payPeriodStatsError = null;
    _payPeriodStats = null;
  }

  Future<void> _refreshOpenPayPeriodStatistics() async {
    if (_payPeriodStatsStatus == DataUiStatus.initial) return;
    await fetchPayPeriodStatistics(force: true);
  }

  // ── Search / pagination ───────────────────────────────────────────────────

  Future<void> handleSearch(String query) async {
    _searchQuery = query.isEmpty ? null : query;
    await fetchLoans(page: 1);
  }

  Future<void> clearSearch() => handleSearch('');

  Future<void> goToFirstPage() async {
    if (_currentPage == 1) return;
    await fetchLoans(page: 1);
  }

  Future<void> goToPreviousPage() async {
    if (!canGoPrevious) return;
    await fetchLoans(page: _currentPage! - 1);
  }

  Future<void> goToNextPage() async {
    if (!canGoNext) return;
    await fetchLoans(page: _currentPage! + 1);
  }

  Future<void> goToLastPage() async {
    if (_currentPage == _totalPages) return;
    await fetchLoans(page: _totalPages);
  }

  Future<void> jumpToPage(int page) async {
    if (_totalPages == null || page < 1 || page > (_totalPages ?? 1)) return;
    await fetchLoans(page: page);
  }

  Future<void> changePageSize(int pageSize) async {
    if (_pageSize == pageSize) return;
    _pageSize = pageSize;
    notifyListeners();
    await fetchLoans(page: 1);
  }

  // ── List CRUD ─────────────────────────────────────────────────────────────

  Future<void> fetchLoans({int? page}) async {
    final restoredPage = _takeRestoredPage();
    if (page == null && restoredPage != null && restoredPage != 1) {
      await fetchLoans(page: restoredPage);
      // The data may have shrunk since the page was left.
      if (_listStatus == DataUiStatus.error) await fetchLoans(page: 1);
      return;
    }
    if (_listStatus == DataUiStatus.loading) return;
    _listStatus = DataUiStatus.loading;
    _listError = null;
    notifyListeners();

    try {
      final response = await _repository.fetchLoans(
        companyId: _selectedCompanyId,
        employeeId: _selectedEmployeeId,
        status: _selectedStatus,
        loanTypeId: _selectedLoanTypeId,
        payPeriodId: _selectedPayPeriodId,
        startDate: _selectedStartDate,
        endDate: _selectedEndDate,
        search: _searchQuery,
        page: page,
        pageSize: _pageSize,
      );
      _loans = response.results;
      _currentPage = response.currentPage;
      _totalPages = response.totalPages;
      _listStatus = response.results.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (e) {
      _listStatus = DataUiStatus.error;
      _listError = e.message ?? 'Failed to load loans';
    } catch (_) {
      _listStatus = DataUiStatus.error;
      _listError = 'Network error. Please check your connection and try again.';
    }
    notifyListeners();
  }

  int? _lastCreatedLoanId;

  /// The id of the loan the last successful [createLoan] made, so the screen
  /// can open it. Null until one has been created.
  int? get lastCreatedLoanId => _lastCreatedLoanId;

  Future<bool> createLoan(Map<String, dynamic> data) async {
    var success = false;
    _lastCreatedLoanId = null;
    try {
      final created = await _repository.createLoan(data);
      _lastCreatedLoanId = created.id;
      CustomToast.showToast(
        'Loan request created successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to create the loan request',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    if (success) {
      await fetchLoans();
      await _refreshOpenPayPeriodStatistics();
    }
    return success;
  }

  Future<bool> deleteLoan(int id) async {
    var success = false;
    try {
      await _repository.deleteLoan(id);
      CustomToast.showToast(
        'Loan request deleted successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to delete the loan request',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    if (success) {
      await fetchLoans();
      await _refreshOpenPayPeriodStatistics();
    }
    return success;
  }

  // ── Back navigation ───────────────────────────────────────────────────────

  /// The page the list was on, used once by the first list fetch after a
  /// restore (a page that no longer exists falls back to the first).
  int? _restoredPage;

  int? _takeRestoredPage() {
    final page = _restoredPage;
    _restoredPage = null;
    return page;
  }

  @override
  Map<String, Object?>? captureNavigationState() {
    return {
      'page': _currentPage ?? _restoredPage,
      'company': _selectedCompanyId,
      'employee': _selectedEmployeeId,
      'loanType': _selectedLoanTypeId,
      'payPeriod': _selectedPayPeriodId,
      'payPeriodModel': _selectedPayPeriod,
      'status': _selectedStatus,
      'startDate': _selectedStartDate,
      'endDate': _selectedEndDate,
      'search': _searchQuery,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as int?;
    _selectedEmployeeId = state['employee'] as String?;
    _selectedLoanTypeId = state['loanType'] as int?;
    _selectedPayPeriodId = state['payPeriod'] as int?;
    _selectedPayPeriod =
        state['payPeriodModel'] as SalaryAdvancePayPeriodModel?;
    _selectedStatus = state['status'] as String?;
    _selectedStartDate = state['startDate'] as String?;
    _selectedEndDate = state['endDate'] as String?;
    _searchQuery = state['search'] as String?;
    _restoredPage = state['page'] as int?;
    notifyListeners();
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetDataAndState() {
    _restoredPage = null;
    _utilsStatus = DataUiStatus.initial;
    _listStatus = DataUiStatus.initial;
    _historyByIdStatus = DataUiStatus.initial;
    _utilsError = null;
    _listError = null;
    _historyByIdError = null;

    _companies = const [];
    _selectedCompanyId = null;
    _status = const {};

    _clearScopedFilters();
    _selectedStatus = null;

    _formEmployees.reset();
    _formLoanTypes.reset();
    _formLoading = false;
    _lastCreatedLoanId = null;

    _loans = const [];
    _searchQuery = null;
    _currentPage = null;
    _totalPages = null;

    _historyById = null;

    _hasViewPermission = false;
    _hasCreatePermission = false;
    _hasDeletePermission = false;
    _hasAuditViewPermission = false;
    _hasAuditViewModelPermission = false;
    _hasDisbursePermission = false;
    _hasExportPermission = false;
    _actionPermissionStatus = DataUiStatus.initial;

    resetSelectionMode();
    resetErpPickers();
    clearOverview();

    notifyListeners();
  }
}
