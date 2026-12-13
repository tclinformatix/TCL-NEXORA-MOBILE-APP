import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../models/salaryAdvance/emergency_advance_payout_models.dart';
import '../../models/salaryAdvance/salary_advance_management_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/salaryAdvanceRepositories/salary_advance_management_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/pagination_utils.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../selection_mode_mixin.dart';
import 'salary_advance_erp_pickers_mixin.dart';
import '../../routes/navigation_restorable.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

class SalaryAdvanceManagementProvider extends SafeChangeNotifier
    with SelectionModeMixin<int>, SalaryAdvanceErpPickersMixin
    implements NavigationRestorable {
  final SalaryAdvanceManagementRepository _repository;

  SalaryAdvanceManagementProvider({
    required SalaryAdvanceManagementRepository repository,
  }) : _repository = repository;

  @override
  SalaryAdvanceManagementRepository get erpRepository => _repository;

  // ── Permissions ───────────────────────────────────────────────────────────

  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;
  bool _hasDeletePermission = false;
  bool _hasAuditViewPermission = false;
  bool _hasAuditViewModelPermission = false;
  bool _hasDisbursePermission = false;
  // `export` gates "Export Reports", which just opens the Advance Reports
  // feature (that feature has its own permission and its own check).
  bool _hasExportPermission = false;
  // `salary-structures -> analysis` — a different feature key than every
  // other permission here (`salary-advance-management`), per the Advance
  // Overview endpoint's documented required permission. Safe to fold into
  // the same bulk-check call and switch purely on `result.action` below
  // since `analysis` doesn't collide with any of this feature's own action
  // names.
  bool _hasOverviewPermission = false;
  DataUiStatus _actionPermissionStatus = DataUiStatus.initial;

  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;
  bool get hasDeletePermission => _hasDeletePermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;
  bool get hasAuditViewModelPermission => _hasAuditViewModelPermission;
  bool get hasDisbursePermission => _hasDisbursePermission;
  bool get hasExportPermission => _hasExportPermission;
  bool get hasOverviewPermission => _hasOverviewPermission;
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
        PermissionCheckRequest(
          PermissionFeature.salaryAdvanceManagement,
          PermissionAction.view,
        ),
        PermissionCheckRequest(
          PermissionFeature.salaryAdvanceManagement,
          PermissionAction.create,
        ),
        PermissionCheckRequest(
          PermissionFeature.salaryAdvanceManagement,
          PermissionAction.delete,
        ),
        PermissionCheckRequest(
          PermissionFeature.salaryAdvanceManagement,
          PermissionAction.auditView,
        ),
        PermissionCheckRequest(
          PermissionFeature.salaryAdvanceManagement,
          PermissionAction.auditViewModel,
        ),
        PermissionCheckRequest(
          PermissionFeature.salaryAdvanceManagement,
          PermissionAction.disburse,
        ),
        PermissionCheckRequest(
          PermissionFeature.salaryAdvanceManagement,
          PermissionAction.export,
        ),
        PermissionCheckRequest(
          PermissionFeature.salaryStructures,
          PermissionAction.analysis,
        ),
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
        case PermissionAction.analysis:
          _hasOverviewPermission = result.allowed;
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

  String statusLabel(String key) => _status[key] ?? key;

  // ── Filter: Employee / Pay Period (single-select, paginated, company-scoped) ─

  UtilsPaginatedList<SalaryAdvanceEmployeeOptionModel> _filterEmployeesPage =
      UtilsPaginatedList.initial();
  bool _filterEmployeesLoadingMore = false;
  String _filterEmployeeSearch = '';
  String? _selectedEmployeeId;

  List<SalaryAdvanceEmployeeOptionModel> get filterEmployees =>
      _filterEmployeesPage.results;
  bool get filterEmployeesHasMore => _filterEmployeesPage.hasMore;
  bool get filterEmployeesLoadingMore => _filterEmployeesLoadingMore;
  String? get selectedEmployeeId => _selectedEmployeeId;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedEmployeeId != null ? 1 : 0) +
      (_selectedPayPeriodId != null ? 1 : 0) +
      (_selectedStatus != null ? 1 : 0) +
      (_selectedStartDate != null ? 1 : 0) +
      (_selectedEndDate != null ? 1 : 0);

  UtilsPaginatedList<SalaryAdvancePayPeriodModel> _filterPayPeriodsPage =
      UtilsPaginatedList.initial();
  bool _filterPayPeriodsLoadingMore = false;
  String _filterPayPeriodSearch = '';
  int? _selectedPayPeriodId;
  SalaryAdvancePayPeriodModel? _selectedPayPeriod;

  /// The picked pay period, kept apart from the (searchable, pageable) option
  /// list so the Pay Period Detail title survives that list changing.
  SalaryAdvancePayPeriodModel? get selectedPayPeriod => _selectedPayPeriod;

  List<SalaryAdvancePayPeriodModel> get filterPayPeriods =>
      _filterPayPeriodsPage.results;
  bool get filterPayPeriodsHasMore => _filterPayPeriodsPage.hasMore;
  bool get filterPayPeriodsLoadingMore => _filterPayPeriodsLoadingMore;
  int? get selectedPayPeriodId => _selectedPayPeriodId;

  String? _selectedStatus;
  String? get selectedStatus => _selectedStatus;

  String? _selectedStartDate;
  String? _selectedEndDate;
  String? get selectedStartDate => _selectedStartDate;
  String? get selectedEndDate => _selectedEndDate;

  // ── Form: Employee / Pay Period (independent of each other, both scoped
  // to whichever company the create form has selected) ────────────────────

  UtilsPaginatedList<SalaryAdvanceEmployeeOptionModel> _formEmployeesPage =
      UtilsPaginatedList.initial();
  bool _formEmployeesLoading = false;
  bool _formEmployeesLoadingMore = false;
  String _formEmployeeSearch = '';

  UtilsPaginatedList<SalaryAdvancePayPeriodModel> _formPayPeriodsPage =
      UtilsPaginatedList.initial();
  bool _formPayPeriodsLoading = false;
  bool _formPayPeriodsLoadingMore = false;
  String _formPayPeriodSearch = '';
  // The employee the form's pay periods are currently judged against.
  String? _formPayPeriodsEmployeeId;

  List<SalaryAdvanceEmployeeOptionModel> get formEmployees =>
      _formEmployeesPage.results;
  bool get formEmployeesHasMore => _formEmployeesPage.hasMore;
  bool get formEmployeesLoading => _formEmployeesLoading;
  bool get formEmployeesLoadingMore => _formEmployeesLoadingMore;

  List<SalaryAdvancePayPeriodModel> get formPayPeriods =>
      _formPayPeriodsPage.results;
  bool get formPayPeriodsHasMore => _formPayPeriodsPage.hasMore;
  bool get formPayPeriodsLoading => _formPayPeriodsLoading;
  bool get formPayPeriodsLoadingMore => _formPayPeriodsLoadingMore;

  // ── List data ─────────────────────────────────────────────────────────────

  List<SalaryAdvanceListItemModel> _salaryAdvances = const [];
  List<SalaryAdvanceListItemModel> get salaryAdvances => _salaryAdvances;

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

  // ── Selection mode (bulk disburse) ───────────────────────────────────────
  //
  // Selection state itself lives in SelectionModeMixin<int>; these are just
  // this feature's own "which ids are eligible" + guarded entry points —
  // only rows with something left to pay (APPROVED, or PARTIALLY_DISBURSED
  // with a balance) can be selected for disburse.

  /// The currently-loaded page's selectable (disbursable) ids — what "Select
  /// All" selects and what the checkbox's "all selected" state is measured
  /// against.
  List<int> get selectableIds => _salaryAdvances
      .where((a) => a.isDisbursable)
      .map((a) => a.id)
      .toList(growable: false);

  /// Whether [item] is eligible for bulk disburse — passed to
  /// `SelectableListItem.isSelectable` so its checkbox/gestures disable
  /// themselves for ineligible rows without the card needing to know why.
  bool isItemSelectable(SalaryAdvanceListItemModel item) => item.isDisbursable;

  /// Long-press entry point. Silently no-ops without `disburse` permission
  /// (long-press has no visible affordance, so there's nothing to explain —
  /// same convention as hiding a gated button elsewhere in the app), but
  /// toasts (rather than silently doing nothing) for a non-disbursable row,
  /// since that's the expected, frequent case for an otherwise-authorized
  /// user long-pressing the "wrong" row.
  void startSelectionMode(SalaryAdvanceListItemModel item) {
    if (!hasDisbursePermission) return;
    if (!isItemSelectable(item)) {
      CustomToast.showToast(
        'Only an approved or partially disbursed salary advance can be selected for disbursement',
        type: ToastType.warning,
      );
      return;
    }
    enterSelectionMode(item.id);
  }

  /// Row-tap-while-in-selection-mode entry point.
  void toggleItemSelection(SalaryAdvanceListItemModel item) {
    if (!isItemSelectable(item)) {
      CustomToast.showToast(
        'Only an approved or partially disbursed salary advance can be selected for disbursement',
        type: ToastType.warning,
      );
      return;
    }
    toggleSelection(item.id);
  }

  void toggleSelectAll() {
    if (selectedCount >= selectableIds.length) {
      deselectAll();
    } else {
      selectAll(selectableIds);
    }
  }

  double get selectedTotalAmount {
    final ids = selectedIds;
    double total = 0;
    for (final advance in _salaryAdvances) {
      if (ids.contains(advance.id)) {
        total += double.tryParse(advance.advanceAmount) ?? 0;
      }
    }
    return total;
  }

  List<SalaryAdvanceListItemModel> get selectedItems => _salaryAdvances
      .where((a) => selectedIds.contains(a.id))
      .toList(growable: false);

  // ── Bulk Disburse ──────────────────────────────────────────────────────────
  //
  // The ERP account pickers live in SalaryAdvanceErpPickersMixin (shared with
  // the details screen's single disburse).

  /// On success, clears the selection and exits selection mode (per the
  /// doc's documented list-screen behavior) and refetches the list so the
  /// newly-DISBURSED rows show their new status.
  Future<bool> disburseSelected(Map<String, dynamic> data) async {
    bool success = false;
    try {
      final result = await _repository.disburseBatch(data);
      CustomToast.showToast(
        result.message.isNotEmpty
            ? result.message
            : 'Salary advances disbursed successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to disburse selected salary advances',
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
      await fetchSalaryAdvances();
    }
    return success;
  }

  // ── Advance Overview ─────────────────────────────────────────────────────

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
      _overviewError = e.message ?? 'Failed to load advance overview';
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

  // ── Utils / company selection ────────────────────────────────────────────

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

      if (_selectedCompanyId != null) {
        await _loadCompanyScopedData();
      }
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
    await _fetchFilterOptions(reset: true);
    await fetchSalaryAdvances();
  }

  Future<void> selectCompany(int? id) async {
    if (id == _selectedCompanyId) return;

    _selectedCompanyId = id;
    _selectedEmployeeId = null;
    _selectedPayPeriodId = null;
    _selectedPayPeriod = null;
    // A pay period fills the date range, and it belongs to the old company.
    _selectedStartDate = null;
    _selectedEndDate = null;
    clearPayPeriodStatistics();
    _filterEmployeeSearch = '';
    _filterPayPeriodSearch = '';
    _filterEmployeesPage = UtilsPaginatedList.initial();
    _filterPayPeriodsPage = UtilsPaginatedList.initial();
    clearHistoryById();
    // Selection is scoped to the current page/company; switching companies
    // invalidates it.
    resetSelectionMode();
    notifyListeners();

    if (id != null) {
      await _loadCompanyScopedData();
    } else {
      _salaryAdvances = const [];
      _listStatus = DataUiStatus.initial;
      notifyListeners();
    }
  }

  Future<void> resetFilters() async {
    _selectedEmployeeId = null;
    _selectedPayPeriodId = null;
    _selectedPayPeriod = null;
    clearPayPeriodStatistics();
    _selectedStatus = null;
    _selectedStartDate = null;
    _selectedEndDate = null;
    _filterEmployeeSearch = '';
    _filterPayPeriodSearch = '';
    _filterEmployeesPage = UtilsPaginatedList.initial();
    _filterPayPeriodsPage = UtilsPaginatedList.initial();
    _searchQuery = null;

    final firstCompany = _companies.firstOrNull;
    _selectedCompanyId = firstCompany?.id;
    notifyListeners();

    if (_selectedCompanyId != null) {
      await _loadCompanyScopedData();
    }
  }

  // ── Filter: Employee + Pay Period (batched, company-scoped) ─────────────

  Future<void> _fetchFilterOptions({bool reset = false}) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;

    if (reset) {
      _filterEmployeesPage = UtilsPaginatedList.initial();
      _filterPayPeriodsPage = UtilsPaginatedList.initial();
    }

    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        employee: true,
        employeeSearch: _filterEmployeeSearch.isEmpty
            ? null
            : _filterEmployeeSearch,
        payPeriod: true,
        allPayPeriods: true,
        payPeriodSearch: _filterPayPeriodSearch.isEmpty
            ? null
            : _filterPayPeriodSearch,
      );
      _filterEmployeesPage = result.employees ?? UtilsPaginatedList.initial();
      _filterPayPeriodsPage = result.payPeriods ?? UtilsPaginatedList.initial();
    } catch (_) {
      // Filter option loading failures are non-fatal; the fields just show fewer/no options.
    } finally {
      notifyListeners();
    }
  }

  Future<void> selectEmployee(String? id) async {
    if (id == _selectedEmployeeId) return;
    _selectedEmployeeId = id;
    notifyListeners();
    await fetchSalaryAdvances();
  }

  Future<void> searchFilterEmployees(String query) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    _filterEmployeeSearch = query;
    _filterEmployeesPage = UtilsPaginatedList.initial();
    notifyListeners();

    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        employee: true,
        employeeSearch: query.isEmpty ? null : query,
      );
      _filterEmployeesPage = result.employees ?? UtilsPaginatedList.initial();
    } catch (_) {
    } finally {
      notifyListeners();
    }
  }

  Future<void> loadMoreFilterEmployees() async {
    final companyId = _selectedCompanyId;
    if (companyId == null ||
        _filterEmployeesLoadingMore ||
        !_filterEmployeesPage.hasMore) {
      return;
    }

    _filterEmployeesLoadingMore = true;
    notifyListeners();

    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        employee: true,
        employeeSearch: _filterEmployeeSearch.isEmpty
            ? null
            : _filterEmployeeSearch,
        employeePageParams: _filterEmployeesPage.nextPageQueryParams,
      );
      final page =
          result.employees ??
          UtilsPaginatedList<SalaryAdvanceEmployeeOptionModel>.initial();
      _filterEmployeesPage = _filterEmployeesPage.appendPage(page);
    } catch (_) {
    } finally {
      _filterEmployeesLoadingMore = false;
      notifyListeners();
    }
  }

  /// The list endpoint ignores `pay_period_id` — it only filters on
  /// `start_date`/`end_date` (against the advance date) — so picking a pay
  /// period also fills the date range from that period, exactly as the web
  /// does. The effective filter is therefore "advanced within the period's
  /// dates", not "recovery starts in it".
  Future<void> selectPayPeriod(int? id) async {
    if (id == _selectedPayPeriodId) return;
    final period = id == null
        ? null
        : _filterPayPeriodsPage.results.where((p) => p.id == id).firstOrNull;
    _selectedPayPeriodId = id;
    _selectedPayPeriod = period;
    _selectedStartDate = period?.startDate == null
        ? null
        : _dateParam(period!.startDate!);
    _selectedEndDate = period?.endDate == null
        ? null
        : _dateParam(period!.endDate!);
    clearPayPeriodStatistics();
    notifyListeners();
    await fetchSalaryAdvances();
  }

  static String _dateParam(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  Future<void> searchFilterPayPeriods(String query) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    _filterPayPeriodSearch = query;
    _filterPayPeriodsPage = UtilsPaginatedList.initial();
    notifyListeners();

    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        payPeriod: true,
        allPayPeriods: true,
        payPeriodSearch: query.isEmpty ? null : query,
      );
      _filterPayPeriodsPage = result.payPeriods ?? UtilsPaginatedList.initial();
    } catch (_) {
    } finally {
      notifyListeners();
    }
  }

  Future<void> loadMoreFilterPayPeriods() async {
    final companyId = _selectedCompanyId;
    if (companyId == null ||
        _filterPayPeriodsLoadingMore ||
        !_filterPayPeriodsPage.hasMore) {
      return;
    }

    _filterPayPeriodsLoadingMore = true;
    notifyListeners();

    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        payPeriod: true,
        allPayPeriods: true,
        payPeriodSearch: _filterPayPeriodSearch.isEmpty
            ? null
            : _filterPayPeriodSearch,
        payPeriodPageParams: _filterPayPeriodsPage.nextPageQueryParams,
      );
      final page =
          result.payPeriods ??
          UtilsPaginatedList<SalaryAdvancePayPeriodModel>.initial();
      _filterPayPeriodsPage = _filterPayPeriodsPage.appendPage(page);
    } catch (_) {
    } finally {
      _filterPayPeriodsLoadingMore = false;
      notifyListeners();
    }
  }

  Future<void> selectStatus(String? status) async {
    if (status == _selectedStatus) return;
    _selectedStatus = status;
    notifyListeners();
    await fetchSalaryAdvances();
  }

  Future<void> selectStartDate(String? date) async {
    if (date == _selectedStartDate) return;
    _selectedStartDate = date;
    notifyListeners();
    await fetchSalaryAdvances();
  }

  Future<void> selectEndDate(String? date) async {
    if (date == _selectedEndDate) return;
    _selectedEndDate = date;
    notifyListeners();
    await fetchSalaryAdvances();
  }

  // ── Form (create): Employee / Pay Period ─────────────────────────────────
  //
  // Neither depends on the other — they only share the same company scope —
  // so a single company selection batches both into one utils call, per the
  // §5 batching convention. State here is independent of the filter
  // drawer's own Employee/Pay Period lists/search: the form lets the user
  // pick a different company than the one currently filtered.

  Future<void> loadFormEntities({required int companyId}) async {
    _formEmployeeSearch = '';
    _formPayPeriodSearch = '';
    _formPayPeriodsEmployeeId = null;
    _formEmployeesPage = UtilsPaginatedList.initial();
    _formPayPeriodsPage = UtilsPaginatedList.initial();
    _formEmployeesLoading = true;
    _formPayPeriodsLoading = true;
    notifyListeners();

    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        employee: true,
        payPeriod: true,
      );
      _formEmployeesPage = result.employees ?? UtilsPaginatedList.initial();
      _formPayPeriodsPage = result.payPeriods ?? UtilsPaginatedList.initial();
    } catch (_) {
      // Non-fatal: the dropdowns just show no options.
    } finally {
      _formEmployeesLoading = false;
      _formPayPeriodsLoading = false;
      notifyListeners();
    }
  }

  Future<void> searchFormEmployees({
    required int companyId,
    required String query,
  }) async {
    _formEmployeeSearch = query;
    _formEmployeesLoading = true;
    _formEmployeesPage = UtilsPaginatedList.initial();
    notifyListeners();

    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        employee: true,
        employeeSearch: query.isEmpty ? null : query,
      );
      _formEmployeesPage = result.employees ?? UtilsPaginatedList.initial();
    } catch (_) {
    } finally {
      _formEmployeesLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadMoreFormEmployees({required int companyId}) async {
    if (_formEmployeesLoadingMore || !_formEmployeesPage.hasMore) return;

    _formEmployeesLoadingMore = true;
    notifyListeners();

    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        employee: true,
        employeeSearch: _formEmployeeSearch.isEmpty
            ? null
            : _formEmployeeSearch,
        employeePageParams: _formEmployeesPage.nextPageQueryParams,
      );
      final page =
          result.employees ??
          UtilsPaginatedList<SalaryAdvanceEmployeeOptionModel>.initial();
      _formEmployeesPage = _formEmployeesPage.appendPage(page);
    } catch (_) {
    } finally {
      _formEmployeesLoadingMore = false;
      notifyListeners();
    }
  }

  /// Re-fetches the pay periods for [employeeId] (or for the company when
  /// null). With an employee the backend judges each period against that
  /// employee's own payroll and tags the ones whose payroll is already
  /// approved with `approved_payroll_run_id`, which the form turns into an
  /// "request an early payout instead" notice.
  Future<void> reloadFormPayPeriods({
    required int companyId,
    String? employeeId,
  }) async {
    _formPayPeriodsEmployeeId = employeeId;
    await searchFormPayPeriods(companyId: companyId, query: '');
  }

  Future<void> searchFormPayPeriods({
    required int companyId,
    required String query,
  }) async {
    _formPayPeriodSearch = query;
    _formPayPeriodsLoading = true;
    _formPayPeriodsPage = UtilsPaginatedList.initial();
    notifyListeners();

    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        payPeriod: true,
        payPeriodSearch: query.isEmpty ? null : query,
        employeeId: _formPayPeriodsEmployeeId,
      );
      _formPayPeriodsPage = result.payPeriods ?? UtilsPaginatedList.initial();
    } catch (_) {
    } finally {
      _formPayPeriodsLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadMoreFormPayPeriods({required int companyId}) async {
    if (_formPayPeriodsLoadingMore || !_formPayPeriodsPage.hasMore) return;

    _formPayPeriodsLoadingMore = true;
    notifyListeners();

    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        payPeriod: true,
        payPeriodSearch: _formPayPeriodSearch.isEmpty
            ? null
            : _formPayPeriodSearch,
        employeeId: _formPayPeriodsEmployeeId,
        payPeriodPageParams: _formPayPeriodsPage.nextPageQueryParams,
      );
      final page =
          result.payPeriods ??
          UtilsPaginatedList<SalaryAdvancePayPeriodModel>.initial();
      _formPayPeriodsPage = _formPayPeriodsPage.appendPage(page);
    } catch (_) {
    } finally {
      _formPayPeriodsLoadingMore = false;
      notifyListeners();
    }
  }

  // ── Form (create / edit): advance headroom ───────────────────────────────
  //
  // Once an employee and the pay period the advance is repaid from are chosen,
  // the form asks how much they may take (basic salary, projected net pay) and
  // which loan installments that period recovers. Like the form's option lists
  // it is independent of the list screen. A request token discards an answer
  // for a pick the user has since changed.

  DataUiStatus _headroomStatus = DataUiStatus.initial;
  String? _headroomError;
  EmergencyAdvanceHeadroomEvaluation? _headroom;
  int _headroomToken = 0;

  DataUiStatus get headroomStatus => _headroomStatus;
  String? get headroomError => _headroomError;

  /// The latest answer; null while loading, after a failure, or before a pick.
  EmergencyAdvanceHeadroomEvaluation? get headroom => _headroom;

  /// [excludeAdvanceId] is the draft being edited. [loanAdjustments] is the
  /// form's current installment choices (`[{loan, amount}]`); the server prices
  /// the salary with them, and an empty list means none. [outstandingSkips]
  /// (`[{run, key, source}]`) are the carried-forward deductions left out of
  /// the limit, with the same meaning.
  Future<void> fetchAdvanceHeadroom({
    required String employeeId,
    required int payPeriodId,
    int? excludeAdvanceId,
    List<Map<String, dynamic>> loanAdjustments = const [],
    List<Map<String, dynamic>> outstandingSkips = const [],
  }) async {
    final token = ++_headroomToken;
    _headroomStatus = DataUiStatus.loading;
    _headroomError = null;
    _headroom = null;
    notifyListeners();

    try {
      final evaluation = await _repository.fetchAdvanceHeadroom(
        employeeId: employeeId,
        payPeriodId: payPeriodId,
        excludeAdvanceId: excludeAdvanceId,
        loanAdjustments: loanAdjustments,
        outstandingSkips: outstandingSkips,
      );
      if (token != _headroomToken) return;
      _headroom = evaluation;
      _headroomStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (token != _headroomToken) return;
      _headroomStatus = DataUiStatus.error;
      _headroomError = e.message ?? 'Could not work out the advance limit';
    } catch (_) {
      if (token != _headroomToken) return;
      _headroomStatus = DataUiStatus.error;
      _headroomError =
          'Network error. Please check your connection and try again.';
    }
    notifyListeners();
  }

  /// Forgets the figures: the pick they were for changed, or the form closed.
  /// Doesn't notify, so it is safe from a modal's `dispose`.
  void clearAdvanceHeadroom() {
    _headroomToken++;
    _headroomStatus = DataUiStatus.initial;
    _headroomError = null;
    _headroom = null;
  }

  // ── Pay Period Detail (company-statistics) ───────────────────────────────
  //
  // Shown by the "Pay Period Detail" action, which only exists while a pay
  // period filter is set. Fetched when the panel opens, and again after a
  // create or delete while it's open.

  DataUiStatus _payPeriodStatsStatus = DataUiStatus.initial;
  String? _payPeriodStatsError;
  SalaryAdvancePayPeriodStatistics? _payPeriodStats;

  DataUiStatus get payPeriodStatsStatus => _payPeriodStatsStatus;
  String? get payPeriodStatsError => _payPeriodStatsError;
  SalaryAdvancePayPeriodStatistics? get payPeriodStats => _payPeriodStats;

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
        startDate: _selectedStartDate,
        endDate: _selectedEndDate,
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

  // ── Search ────────────────────────────────────────────────────────────────

  Future<void> handleSearch(String query) async {
    _searchQuery = query.isEmpty ? null : query;
    await fetchSalaryAdvances();
  }

  Future<void> clearSearch() async {
    _searchQuery = null;
    await fetchSalaryAdvances();
  }

  // ── Pagination ────────────────────────────────────────────────────────────

  Future<void> goToFirstPage() async {
    if (_currentPage == 1) return;
    await fetchSalaryAdvances(page: 1);
  }

  Future<void> goToPreviousPage() async {
    if (!canGoPrevious) return;
    await fetchSalaryAdvances(page: _currentPage! - 1);
  }

  Future<void> goToNextPage() async {
    if (!canGoNext) return;
    await fetchSalaryAdvances(page: _currentPage! + 1);
  }

  Future<void> goToLastPage() async {
    if (_currentPage == _totalPages) return;
    await fetchSalaryAdvances(page: _totalPages);
  }

  Future<void> jumpToPage(int page) async {
    if (_totalPages == null || page < 1 || page > (_totalPages ?? 1)) return;
    await fetchSalaryAdvances(page: page);
  }

  Future<void> changePageSize(int pageSize) async {
    if (_pageSize == pageSize) return;
    _pageSize = pageSize;
    notifyListeners();
    await fetchSalaryAdvances(page: 1);
  }

  // ── List CRUD ─────────────────────────────────────────────────────────────

  Future<void> fetchSalaryAdvances({int? page}) async {
    final restoredPage = _takeRestoredPage();
    if (page == null && restoredPage != null && restoredPage != 1) {
      await fetchSalaryAdvances(page: restoredPage);
      // The data may have shrunk since the page was left.
      if (_listStatus == DataUiStatus.error) await fetchSalaryAdvances(page: 1);
      return;
    }
    if (_listStatus == DataUiStatus.loading) return;
    _listStatus = DataUiStatus.loading;
    _listError = null;
    notifyListeners();

    try {
      final response = await _repository.fetchSalaryAdvances(
        companyId: _selectedCompanyId,
        employeeId: _selectedEmployeeId,
        status: _selectedStatus,
        payPeriodId: _selectedPayPeriodId,
        startDate: _selectedStartDate,
        endDate: _selectedEndDate,
        search: _searchQuery,
        page: page,
        pageSize: _pageSize,
      );
      _salaryAdvances = response.results;
      _currentPage = response.currentPage;
      _totalPages = response.totalPages;
      _listStatus = response.results.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _listStatus = DataUiStatus.error;
      _listError = e.message ?? 'Failed to load salary advances';
      notifyListeners();
    } catch (_) {
      _listStatus = DataUiStatus.error;
      _listError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  int? _lastCreatedAdvanceId;

  /// The id of the advance the last successful [createSalaryAdvance] made, so
  /// the screen can open it. Null until one has been created.
  int? get lastCreatedAdvanceId => _lastCreatedAdvanceId;

  Future<bool> createSalaryAdvance(Map<String, dynamic> data) async {
    bool success = false;
    _lastCreatedAdvanceId = null;
    try {
      final created = await _repository.createSalaryAdvance(data);
      _lastCreatedAdvanceId = created.id;
      CustomToast.showToast(
        'Salary advance created successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to create salary advance',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    if (success) {
      await fetchSalaryAdvances();
      await _refreshOpenPayPeriodStatistics();
    }
    return success;
  }

  /// Keeps an already-opened Pay Period Detail panel in step with a change to
  /// the advances behind it.
  Future<void> _refreshOpenPayPeriodStatistics() async {
    if (_payPeriodStatsStatus == DataUiStatus.initial) return;
    await fetchPayPeriodStatistics(force: true);
  }

  Future<bool> deleteSalaryAdvance(int id) async {
    bool success = false;
    try {
      final message = await _repository.deleteSalaryAdvance(id);
      CustomToast.showToast(
        message ?? 'Salary advance deleted successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to delete salary advance',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    if (success) {
      await fetchSalaryAdvances();
      await _refreshOpenPayPeriodStatistics();
    }
    return success;
  }

  // ── History ───────────────────────────────────────────────────────────────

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

  void clearHistoryById() {
    _historyById = null;
    _historyByIdStatus = DataUiStatus.initial;
    _historyByIdError = null;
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

    _filterEmployeesPage = UtilsPaginatedList.initial();
    _filterEmployeesLoadingMore = false;
    _filterEmployeeSearch = '';
    _selectedEmployeeId = null;

    _filterPayPeriodsPage = UtilsPaginatedList.initial();
    _filterPayPeriodsLoadingMore = false;
    _filterPayPeriodSearch = '';
    _selectedPayPeriodId = null;
    _selectedPayPeriod = null;

    _selectedStatus = null;
    _selectedStartDate = null;
    _selectedEndDate = null;

    _formEmployeesPage = UtilsPaginatedList.initial();
    _formEmployeesLoading = false;
    _formEmployeesLoadingMore = false;
    _formEmployeeSearch = '';

    _formPayPeriodsPage = UtilsPaginatedList.initial();
    _formPayPeriodsLoading = false;
    _formPayPeriodsLoadingMore = false;
    _formPayPeriodSearch = '';
    _formPayPeriodsEmployeeId = null;
    _lastCreatedAdvanceId = null;

    _salaryAdvances = const [];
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
    _hasOverviewPermission = false;
    _actionPermissionStatus = DataUiStatus.initial;

    resetSelectionMode();
    resetErpPickers();

    clearOverview();
    clearAdvanceHeadroom();
    clearPayPeriodStatistics();

    notifyListeners();
  }
}
