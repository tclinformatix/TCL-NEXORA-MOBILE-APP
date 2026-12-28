import 'package:dio/dio.dart' show CancelToken;
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../models/salary/bonus_record_models.dart';
import '../../models/salary/salary_type_common_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/salaryRepositories/bonus_record_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import '../permissions_provider.dart';
import '../selection_mode_mixin.dart';
import '../../routes/navigation_restorable.dart';
import '../common/paged_list.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The Bonus Records list screen's state.
///
/// Edit, delete and the single-record approve / reject / mark-as-paid live on
/// the details page; the list offers create, the two audit trails and — in
/// selection mode — a bulk approve / reject over the pending rows. The
/// selection set itself is [SelectionModeMixin]'s; this class decides which rows
/// may be in it (the pending ones) and what happens to the selection when the
/// page under it changes.
class BonusRecordProvider extends SafeChangeNotifier
    with SelectionModeMixin<int>
    implements NavigationRestorable {
  final BonusRecordRepository _repository;

  BonusRecordProvider({required BonusRecordRepository repository})
    : _repository = repository;

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  // ── Permissions ───────────────────────────────────────────────────────────

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;
  bool _hasApprovePermission = false;
  bool _hasRejectPermission = false;
  bool _hasAuditViewPermission = false;
  bool _hasAuditViewModelPermission = false;

  /// `loading` until the (forced) permission check has answered, so the screen
  /// shows a spinner instead of flashing the no-permission view.
  DataUiStatus get permissionStatus => _permissionStatus;
  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;
  bool get hasApprovePermission => _hasApprovePermission;
  bool get hasRejectPermission => _hasRejectPermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;
  bool get hasAuditViewModelPermission => _hasAuditViewModelPermission;

  /// Bulk actions need at least one of the two decisions.
  bool get canBulkDecide => _hasApprovePermission || _hasRejectPermission;

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();

    final permissionProvider = context.read<PermissionsProvider>();

    final results = await permissionProvider.bulkCheckPermissions(
      requests: [
        for (final action in [
          PermissionAction.view,
          PermissionAction.create,
          PermissionAction.approve,
          PermissionAction.reject,
          PermissionAction.auditView,
          PermissionAction.auditViewModel,
        ])
          PermissionCheckRequest(PermissionFeature.bonusRecords, action),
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
        case PermissionAction.approve:
          _hasApprovePermission = result.allowed;
          break;
        case PermissionAction.reject:
          _hasRejectPermission = result.allowed;
          break;
        case PermissionAction.auditView:
          _hasAuditViewPermission = result.allowed;
          break;
        case PermissionAction.auditViewModel:
          _hasAuditViewModelPermission = result.allowed;
          break;
      }
    }
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  // ── Statuses / errors ─────────────────────────────────────────────────────

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  DataUiStatus _optionsStatus = DataUiStatus.initial;
  DataUiStatus _historyByIdStatus = DataUiStatus.initial;

  String? _utilsError;
  String? _historyByIdError;

  DataUiStatus get utilsStatus => _utilsStatus;

  /// The company-scoped employee / bonus type / pay period lists of the filter
  /// drawer. A failure here leaves those dropdowns empty; it never blocks the
  /// list.
  DataUiStatus get optionsStatus => _optionsStatus;
  DataUiStatus get listStatus => list.status;
  DataUiStatus get historyByIdStatus => _historyByIdStatus;

  String? get utilsError => _utilsError;
  String? get listError => list.error;
  String? get historyByIdError => _historyByIdError;

  // ── Filters ───────────────────────────────────────────────────────────────

  List<SalaryTypeCompanyModel> _companies = const [];
  List<SalaryTypeChoice> _statuses = defaultBonusStatuses;
  int? _selectedCompanyId;
  String? _selectedEmployeeId;
  int? _selectedBonusTypeId;
  int? _selectedPayPeriodId;
  String? _selectedStatus;
  DateTime? _dateFrom;
  DateTime? _dateTo;
  String? _searchQuery;

  final PagedOptionList<BonusEmployeeOption> _employees =
      PagedOptionList<BonusEmployeeOption>();
  final PagedOptionList<BonusTypeOption> _bonusTypeOptions =
      PagedOptionList<BonusTypeOption>();
  final PagedOptionList<BonusPayPeriodOption> _payPeriods =
      PagedOptionList<BonusPayPeriodOption>();

  List<SalaryTypeCompanyModel> get filterCompanies => _companies;
  List<SalaryTypeChoice> get statuses => _statuses;
  int? get selectedCompanyId => _selectedCompanyId;
  String? get selectedEmployeeId => _selectedEmployeeId;
  int? get selectedBonusTypeId => _selectedBonusTypeId;
  int? get selectedPayPeriodId => _selectedPayPeriodId;
  String? get selectedStatus => _selectedStatus;
  DateTime? get dateFrom => _dateFrom;
  DateTime? get dateTo => _dateTo;

  List<BonusEmployeeOption> get employeeOptions => _employees.items;
  bool get employeesHasMore => _employees.hasMore;
  bool get employeesLoadingMore => _employees.isLoadingMore;

  List<BonusTypeOption> get bonusTypeOptions => _bonusTypeOptions.items;
  bool get bonusTypesHasMore => _bonusTypeOptions.hasMore;
  bool get bonusTypesLoadingMore => _bonusTypeOptions.isLoadingMore;

  List<BonusPayPeriodOption> get payPeriodOptions => _payPeriods.items;
  bool get payPeriodsHasMore => _payPeriods.hasMore;
  bool get payPeriodsLoadingMore => _payPeriods.isLoadingMore;

  SalaryTypeCompanyModel? get selectedCompany {
    final id = _selectedCompanyId;
    if (id == null) return null;
    for (final c in _companies) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// Whether the list is narrowed by anything but the company.
  bool get hasActiveFilters =>
      _selectedEmployeeId != null ||
      _selectedBonusTypeId != null ||
      _selectedPayPeriodId != null ||
      _selectedStatus != null ||
      _dateFrom != null ||
      _dateTo != null ||
      _searchQuery != null;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedEmployeeId != null ? 1 : 0) +
      (_selectedBonusTypeId != null ? 1 : 0) +
      (_selectedPayPeriodId != null ? 1 : 0) +
      (_selectedStatus != null ? 1 : 0) +
      (_dateFrom != null ? 1 : 0) +
      (_dateTo != null ? 1 : 0);

  static String _dateParam(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

  // ── List data ─────────────────────────────────────────────────────────────

  late final list = PagedList<BonusRecordModel>(
    fetch: _fetchPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load bonus records',
  );

  List<BonusRecordModel> get bonusRecords => list.items;

  // ── Selection mode (bulk approve / reject) ────────────────────────────────

  /// The loaded rows' pending ids: what "Select All" selects and what the
  /// checkbox's "all selected" state is measured against.
  List<int> get selectableIds => list.items
      .where((r) => r.isPending)
      .map((r) => r.id)
      .toList(growable: false);

  /// Whether [record] can be bulk approved / rejected: only a pending one can.
  bool isItemSelectable(BonusRecordModel record) => record.isPending;

  List<BonusRecordModel> get selectedRecords => list.items
      .where((r) => selectedIds.contains(r.id))
      .toList(growable: false);

  static const String _onlyPendingMessage =
      'Only pending bonus records can be approved or rejected';

  /// Long-press entry point. Silently does nothing without a decision
  /// permission (a long-press has no visible affordance to explain), but toasts
  /// for a row that isn't pending, the expected case for an authorised user.
  void startSelectionMode(BonusRecordModel record) {
    if (!canBulkDecide) return;
    if (!isItemSelectable(record)) {
      CustomToast.showToast(_onlyPendingMessage, type: ToastType.warning);
      return;
    }
    enterSelectionMode(record.id);
  }

  /// The menu entry's route into selection mode, with nothing preselected.
  /// Returns false (after saying why) when there is nothing on the page to pick.
  bool startBulkSelection() {
    if (!canBulkDecide) return false;
    if (selectableIds.isEmpty) {
      CustomToast.showToast(
        'No pending bonus records on this page to approve or reject',
        type: ToastType.warning,
      );
      return false;
    }
    enterSelectionMode();
    return true;
  }

  /// Row-tap-while-in-selection-mode entry point.
  void toggleItemSelection(BonusRecordModel record) {
    if (!isItemSelectable(record)) {
      CustomToast.showToast(_onlyPendingMessage, type: ToastType.warning);
      return;
    }
    toggleSelection(record.id);
  }

  void toggleSelectAll() {
    if (selectedCount >= selectableIds.length) {
      deselectAll();
    } else {
      selectAll(selectableIds);
    }
  }

  /// Selection covers the loaded rows: a record that is no longer in the list
  /// can't be reviewed in the confirmation, so it must not stay selected.
  void _pruneSelection() {
    if (!isSelectionMode) return;
    final onPage = selectableIds.toSet();
    final keep = selectedIds.where(onPage.contains).toList();
    if (keep.length != selectedCount) selectAll(keep);
  }

  // ── History ───────────────────────────────────────────────────────────────

  AuditHistoryByIdResponse<SalaryTypeHistoryByIdData>? _historyById;
  int? _lastHistoryByIdId;

  AuditHistoryByIdResponse<SalaryTypeHistoryByIdData>? get historyById =>
      _historyById;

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
      final utils = await _repository.fetchUtils();
      _companies = utils.companies;
      if (utils.statuses.isNotEmpty) _statuses = utils.statuses;

      if (_companies.isNotEmpty &&
          !_companies.any((c) => c.id == _selectedCompanyId)) {
        _selectedCompanyId = _companies.first.id;
      }

      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();

      if (_selectedCompanyId != null) {
        // The list is what the user is waiting for; the drawer's lists load
        // alongside it.
        await Future.wait([fetchBonusRecords(), _loadScopedOptions()]);
      }
    } on ApiException catch (e) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load filters';
      notifyListeners();
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = _networkError;
      notifyListeners();
    }
  }

  /// Employee, bonus type and pay period options for the selected company, in
  /// one utils call.
  Future<void> _loadScopedOptions() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;

    _optionsStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      final response = await _repository.fetchScopedOptions(
        companyId: companyId,
        employees: true,
        bonusTypes: true,
        payPeriods: true,
      );
      // A company switched in the meantime has already reset these lists.
      if (companyId != _selectedCompanyId) return;
      _employees.setPage(response.employees);
      _bonusTypeOptions.setPage(response.bonusTypes);
      _payPeriods.setPage(response.payPeriods);
      _optionsStatus = DataUiStatus.loaded;
    } catch (_) {
      if (companyId != _selectedCompanyId) return;
      _optionsStatus = DataUiStatus.error;
    }
    notifyListeners();
  }

  void _resetScopedOptions() {
    _employees.reset();
    _bonusTypeOptions.reset();
    _payPeriods.reset();
    _optionsStatus = DataUiStatus.initial;
  }

  Future<UtilsPaginatedList<BonusEmployeeOption>?> _fetchEmployees(
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return null;
    try {
      final response = await _repository.fetchScopedOptions(
        companyId: companyId,
        employees: true,
        employeeSearch: search,
        pageParams: pageParams,
      );
      return response.employees ??
          UtilsPaginatedList<BonusEmployeeOption>.initial();
    } catch (_) {
      return null;
    }
  }

  Future<UtilsPaginatedList<BonusTypeOption>?> _fetchBonusTypes(
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return null;
    try {
      final response = await _repository.fetchScopedOptions(
        companyId: companyId,
        bonusTypes: true,
        bonusTypeSearch: search,
        pageParams: pageParams,
      );
      return response.bonusTypes ??
          UtilsPaginatedList<BonusTypeOption>.initial();
    } catch (_) {
      return null;
    }
  }

  Future<UtilsPaginatedList<BonusPayPeriodOption>?> _fetchPayPeriods(
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return null;
    try {
      final response = await _repository.fetchScopedOptions(
        companyId: companyId,
        payPeriods: true,
        payPeriodSearch: search,
        pageParams: pageParams,
      );
      return response.payPeriods ??
          UtilsPaginatedList<BonusPayPeriodOption>.initial();
    } catch (_) {
      return null;
    }
  }

  Future<void> searchEmployees(String query) =>
      _employees.search(query, _fetchEmployees, notifyListeners);
  Future<void> loadMoreEmployees() =>
      _employees.loadMore(_fetchEmployees, notifyListeners);

  Future<void> searchBonusTypes(String query) =>
      _bonusTypeOptions.search(query, _fetchBonusTypes, notifyListeners);
  Future<void> loadMoreBonusTypes() =>
      _bonusTypeOptions.loadMore(_fetchBonusTypes, notifyListeners);

  Future<void> searchPayPeriods(String query) =>
      _payPeriods.search(query, _fetchPayPeriods, notifyListeners);
  Future<void> loadMorePayPeriods() =>
      _payPeriods.loadMore(_fetchPayPeriods, notifyListeners);

  Future<void> selectCompany(int? id) async {
    if (id == _selectedCompanyId) return;

    _selectedCompanyId = id;
    // Employee, bonus type and pay period belong to the company; the rest of
    // the filters don't.
    _selectedEmployeeId = null;
    _selectedBonusTypeId = null;
    _selectedPayPeriodId = null;
    _resetScopedOptions();
    resetSelectionMode();
    clearHistoryById();
    notifyListeners();

    if (id != null) {
      await Future.wait([fetchBonusRecords(), _loadScopedOptions()]);
    } else {
      list.reset();
      notifyListeners();
    }
  }

  Future<void> selectEmployee(String? id) async {
    if (id == _selectedEmployeeId) return;
    _selectedEmployeeId = id;
    notifyListeners();
    await fetchBonusRecords();
  }

  Future<void> selectBonusType(int? id) async {
    if (id == _selectedBonusTypeId) return;
    _selectedBonusTypeId = id;
    notifyListeners();
    await fetchBonusRecords();
  }

  Future<void> selectPayPeriod(int? id) async {
    if (id == _selectedPayPeriodId) return;
    _selectedPayPeriodId = id;
    notifyListeners();
    await fetchBonusRecords();
  }

  Future<void> selectStatus(String? value) async {
    if (value == _selectedStatus) return;
    _selectedStatus = value;
    notifyListeners();
    await fetchBonusRecords();
  }

  /// Sets either bound of the bonus date range; `null` clears it.
  Future<void> setDateRange({DateTime? from, DateTime? to}) async {
    if (from == _dateFrom && to == _dateTo) return;
    _dateFrom = from;
    _dateTo = to;
    notifyListeners();
    await fetchBonusRecords();
  }

  /// Clears every filter and the search, back to the first company.
  Future<void> resetFilters() async {
    _selectedEmployeeId = null;
    _selectedBonusTypeId = null;
    _selectedPayPeriodId = null;
    _selectedStatus = null;
    _dateFrom = null;
    _dateTo = null;
    _searchQuery = null;
    final firstCompany = _companies.firstOrNull?.id;
    final companyChanged = firstCompany != _selectedCompanyId;
    _selectedCompanyId = firstCompany;
    // The company's own lists were searched by the user; start them over.
    _resetScopedOptions();
    resetSelectionMode();
    clearHistoryById();
    notifyListeners();

    if (_selectedCompanyId != null) {
      await Future.wait([fetchBonusRecords(), _loadScopedOptions()]);
    } else if (companyChanged) {
      list.reset();
      notifyListeners();
    }
  }

  // ── Search ────────────────────────────────────────────────────────────────

  Future<void> handleSearch(String query) async {
    final next = query.isEmpty ? null : query;
    if (next == _searchQuery) return;
    _searchQuery = next;
    await fetchBonusRecords();
  }

  Future<void> clearSearch() => handleSearch('');

  // ── List ──────────────────────────────────────────────────────────────────

  /// Reads the list from the start, with the filters in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetchBonusRecords({bool silent = false}) async {
    if (_selectedCompanyId == null) return;
    await list.refresh(silent: silent);
    // Still loading when a newer read took over: that one does it.
    if (list.status != DataUiStatus.loading) _pruneSelection();
  }

  Future<PageResult<BonusRecordModel>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final response = await _repository.fetchBonusRecords(
      companyId: _selectedCompanyId!,
      status: _selectedStatus,
      employeeId: _selectedEmployeeId,
      bonusTypeId: _selectedBonusTypeId,
      payPeriodId: _selectedPayPeriodId,
      dateFrom: _dateFrom == null ? null : _dateParam(_dateFrom!),
      dateTo: _dateTo == null ? null : _dateParam(_dateTo!),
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

  /// Reads the loaded rows again and keeps the place on screen. The details
  /// provider shares no state with this one, so its screen calls this after a
  /// change there.
  Future<void> refreshList() {
    return fetchBonusRecords(silent: true);
  }

  // ── Create ────────────────────────────────────────────────────────────────

  /// The new record is the newest, so the list goes back to its first page to
  /// show it.
  Future<bool> createBonusRecord(Map<String, dynamic> data) async {
    bool success = false;
    try {
      await _repository.createBonusRecord(data);
      CustomToast.showToast(
        'Bonus record created successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to create bonus record',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    if (success) await fetchBonusRecords();
    return success;
  }

  // ── Bulk approve / reject ─────────────────────────────────────────────────

  /// Approves or rejects the selected records ([action] is `approve` or
  /// `reject`). The server decides each record on its own and reports the ones
  /// it skipped, so a partial success is a result, not an error: the caller
  /// shows [BonusBulkDecisionResult.results] when [BonusBulkDecisionResult.hasFailures].
  /// Returns `null` when the call itself failed (nothing was decided, and the
  /// selection is kept so it can be retried).
  Future<BonusBulkDecisionResult?> bulkDecide({
    required String action,
    String? remarks,
  }) async {
    final ids = selectedIds.toList(growable: false);
    if (ids.isEmpty) return null;

    BonusBulkDecisionResult? result;
    try {
      result = await _repository.bulkDecide(
        action: action,
        bonusRecordIds: ids,
        remarks: remarks,
      );
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to $action the selected bonus records',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    if (result == null) return null;

    if (!result.hasFailures) {
      CustomToast.showToast(
        '${action == 'approve' ? 'Approved' : 'Rejected'} '
        '${result.succeeded} bonus record${result.succeeded == 1 ? '' : 's'}',
        type: ToastType.success,
      );
    }
    exitSelectionMode();
    await refreshList();
    return result;
  }

  // ── History ───────────────────────────────────────────────────────────────

  Future<void> fetchHistoryById({required int id, bool force = false}) async {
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
      _historyByIdError = _networkError;
      notifyListeners();
    }
  }

  void clearHistoryById() {
    _historyById = null;
    _historyByIdStatus = DataUiStatus.initial;
    _historyByIdError = null;
    _lastHistoryByIdId = null;
  }

  // ── Back navigation ───────────────────────────────────────────────────────

  @override
  Map<String, Object?>? captureNavigationState() {
    return {
      'company': _selectedCompanyId,
      'employee': _selectedEmployeeId,
      'bonusType': _selectedBonusTypeId,
      'payPeriod': _selectedPayPeriodId,
      'status': _selectedStatus,
      'dateFrom': _dateFrom,
      'dateTo': _dateTo,
      'search': _searchQuery,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as int?;
    _selectedEmployeeId = state['employee'] as String?;
    _selectedBonusTypeId = state['bonusType'] as int?;
    _selectedPayPeriodId = state['payPeriod'] as int?;
    _selectedStatus = state['status'] as String?;
    _dateFrom = state['dateFrom'] as DateTime?;
    _dateTo = state['dateTo'] as DateTime?;
    _searchQuery = state['search'] as String?;
    notifyListeners();
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetDataAndState() {
    _permissionStatus = DataUiStatus.initial;
    _utilsStatus = DataUiStatus.initial;
    _historyByIdStatus = DataUiStatus.initial;
    _utilsError = null;
    _historyByIdError = null;

    _companies = const [];
    _statuses = defaultBonusStatuses;
    _selectedCompanyId = null;
    _selectedEmployeeId = null;
    _selectedBonusTypeId = null;
    _selectedPayPeriodId = null;
    _selectedStatus = null;
    _dateFrom = null;
    _dateTo = null;
    _searchQuery = null;
    _resetScopedOptions();

    list.reset();

    _historyById = null;
    _lastHistoryByIdId = null;

    _hasViewPermission = false;
    _hasCreatePermission = false;
    _hasApprovePermission = false;
    _hasRejectPermission = false;
    _hasAuditViewPermission = false;
    _hasAuditViewModelPermission = false;

    resetSelectionMode();

    notifyListeners();
  }
}
