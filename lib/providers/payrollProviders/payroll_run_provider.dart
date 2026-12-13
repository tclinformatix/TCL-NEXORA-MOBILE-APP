import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/employee/employee_bulk_models.dart';
import '../../models/payroll/payroll_disbursement_models.dart';
import '../../models/payroll/payroll_run_models.dart';
import '../../models/permission_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/payrollRepositories/payroll_cost_center_repository.dart';
import '../../repositories/payrollRepositories/payroll_run_repository.dart';
import '../../repositories/payrollRepositories/tax_summary_repository.dart'
    show TaxExportFormat;
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import '../permissions_provider.dart';
import 'payroll_paged_list.dart';
import '../../routes/navigation_restorable.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

const String _networkError =
    'Network error. Please check your connection and try again.';

/// What the signed-in user may do with payroll runs. Shared by the list and a
/// run's page, which check the same set in one request.
///
/// Most of it is `payroll-run-management`. Paying is also accepted from
/// `payroll-disbursement` (see `PayrollDisbursementPermissions`), and raising a
/// bank advice from `bank-advice`.
class PayrollRunPermissions {
  bool view = false;
  bool create = false;
  bool update = false;
  bool delete = false;
  bool auditView = false;
  bool auditViewModel = false;
  bool export = false;
  bool excelExport = false;
  bool exportSystemGenerated = false;
  bool simulate = false;
  bool calculate = false;
  bool finalize = false;
  bool markAsPay = false;

  /// The record sheet: a changed Monthly Salary needs `edit-monthly-salary` on
  /// top of `update`, and the bulk update one grant per file format (the
  /// umbrella `bulk-upload` counts for all three).
  bool editMonthlySalary = false;
  bool bulkUpload = false;
  bool bulkUploadExcel = false;
  bool bulkUploadCsv = false;
  bool bulkUploadJson = false;

  /// `payroll-disbursement`'s own grants.
  bool disbursementView = false;
  bool disbursementMarkAsPay = false;

  /// `bank-advice`'s `create`.
  bool bankAdviceCreate = false;

  /// Either feature lets you pay a run.
  bool get canPay => markAsPay || disbursementMarkAsPay;

  /// The disbursement page opens for a view grant on either feature.
  bool get canOpenDisbursement => view || disbursementView;

  bool get canExport => export || excelExport;

  /// The formats the bulk update may be uploaded in.
  List<EmployeeBulkFormat> get bulkFormats => [
    for (final format in EmployeeBulkFormat.values)
      if (bulkUpload ||
          switch (format) {
            EmployeeBulkFormat.xlsx => bulkUploadExcel,
            EmployeeBulkFormat.csv => bulkUploadCsv,
            EmployeeBulkFormat.json => bulkUploadJson,
          })
        format,
  ];

  bool get canBulkUpload => bulkFormats.isNotEmpty;

  /// Raising a letter is `create` on `bank-advice` or on the run feature.
  bool get canGenerateAdvice => create || bankAdviceCreate;

  void clear() {
    view = create = update = delete = false;
    auditView = auditViewModel = false;
    export = excelExport = exportSystemGenerated = false;
    simulate = calculate = finalize = markAsPay = false;
    editMonthlySalary = bulkUpload = false;
    bulkUploadExcel = bulkUploadCsv = bulkUploadJson = false;
    disbursementView = disbursementMarkAsPay = bankAdviceCreate = false;
  }

  Future<void> check(BuildContext context, {bool forceRefresh = false}) async {
    final permissions = context.read<PermissionsProvider>();
    final userId =
        permissions.loadedUserId ??
        context.read<AuthProvider>().currentUser!.username;

    const run = PermissionFeature.payrollRunManagement;
    const disbursement = PermissionFeature.payrollDisbursement;
    final results = await permissions.bulkCheckPermissions(
      requests: [
        for (final action in const [
          PermissionAction.view,
          PermissionAction.create,
          PermissionAction.update,
          PermissionAction.delete,
          PermissionAction.auditView,
          PermissionAction.auditViewModel,
          PermissionAction.export,
          PermissionAction.excelExport,
          PermissionAction.exportSystemGenerated,
          PermissionAction.simulate,
          PermissionAction.calculate,
          PermissionAction.finalize,
          PermissionAction.markAsPay,
          PermissionAction.editMonthlySalary,
          PermissionAction.bulkUpload,
          PermissionAction.bulkUploadExcel,
          PermissionAction.bulkUploadCsv,
          PermissionAction.bulkUploadJson,
        ])
          PermissionCheckRequest(run, action),
        PermissionCheckRequest(disbursement, PermissionAction.view),
        PermissionCheckRequest(disbursement, PermissionAction.markAsPay),
        PermissionCheckRequest(
          PermissionFeature.bankAdvice,
          PermissionAction.create,
        ),
      ],
      userId: userId,
      forceRefresh: forceRefresh,
    );

    clear();
    for (final result in results) {
      if (!result.allowed) continue;
      if (result.feature == disbursement) {
        if (result.action == PermissionAction.view) disbursementView = true;
        if (result.action == PermissionAction.markAsPay) {
          disbursementMarkAsPay = true;
        }
        continue;
      }
      if (result.feature == PermissionFeature.bankAdvice) {
        bankAdviceCreate = true;
        continue;
      }
      switch (result.action) {
        case PermissionAction.view:
          view = true;
        case PermissionAction.create:
          create = true;
        case PermissionAction.update:
          update = true;
        case PermissionAction.delete:
          delete = true;
        case PermissionAction.auditView:
          auditView = true;
        case PermissionAction.auditViewModel:
          auditViewModel = true;
        case PermissionAction.export:
          export = true;
        case PermissionAction.excelExport:
          excelExport = true;
        case PermissionAction.exportSystemGenerated:
          exportSystemGenerated = true;
        case PermissionAction.simulate:
          simulate = true;
        case PermissionAction.calculate:
          calculate = true;
        case PermissionAction.finalize:
          finalize = true;
        case PermissionAction.markAsPay:
          markAsPay = true;
        case PermissionAction.editMonthlySalary:
          editMonthlySalary = true;
        case PermissionAction.bulkUpload:
          bulkUpload = true;
        case PermissionAction.bulkUploadExcel:
          bulkUploadExcel = true;
        case PermissionAction.bulkUploadCsv:
          bulkUploadCsv = true;
        case PermissionAction.bulkUploadJson:
          bulkUploadJson = true;
      }
    }
  }
}

/// The Payroll Run list: a company's runs, newest first, filtered by location /
/// pay period / status / date range and searched by name, with the pipeline
/// totals (runs and net pay per stage) for the same filters.
class PayrollRunProvider extends SafeChangeNotifier
    implements NavigationRestorable {
  final PayrollRunRepository _repository;
  final PayrollCostCenterRepository _costCenterRepository;

  PayrollRunProvider({
    required PayrollRunRepository repository,
    required PayrollCostCenterRepository costCenterRepository,
    PayrollRunPermissions? permissions,
  }) : _repository = repository,
       _costCenterRepository = costCenterRepository,
       permissions = permissions ?? PayrollRunPermissions();

  // ── Permissions ───────────────────────────────────────────────────────────

  final PayrollRunPermissions permissions;
  DataUiStatus _permissionStatus = DataUiStatus.initial;

  DataUiStatus get permissionStatus => _permissionStatus;
  bool get hasViewPermission => permissions.view;

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();
    await permissions.check(context, forceRefresh: forceRefresh);
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  // ── Statuses ──────────────────────────────────────────────────────────────

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  String? _utilsError;
  DataUiStatus _summaryStatus = DataUiStatus.initial;
  PayrollRunStatusSummary? _summary;
  int _summaryToken = 0;

  DataUiStatus get utilsStatus => _utilsStatus;
  String? get utilsError => _utilsError;
  DataUiStatus get summaryStatus => _summaryStatus;
  PayrollRunStatusSummary? get summary => _summary;

  // ── Filters ───────────────────────────────────────────────────────────────

  List<PayrollDisbursementCompany> _companies = const [];
  List<PayrollRunStatusOption> _statusOptions = PayrollRunStatusOption.defaults;
  int? _selectedCompanyId;
  int? _selectedLocationId;
  int? _selectedPayPeriodId;
  String? _selectedStatus;
  DateTime? _startDate;
  DateTime? _endDate;

  final PagedOptionList<PayrollDisbursementLocation> _locations =
      PagedOptionList();
  final PagedOptionList<PayrollDisbursementPayPeriod> _payPeriods =
      PagedOptionList();

  List<PayrollDisbursementCompany> get filterCompanies => _companies;
  List<PayrollRunStatusOption> get statusOptions => _statusOptions;
  int? get selectedCompanyId => _selectedCompanyId;
  int? get selectedLocationId => _selectedLocationId;
  int? get selectedPayPeriodId => _selectedPayPeriodId;
  String? get selectedStatus => _selectedStatus;
  DateTime? get startDate => _startDate;
  DateTime? get endDate => _endDate;

  PayrollDisbursementCompany? get selectedCompany {
    for (final c in _companies) {
      if (c.id == _selectedCompanyId) return c;
    }
    return null;
  }

  List<PayrollDisbursementLocation> get filterLocations => _locations.items;
  bool get filterLocationsHasMore => _locations.hasMore;
  bool get filterLocationsLoadingMore => _locations.isLoadingMore;
  List<PayrollDisbursementPayPeriod> get filterPayPeriods => _payPeriods.items;
  bool get filterPayPeriodsHasMore => _payPeriods.hasMore;
  bool get filterPayPeriodsLoadingMore => _payPeriods.isLoadingMore;

  /// How many filters narrow the list beyond the company.
  int get activeFilterCount =>
      (_selectedLocationId != null ? 1 : 0) +
      (_selectedPayPeriodId != null ? 1 : 0) +
      (_selectedStatus != null ? 1 : 0) +
      (_startDate != null ? 1 : 0) +
      (_endDate != null ? 1 : 0);

  // ── The list ──────────────────────────────────────────────────────────────

  final PayrollPagedList<PayrollRunListItem> _runs = PayrollPagedList();

  DataUiStatus get listStatus => _runs.status;
  String? get listError => _runs.error;
  List<PayrollRunListItem> get runs => _runs.items;
  int get currentPage => _runs.currentPage;
  int get totalPages => _runs.totalPages;
  int get totalRuns => _runs.count;
  int get pageSize => _runs.pageSize;
  String get searchQuery => _runs.search;

  // ── Accounting readiness ──────────────────────────────────────────────────

  int _unassignedCostCenterCount = 0;
  int _accountingToken = 0;

  /// Employees of the company with no cost centre. Payroll journal lines need
  /// one, so they block a run from reaching the ledger.
  int get unassignedCostCenterCount => _unassignedCostCenterCount;
  // ── Back navigation ───────────────────────────────────────────────────────

  @override
  Map<String, Object?>? captureNavigationState() {
    return {
      'company': _selectedCompanyId,
      'location': _selectedLocationId,
      'payPeriod': _selectedPayPeriodId,
      'status': _selectedStatus,
      'startDate': _startDate,
      'endDate': _endDate,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as int?;
    _selectedLocationId = state['location'] as int?;
    _selectedPayPeriodId = state['payPeriod'] as int?;
    _selectedStatus = state['status'] as String?;
    _startDate = state['startDate'] as DateTime?;
    _endDate = state['endDate'] as DateTime?;
    notifyListeners();
  }

  void resetDataAndState() {
    permissions.clear();
    _permissionStatus = DataUiStatus.initial;
    _utilsStatus = DataUiStatus.initial;
    _utilsError = null;
    _summaryStatus = DataUiStatus.initial;
    _summary = null;
    _summaryToken++;
    _companies = const [];
    _statusOptions = PayrollRunStatusOption.defaults;
    _selectedCompanyId = null;
    _clearFilters();
    _locations.reset();
    _payPeriods.reset();
    _runs.reset();
    _unassignedCostCenterCount = 0;
    _accountingToken++;
    clearHistoryById();
    _exportingFormat = null;
    notifyListeners();
  }

  void _clearFilters() {
    _selectedLocationId = null;
    _selectedPayPeriodId = null;
    _selectedStatus = null;
    _startDate = null;
    _endDate = null;
  }

  // ── Utils / company ───────────────────────────────────────────────────────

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
      _statusOptions = utils.statuses;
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
      _utilsError = _networkError;
      notifyListeners();
    }
  }

  /// Locations and pay periods in one request (§5), then the list, the
  /// pipeline totals and the cost-centre check.
  Future<void> _loadCompanyScopedData() async {
    await _fetchScopedOptions();
    await Future.wait([_reload(), refreshAccountingStatus()]);
  }

  Future<void> _fetchScopedOptions() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    _locations.reset();
    _payPeriods.reset();
    try {
      final scoped = await _repository.fetchScopedUtils(
        companyId: companyId,
        location: true,
        payPeriod: true,
      );
      _locations.setPage(scoped.locations);
      _payPeriods.setPage(scoped.payPeriods);
    } on ApiException catch (e) {
      _utilsError = e.message ?? 'Failed to load the filter options';
    } catch (_) {
      _utilsError = 'Network error. Please check your connection.';
    }
    notifyListeners();
  }

  Future<void> _reload() => Future.wait([fetchRuns(page: 1), fetchSummary()]);

  Future<void> selectCompany(int? id) async {
    if (id == null || id == _selectedCompanyId) return;
    _selectedCompanyId = id;
    _clearFilters();
    _runs.search = '';
    _unassignedCostCenterCount = 0;
    notifyListeners();
    await _loadCompanyScopedData();
  }

  Future<void> selectLocation(int? id) async {
    _selectedLocationId = id;
    notifyListeners();
    await _reload();
  }

  /// Picking a pay period also sets the date range to its dates, and clearing
  /// it clears them — the two filters would otherwise contradict each other.
  Future<void> selectPayPeriod(int? id) async {
    _selectedPayPeriodId = id;
    if (id == null) {
      _startDate = null;
      _endDate = null;
    } else {
      for (final period in _payPeriods.items) {
        if (period.id == id) {
          _startDate = period.startDate;
          _endDate = period.endDate;
          break;
        }
      }
    }
    notifyListeners();
    await _reload();
  }

  Future<void> selectStatus(String? status) async {
    _selectedStatus = (status == null || status.isEmpty) ? null : status;
    notifyListeners();
    // The pipeline totals ignore the status filter, so only the list reloads.
    await fetchRuns(page: 1);
  }

  /// A tap on a pipeline stage: filters to it, or clears the filter when it
  /// is the stage already showing.
  Future<void> toggleStatus(String status) =>
      selectStatus(_selectedStatus == status ? null : status);

  Future<void> setStartDate(DateTime? date) async {
    _startDate = date;
    notifyListeners();
    await _reload();
  }

  Future<void> setEndDate(DateTime? date) async {
    _endDate = date;
    notifyListeners();
    await _reload();
  }

  /// Clears everything but the company.
  Future<void> resetFilters() async {
    _clearFilters();
    _runs.search = '';
    notifyListeners();
    if (_selectedCompanyId != null) await _reload();
  }

  // ── Server-searched filter lists ──────────────────────────────────────────

  Future<UtilsPaginatedList<PayrollDisbursementLocation>?> _fetchLocations(
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return null;
    try {
      final scoped = await _repository.fetchScopedUtils(
        companyId: companyId,
        location: true,
        locationSearch: search,
        pageParams: pageParams,
      );
      return scoped.locations;
    } catch (_) {
      return null;
    }
  }

  Future<UtilsPaginatedList<PayrollDisbursementPayPeriod>?> _fetchPayPeriods(
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return null;
    try {
      final scoped = await _repository.fetchScopedUtils(
        companyId: companyId,
        payPeriod: true,
        payPeriodSearch: search,
        pageParams: pageParams,
      );
      return scoped.payPeriods;
    } catch (_) {
      return null;
    }
  }

  Future<void> searchLocations(String query) =>
      _locations.search(query, _fetchLocations, notifyListeners);
  Future<void> loadMoreLocations() =>
      _locations.loadMore(_fetchLocations, notifyListeners);
  Future<void> searchPayPeriods(String query) =>
      _payPeriods.search(query, _fetchPayPeriods, notifyListeners);
  Future<void> loadMorePayPeriods() =>
      _payPeriods.loadMore(_fetchPayPeriods, notifyListeners);

  // ── List + pipeline totals ────────────────────────────────────────────────

  static String? _apiDate(DateTime? date) => date == null
      ? null
      : '${date.year.toString().padLeft(4, '0')}-'
            '${date.month.toString().padLeft(2, '0')}-'
            '${date.day.toString().padLeft(2, '0')}';

  Future<PayrollPagedResult<PayrollRunListItem>> _runsPage(
    int page,
    int pageSize,
    String search,
  ) async {
    final result = await _repository.fetchRuns(
      companyId: _selectedCompanyId!,
      locationId: _selectedLocationId,
      payPeriodId: _selectedPayPeriodId,
      status: _selectedStatus,
      startDate: _apiDate(_startDate),
      endDate: _apiDate(_endDate),
      search: search,
      page: page,
      pageSize: pageSize,
    );
    return (items: result.runs, page: result.page);
  }

  Future<void> fetchRuns({int? page, bool silent = false}) async {
    if (_selectedCompanyId == null) return;
    await _runs.load(
      _runsPage,
      notifyListeners,
      page: page,
      silent: silent,
      failure: 'Failed to load the payroll runs',
    );
  }

  /// A failure leaves the pipeline's tiles empty rather than failing the list.
  Future<void> fetchSummary() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    final token = ++_summaryToken;
    _summaryStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      final summary = await _repository.fetchStatusSummary(
        companyId: companyId,
        locationId: _selectedLocationId,
        payPeriodId: _selectedPayPeriodId,
        startDate: _apiDate(_startDate),
        endDate: _apiDate(_endDate),
        search: _runs.search,
      );
      if (token != _summaryToken) return;
      _summary = summary;
      _summaryStatus = DataUiStatus.loaded;
    } catch (_) {
      if (token != _summaryToken) return;
      _summary = null;
      _summaryStatus = DataUiStatus.error;
    }
    notifyListeners();
  }

  /// Unassigned employees of the company. A company with no payroll accounting
  /// config yet, or ERP unreachable, is not worth a toast on a page whose job
  /// is listing runs — the posting path reports it with the detail to act on.
  Future<void> refreshAccountingStatus() async {
    final companyId = _selectedCompanyId;
    final token = ++_accountingToken;
    if (companyId == null) {
      _unassignedCostCenterCount = 0;
      notifyListeners();
      return;
    }
    int count = 0;
    try {
      count = (await _costCenterRepository.fetchUnassigned(companyId)).count;
    } catch (_) {
      count = 0;
    }
    if (token != _accountingToken) return;
    _unassignedCostCenterCount = count;
    notifyListeners();
  }

  /// Pull-to-refresh and "something changed on a run's page".
  Future<void> refresh() async {
    await Future.wait([
      fetchRuns(silent: true),
      fetchSummary(),
      refreshAccountingStatus(),
    ]);
  }

  Future<void> handleSearch(String query) async {
    _runs.search = query.trim();
    await _reload();
  }

  Future<void> clearSearch() => handleSearch('');

  // ── Pagination ────────────────────────────────────────────────────────────

  Future<void> goToPage(int page) =>
      _runs.goTo(page, _runsPage, notifyListeners);
  Future<void> changePageSize(int value) =>
      _runs.changePageSize(value, _runsPage, notifyListeners);

  // ── Create / delete ───────────────────────────────────────────────────────

  /// Answers the new run's id (`0` when the server did not name one), or
  /// `null` on a refusal. The list is ordered by newest, so the new run is on
  /// the first page.
  Future<int?> createRun(Map<String, dynamic> data) async {
    int? id;
    bool success = false;
    try {
      id = await _repository.createRun(data);
      success = true;
      CustomToast.showToast(
        'Payroll run created successfully',
        type: ToastType.success,
      );
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to create the payroll run',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    if (!success) return null;
    await _reload();
    return id ?? 0;
  }

  Future<bool> deleteRun(int id) async {
    bool success = false;
    try {
      await _repository.deleteRun(id);
      CustomToast.showToast(
        'Payroll run deleted successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to delete the payroll run',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    if (success) {
      // Deleting a page's only row would leave the page past the end.
      final emptiesPage = _runs.items.length == 1 && _runs.currentPage > 1;
      await Future.wait([
        fetchRuns(
          page: emptiesPage ? _runs.currentPage - 1 : _runs.currentPage,
        ),
        fetchSummary(),
      ]);
    }
    return success;
  }

  // ── History ───────────────────────────────────────────────────────────────

  DataUiStatus _historyByIdStatus = DataUiStatus.initial;
  String? _historyByIdError;
  AuditHistoryByIdResponse<PayrollRunHistoryByIdData>? _historyById;
  int? _lastHistoryByIdId;

  DataUiStatus get historyByIdStatus => _historyByIdStatus;
  String? get historyByIdError => _historyByIdError;
  AuditHistoryByIdResponse<PayrollRunHistoryByIdData>? get historyById =>
      _historyById;

  void clearHistoryById() {
    _historyByIdStatus = DataUiStatus.initial;
    _historyByIdError = null;
    _historyById = null;
    _lastHistoryByIdId = null;
  }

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
    } on ApiException catch (e) {
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError = e.message ?? 'Failed to load history';
    } catch (_) {
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError = _networkError;
    }
    notifyListeners();
  }

  // ── Export by pay period ──────────────────────────────────────────────────

  TaxExportFormat? _exportingFormat;

  /// The format being downloaded, while a download runs.
  TaxExportFormat? get exportingFormat => _exportingFormat;

  /// Downloads the pay period summary across the company's runs.
  Future<bool> exportPayPeriodSummary({
    required int payPeriodId,
    required bool systemGenerated,
    required TaxExportFormat format,
  }) async {
    final companyId = _selectedCompanyId;
    if (companyId == null || _exportingFormat != null) return false;
    _exportingFormat = format;
    notifyListeners();

    bool success = false;
    try {
      final result = await _repository.download(
        url: _repository.buildPayPeriodSummaryUrl(
          companyId: companyId,
          payPeriodId: payPeriodId,
          systemGenerated: systemGenerated,
          format: format,
        ),
        name: 'pay_period_summary_$payPeriodId',
        format: format,
      );
      CustomToast.showToast(
        'Saved ${result.fileName} to Downloads',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to export the pay period summary',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Failed to export the pay period summary',
        type: ToastType.error,
      );
    }
    _exportingFormat = null;
    notifyListeners();
    return success;
  }
}
