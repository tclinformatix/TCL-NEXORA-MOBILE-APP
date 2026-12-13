import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/payroll/tax_common_models.dart';
import '../../models/payroll/tax_summary_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/payrollRepositories/tax_summary_repository.dart';
import '../../services/download_manager.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/pagination_utils.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import '../permissions_provider.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

final DateFormat _apiDate = DateFormat('yyyy-MM-dd');

/// Tax Summary: the company's payroll runs with the tax each one took, and —
/// opened from a run, or from the fiscal-year filters — the summaries, the
/// employees taxed and one employee's calculation. Read-only apart from the
/// PDF / Excel exports.
class TaxSummaryProvider extends SafeChangeNotifier {
  final TaxSummaryRepository _repository;

  TaxSummaryProvider({required TaxSummaryRepository repository})
    : _repository = repository;

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  // ── Permissions ───────────────────────────────────────────────────────────

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  bool _hasViewPermission = false;
  bool _hasExportPermission = false;
  bool _hasExcelExportPermission = false;

  /// `loading` until the (forced) permission check has answered, so the screen
  /// shows a spinner instead of flashing the no-permission view.
  DataUiStatus get permissionStatus => _permissionStatus;
  bool get hasViewPermission => _hasViewPermission;

  /// PDF exports.
  bool get hasExportPermission => _hasExportPermission;

  /// Excel exports.
  bool get hasExcelExportPermission => _hasExcelExportPermission;
  bool get canExportAny => _hasExportPermission || _hasExcelExportPermission;

  bool canExport(TaxExportFormat format) => switch (format) {
    TaxExportFormat.pdf => _hasExportPermission,
    TaxExportFormat.excel => _hasExcelExportPermission,
  };

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();

    final permissionProvider = context.read<PermissionsProvider>();

    final results = await permissionProvider.bulkCheckPermissions(
      requests: [
        for (final action in const [
          PermissionAction.view,
          PermissionAction.export,
          PermissionAction.excelExport,
        ])
          PermissionCheckRequest(PermissionFeature.taxSummary, action),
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
        case PermissionAction.export:
          _hasExportPermission = result.allowed;
          break;
        case PermissionAction.excelExport:
          _hasExcelExportPermission = result.allowed;
          break;
      }
    }
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  // ── Statuses / errors ─────────────────────────────────────────────────────

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  DataUiStatus _listStatus = DataUiStatus.initial;
  String? _utilsError;
  String? _listError;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get listStatus => _listStatus;
  String? get utilsError => _utilsError;
  String? get listError => _listError;

  // ── Filters ───────────────────────────────────────────────────────────────

  List<TaxCompanyModel> _companies = const [];
  int? _selectedCompanyId;
  int? _selectedLocationId;
  DateTime? _fiscalStart;
  DateTime? _fiscalEnd;
  String? _searchQuery;

  /// The location filter: server-searched, 20 a page.
  final PagedOptionList<TaxScopeOption> locationOptions =
      PagedOptionList<TaxScopeOption>();

  List<TaxCompanyModel> get filterCompanies => _companies;
  int? get selectedCompanyId => _selectedCompanyId;
  int? get selectedLocationId => _selectedLocationId;
  DateTime? get fiscalStart => _fiscalStart;
  DateTime? get fiscalEnd => _fiscalEnd;

  TaxCompanyModel? get selectedCompany {
    final id = _selectedCompanyId;
    if (id == null) return null;
    for (final c in _companies) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// Both fiscal dates are set, which is what the fiscal-year summary and its
  /// export need.
  bool get hasFiscalRange => _fiscalStart != null && _fiscalEnd != null;

  /// Whether the list is narrowed by anything but the company.
  bool get hasActiveFilters =>
      _selectedLocationId != null ||
      _fiscalStart != null ||
      _fiscalEnd != null ||
      _searchQuery != null;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedLocationId != null ? 1 : 0) +
      (_fiscalStart != null ? 1 : 0) +
      (_fiscalEnd != null ? 1 : 0);

  // ── List data ─────────────────────────────────────────────────────────────

  List<TaxPayrollRunModel> _runs = const [];
  int? _currentPage;
  int? _totalPages;
  int _pageSize = PaginationUtils.defaultPageSize;

  /// Bumped per list request (and on reset): only the latest one may land, so
  /// a slow answer to an earlier filter can never overwrite a newer one.
  int _listToken = 0;

  List<TaxPayrollRunModel> get runs => _runs;
  int? get currentPage => _currentPage;
  int? get totalPages => _totalPages;
  int get pageSize => _pageSize;

  bool get canGoPrevious => _currentPage != null && _currentPage! > 1;
  bool get canGoNext =>
      _currentPage != null &&
      _totalPages != null &&
      _currentPage! < _totalPages!;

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

      if (_companies.isNotEmpty &&
          !_companies.any((c) => c.id == _selectedCompanyId)) {
        _selectedCompanyId = _companies.first.id;
      }

      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();

      if (_selectedCompanyId != null) {
        await Future.wait([fetchRuns(), loadLocationOptions()]);
      }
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

  PagedOptionFetcher<TaxScopeOption> _locationFetcher(int companyId) {
    return (search, pageParams) async {
      try {
        return await _repository.fetchLocationOptions(
          companyId: companyId,
          search: search,
          pageParams: pageParams,
        );
      } catch (_) {
        return null;
      }
    };
  }

  Future<void> loadLocationOptions() async {
    final companyId = _selectedCompanyId;
    locationOptions.reset();
    notifyListeners();
    if (companyId == null) return;

    final page = await _locationFetcher(companyId)(null, null);
    if (companyId != _selectedCompanyId) return;
    locationOptions.setPage(page);
    notifyListeners();
  }

  Future<void> searchLocations(String query) {
    final companyId = _selectedCompanyId;
    if (companyId == null) return Future.value();
    return locationOptions.search(
      query,
      _locationFetcher(companyId),
      notifyListeners,
    );
  }

  Future<void> loadMoreLocations() {
    final companyId = _selectedCompanyId;
    if (companyId == null) return Future.value();
    return locationOptions.loadMore(
      _locationFetcher(companyId),
      notifyListeners,
    );
  }

  /// A new company empties the location filter (it belongs to the old
  /// company); the fiscal dates and the search carry over.
  Future<void> selectCompany(int? id) async {
    if (id == _selectedCompanyId) return;

    _selectedCompanyId = id;
    _selectedLocationId = null;
    notifyListeners();

    if (id != null) {
      await Future.wait([fetchRuns(), loadLocationOptions()]);
    } else {
      _listToken++;
      _runs = const [];
      _listStatus = DataUiStatus.initial;
      locationOptions.reset();
      notifyListeners();
    }
  }

  Future<void> selectLocation(int? id) async {
    if (id == _selectedLocationId) return;
    _selectedLocationId = id;
    notifyListeners();
    await fetchRuns();
  }

  /// Sets the fiscal range (either end may be `null`). Both ends are plain
  /// dates; the list keeps runs whose fiscal year lies inside the range.
  Future<void> setFiscalRange({DateTime? start, DateTime? end}) async {
    if (start == _fiscalStart && end == _fiscalEnd) return;
    _fiscalStart = start;
    _fiscalEnd = end;
    notifyListeners();
    await fetchRuns();
  }

  /// Clears every filter and the search, back to the first company.
  Future<void> resetFilters() async {
    _selectedLocationId = null;
    _fiscalStart = null;
    _fiscalEnd = null;
    _searchQuery = null;
    _selectedCompanyId = _companies.firstOrNull?.id;
    notifyListeners();

    if (_selectedCompanyId != null) {
      await Future.wait([fetchRuns(), loadLocationOptions()]);
    }
  }

  // ── Search ────────────────────────────────────────────────────────────────

  Future<void> handleSearch(String query) async {
    final next = query.isEmpty ? null : query;
    if (next == _searchQuery) return;
    _searchQuery = next;
    await fetchRuns();
  }

  Future<void> clearSearch() => handleSearch('');

  // ── Pagination ────────────────────────────────────────────────────────────

  Future<void> goToFirstPage() async {
    if (_currentPage == 1) return;
    await fetchRuns(page: 1);
  }

  Future<void> goToPreviousPage() async {
    if (!canGoPrevious) return;
    await fetchRuns(page: _currentPage! - 1);
  }

  Future<void> goToNextPage() async {
    if (!canGoNext) return;
    await fetchRuns(page: _currentPage! + 1);
  }

  Future<void> goToLastPage() async {
    if (_currentPage == _totalPages) return;
    await fetchRuns(page: _totalPages);
  }

  Future<void> jumpToPage(int page) async {
    if (_totalPages == null || page < 1 || page > (_totalPages ?? 1)) return;
    await fetchRuns(page: page);
  }

  Future<void> changePageSize(int pageSize) async {
    if (_pageSize == pageSize) return;
    _pageSize = pageSize;
    notifyListeners();
    await fetchRuns(page: 1);
  }

  // ── List ──────────────────────────────────────────────────────────────────

  Future<void> fetchRuns({int? page}) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;

    final token = ++_listToken;
    _listStatus = DataUiStatus.loading;
    _listError = null;
    notifyListeners();

    try {
      final response = await _repository.fetchPayrollRuns(
        companyId: companyId,
        locationId: _selectedLocationId,
        fiscalStart: _fiscalStart == null
            ? null
            : _apiDate.format(_fiscalStart!),
        fiscalEnd: _fiscalEnd == null ? null : _apiDate.format(_fiscalEnd!),
        search: _searchQuery,
        page: page,
        pageSize: _pageSize,
      );
      if (token != _listToken) return;
      _runs = response.results;
      _currentPage = response.currentPage;
      _totalPages = response.totalPages;
      _listStatus = response.results.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      if (token != _listToken) return;
      _listStatus = DataUiStatus.error;
      _listError = e.message ?? 'Failed to load payroll runs';
      notifyListeners();
    } catch (_) {
      if (token != _listToken) return;
      _listStatus = DataUiStatus.error;
      _listError = _networkError;
      notifyListeners();
    }
  }

  // ── Report slices ─────────────────────────────────────────────────────────
  //
  // Each report sheet reads one slice. They are separate so the employee
  // calculation can open on top of the employee list without disturbing it.
  // A request that lands after its slice was cleared or asked again is dropped.

  DataUiStatus _runSummaryStatus = DataUiStatus.initial;
  String? _runSummaryError;
  TaxPayrollRunSummary? _runSummary;
  int _runSummaryToken = 0;

  DataUiStatus get runSummaryStatus => _runSummaryStatus;
  String? get runSummaryError => _runSummaryError;
  TaxPayrollRunSummary? get runSummary => _runSummary;

  Future<void> fetchRunSummary(int runId) async {
    final token = ++_runSummaryToken;
    _runSummary = null;
    _runSummaryStatus = DataUiStatus.loading;
    _runSummaryError = null;
    notifyListeners();
    try {
      final result = await _repository.fetchPayrollRunSummary(runId);
      if (token != _runSummaryToken) return;
      _runSummary = result;
      _runSummaryStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (token != _runSummaryToken) return;
      _runSummaryStatus = DataUiStatus.error;
      _runSummaryError = e.message ?? 'Failed to load the payroll run summary';
    } catch (_) {
      if (token != _runSummaryToken) return;
      _runSummaryStatus = DataUiStatus.error;
      _runSummaryError = _networkError;
    }
    notifyListeners();
  }

  DataUiStatus _employeesStatus = DataUiStatus.initial;
  String? _employeesError;
  TaxEmployeesWithTax? _employees;
  int _employeesToken = 0;

  DataUiStatus get employeesStatus => _employeesStatus;
  String? get employeesError => _employeesError;
  TaxEmployeesWithTax? get employeesWithTax => _employees;

  Future<void> fetchEmployeesWithTax(int runId) async {
    final token = ++_employeesToken;
    _employees = null;
    _employeesStatus = DataUiStatus.loading;
    _employeesError = null;
    notifyListeners();
    try {
      final result = await _repository.fetchEmployeesWithTax(runId);
      if (token != _employeesToken) return;
      _employees = result;
      _employeesStatus = result.employees.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (token != _employeesToken) return;
      _employeesStatus = DataUiStatus.error;
      _employeesError = e.message ?? 'Failed to load the employees with tax';
    } catch (_) {
      if (token != _employeesToken) return;
      _employeesStatus = DataUiStatus.error;
      _employeesError = _networkError;
    }
    notifyListeners();
  }

  DataUiStatus _employeeDetailsStatus = DataUiStatus.initial;
  String? _employeeDetailsError;
  TaxEmployeeDetails? _employeeDetails;
  int _employeeDetailsToken = 0;

  DataUiStatus get employeeDetailsStatus => _employeeDetailsStatus;
  String? get employeeDetailsError => _employeeDetailsError;
  TaxEmployeeDetails? get employeeDetails => _employeeDetails;

  Future<void> fetchEmployeeDetails({
    required int runId,
    required String employeeId,
  }) async {
    final token = ++_employeeDetailsToken;
    _employeeDetails = null;
    _employeeDetailsStatus = DataUiStatus.loading;
    _employeeDetailsError = null;
    notifyListeners();
    try {
      final result = await _repository.fetchEmployeeTaxDetails(
        runId: runId,
        employeeId: employeeId,
      );
      if (token != _employeeDetailsToken) return;
      _employeeDetails = result;
      _employeeDetailsStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (token != _employeeDetailsToken) return;
      _employeeDetailsStatus = DataUiStatus.error;
      _employeeDetailsError =
          e.message ?? 'Failed to load the employee tax details';
    } catch (_) {
      if (token != _employeeDetailsToken) return;
      _employeeDetailsStatus = DataUiStatus.error;
      _employeeDetailsError = _networkError;
    }
    notifyListeners();
  }

  DataUiStatus _fiscalStatus = DataUiStatus.initial;
  String? _fiscalError;
  TaxFiscalYearSummary? _fiscalSummary;
  int _fiscalToken = 0;

  DataUiStatus get fiscalStatus => _fiscalStatus;
  String? get fiscalError => _fiscalError;
  TaxFiscalYearSummary? get fiscalSummary => _fiscalSummary;

  /// The summary for the filters' fiscal range. Needs a company and both dates.
  Future<void> fetchFiscalSummary() async {
    final companyId = _selectedCompanyId;
    final start = _fiscalStart;
    final end = _fiscalEnd;
    if (companyId == null || start == null || end == null) return;

    final token = ++_fiscalToken;
    _fiscalSummary = null;
    _fiscalStatus = DataUiStatus.loading;
    _fiscalError = null;
    notifyListeners();
    try {
      final result = await _repository.fetchFiscalYearSummary(
        companyId: companyId,
        fiscalStart: _apiDate.format(start),
        fiscalEnd: _apiDate.format(end),
      );
      if (token != _fiscalToken) return;
      _fiscalSummary = result;
      _fiscalStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (token != _fiscalToken) return;
      _fiscalStatus = DataUiStatus.error;
      _fiscalError = e.message ?? 'Failed to load the fiscal year summary';
    } catch (_) {
      if (token != _fiscalToken) return;
      _fiscalStatus = DataUiStatus.error;
      _fiscalError = _networkError;
    }
    notifyListeners();
  }

  // ── Exports ───────────────────────────────────────────────────────────────

  String? _exportingKey;

  /// Identifies the export in flight (`null` when none is), so a button can show
  /// its own spinner. See [fiscalExportKey], [runExportKey], [employeeExportKey].
  String? get exportingKey => _exportingKey;
  bool get isExporting => _exportingKey != null;

  static String fiscalExportKey(TaxExportFormat format) =>
      'fiscal-${format.param}';

  static String runExportKey(
    TaxExportFormat format, {
    required bool withEmployees,
  }) => 'run-${format.param}-${withEmployees ? 'employees' : 'summary'}';

  static String employeeExportKey(TaxExportFormat format) =>
      'employee-${format.param}';

  Future<DownloadResult?> _export(
    String key,
    String successMessage,
    String url,
    String name,
    TaxExportFormat format,
  ) async {
    if (_exportingKey != null) return null;
    if (!canExport(format)) {
      CustomToast.showToast(
        "You don't have permission to export ${format == TaxExportFormat.pdf ? 'PDF' : 'Excel'} reports",
        type: ToastType.warning,
      );
      return null;
    }

    _exportingKey = key;
    notifyListeners();
    try {
      final result = await _repository.download(
        url: url,
        name: name,
        format: format,
      );
      CustomToast.showToast(successMessage, type: ToastType.success);
      return result;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to download the tax report',
        type: ToastType.error,
      );
      return null;
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
      return null;
    } finally {
      _exportingKey = null;
      notifyListeners();
    }
  }

  Future<DownloadResult?> exportFiscalSummary(TaxExportFormat format) async {
    final companyId = _selectedCompanyId;
    final start = _fiscalStart;
    final end = _fiscalEnd;
    if (companyId == null || start == null || end == null) return null;

    return _export(
      fiscalExportKey(format),
      'Fiscal year tax summary downloaded',
      _repository.buildFiscalYearExportUrl(
        companyId: companyId,
        fiscalStart: _apiDate.format(start),
        fiscalEnd: _apiDate.format(end),
        format: format,
      ),
      'tax_fiscal_year_summary',
      format,
    );
  }

  /// [withEmployees] gives one row per taxed employee instead of the run's
  /// single total row.
  Future<DownloadResult?> exportRunSummary({
    required int runId,
    required TaxExportFormat format,
    bool withEmployees = false,
  }) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return null;

    return _export(
      runExportKey(format, withEmployees: withEmployees),
      'Payroll run tax summary downloaded',
      _repository.buildPayrollRunExportUrl(
        companyId: companyId,
        runId: runId,
        format: format,
        includeEmployees: withEmployees,
      ),
      'tax_payroll_run_$runId',
      format,
    );
  }

  Future<DownloadResult?> exportEmployeeDetails({
    required int runId,
    required String employeeId,
    required TaxExportFormat format,
  }) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return null;

    return _export(
      employeeExportKey(format),
      'Employee tax details downloaded',
      _repository.buildEmployeeExportUrl(
        companyId: companyId,
        runId: runId,
        employeeId: employeeId,
        format: format,
      ),
      'tax_employee_${employeeId}_run_$runId',
      format,
    );
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetDataAndState() {
    _listToken++;
    _runSummaryToken++;
    _employeesToken++;
    _employeeDetailsToken++;
    _fiscalToken++;

    _permissionStatus = DataUiStatus.initial;
    _utilsStatus = DataUiStatus.initial;
    _listStatus = DataUiStatus.initial;
    _utilsError = null;
    _listError = null;

    _companies = const [];
    _selectedCompanyId = null;
    _selectedLocationId = null;
    _fiscalStart = null;
    _fiscalEnd = null;
    _searchQuery = null;
    locationOptions.reset();

    _runs = const [];
    _currentPage = null;
    _totalPages = null;

    _runSummaryStatus = DataUiStatus.initial;
    _runSummaryError = null;
    _runSummary = null;
    _employeesStatus = DataUiStatus.initial;
    _employeesError = null;
    _employees = null;
    _employeeDetailsStatus = DataUiStatus.initial;
    _employeeDetailsError = null;
    _employeeDetails = null;
    _fiscalStatus = DataUiStatus.initial;
    _fiscalError = null;
    _fiscalSummary = null;
    _exportingKey = null;

    _hasViewPermission = false;
    _hasExportPermission = false;
    _hasExcelExportPermission = false;

    notifyListeners();
  }
}
