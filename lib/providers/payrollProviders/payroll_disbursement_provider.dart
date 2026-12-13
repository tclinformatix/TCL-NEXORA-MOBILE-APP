import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/payroll/payroll_disbursement_models.dart';
import '../../models/permission_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/payrollRepositories/payroll_disbursement_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../authProviders/auth_provider.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import '../permissions_provider.dart';
import 'payroll_paged_list.dart';
import '../../routes/navigation_restorable.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The two features that open this page. `payroll-disbursement` is its own;
/// `payroll-run-management` is where paying lived before the page existed, and
/// the server accepts either, so nobody who could pay a run has lost the
/// ability. Holding and releasing a salary belong to the new feature alone.
const List<String> payrollDisbursementFeatures = [
  PermissionFeature.payrollDisbursement,
  PermissionFeature.payrollRunManagement,
];

/// What the signed-in user may do with salary disbursement, across both
/// features. Shared by the queue and a run's page, which check the same set.
class PayrollDisbursementPermissions {
  bool view = false;
  bool markAsPay = false;
  bool hold = false;
  bool releaseHold = false;

  /// Raising a bank advice from the pay form: `create` on `bank-advice` or on
  /// `payroll-run-management` (what the server's `generate` accepts).
  bool adviceCreate = false;

  /// Checks every action in one request and records the answers.
  Future<void> check(BuildContext context, {bool forceRefresh = false}) async {
    final permissions = context.read<PermissionsProvider>();
    final userId =
        permissions.loadedUserId ??
        context.read<AuthProvider>().currentUser!.username;

    final results = await permissions.bulkCheckPermissions(
      requests: [
        for (final feature in payrollDisbursementFeatures) ...[
          PermissionCheckRequest(feature, PermissionAction.view),
          PermissionCheckRequest(feature, PermissionAction.markAsPay),
        ],
        PermissionCheckRequest(
          PermissionFeature.payrollDisbursement,
          PermissionAction.hold,
        ),
        PermissionCheckRequest(
          PermissionFeature.payrollDisbursement,
          PermissionAction.releaseHold,
        ),
        PermissionCheckRequest(
          PermissionFeature.bankAdvice,
          PermissionAction.create,
        ),
        PermissionCheckRequest(
          PermissionFeature.payrollRunManagement,
          PermissionAction.create,
        ),
      ],
      userId: userId,
      forceRefresh: forceRefresh,
    );

    view = markAsPay = hold = releaseHold = adviceCreate = false;
    for (final result in results) {
      if (!result.allowed) continue;
      if (result.action == PermissionAction.create) {
        adviceCreate = true;
        continue;
      }
      switch (result.action) {
        case PermissionAction.view:
          view = true;
        case PermissionAction.markAsPay:
          markAsPay = true;
        case PermissionAction.hold:
          hold = true;
        case PermissionAction.releaseHold:
          releaseHold = true;
      }
    }
  }
}

/// The Payroll Disbursement queue: approved runs that still have somebody to
/// pay, filtered by company / location / pay period, with the KPI totals for
/// the same filters.
class PayrollDisbursementProvider extends SafeChangeNotifier
    implements NavigationRestorable {
  final PayrollDisbursementRepository _repository;

  PayrollDisbursementProvider({
    required PayrollDisbursementRepository repository,
    PayrollDisbursementPermissions? permissions,
  }) : _repository = repository,
       _permissions = permissions ?? PayrollDisbursementPermissions();

  // ── Permissions ───────────────────────────────────────────────────────────

  final PayrollDisbursementPermissions _permissions;
  DataUiStatus _permissionStatus = DataUiStatus.initial;

  bool get hasViewPermission => _permissions.view;
  bool get hasMarkAsPayPermission => _permissions.markAsPay;
  bool get hasReleaseHoldPermission => _permissions.releaseHold;
  DataUiStatus get permissionStatus => _permissionStatus;

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();
    await _permissions.check(context, forceRefresh: forceRefresh);
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  // ── Statuses ──────────────────────────────────────────────────────────────

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  String? _utilsError;
  DataUiStatus _summaryStatus = DataUiStatus.initial;
  String? _summaryError;
  PayrollDisbursementSummary? _summary;
  int _summaryToken = 0;

  DataUiStatus get utilsStatus => _utilsStatus;
  String? get utilsError => _utilsError;
  DataUiStatus get summaryStatus => _summaryStatus;
  String? get summaryError => _summaryError;
  PayrollDisbursementSummary? get summary => _summary;

  // ── Filters ───────────────────────────────────────────────────────────────

  List<PayrollDisbursementCompany> _companies = const [];
  int? _selectedCompanyId;
  int? _selectedLocationId;
  int? _selectedPayPeriodId;

  final PagedOptionList<PayrollDisbursementLocation> _locations =
      PagedOptionList();
  final PagedOptionList<PayrollDisbursementPayPeriod> _payPeriods =
      PagedOptionList();

  List<PayrollDisbursementCompany> get filterCompanies => _companies;
  int? get selectedCompanyId => _selectedCompanyId;
  int? get selectedLocationId => _selectedLocationId;
  int? get selectedPayPeriodId => _selectedPayPeriodId;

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

  /// How many filters narrow the queue beyond the company.
  int get activeFilterCount =>
      (_selectedLocationId != null ? 1 : 0) +
      (_selectedPayPeriodId != null ? 1 : 0);

  // ── The queue ─────────────────────────────────────────────────────────────

  final PayrollPagedList<PayrollDisbursementRun> _runs = PayrollPagedList();

  DataUiStatus get listStatus => _runs.status;
  String? get listError => _runs.error;
  List<PayrollDisbursementRun> get runs => _runs.items;
  int get currentPage => _runs.currentPage;
  int get totalPages => _runs.totalPages;
  int get totalRuns => _runs.count;
  int get pageSize => _runs.pageSize;
  String get searchQuery => _runs.search;
  bool get canGoPrevious => _runs.canGoPrevious;
  bool get canGoNext => _runs.canGoNext;
  // ── Back navigation ───────────────────────────────────────────────────────

  @override
  Map<String, Object?>? captureNavigationState() {
    return {
      'company': _selectedCompanyId,
      'location': _selectedLocationId,
      'payPeriod': _selectedPayPeriodId,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as int?;
    _selectedLocationId = state['location'] as int?;
    _selectedPayPeriodId = state['payPeriod'] as int?;
    notifyListeners();
  }

  void resetDataAndState() {
    _permissions
      ..view = false
      ..markAsPay = false
      ..hold = false
      ..releaseHold = false;
    _permissionStatus = DataUiStatus.initial;
    _utilsStatus = DataUiStatus.initial;
    _utilsError = null;
    _summaryStatus = DataUiStatus.initial;
    _summaryError = null;
    _summary = null;
    _summaryToken++;
    _companies = const [];
    _selectedCompanyId = null;
    _selectedLocationId = null;
    _selectedPayPeriodId = null;
    _locations.reset();
    _payPeriods.reset();
    _runs.reset();
    notifyListeners();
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
      final utils = await _repository.fetchStaticUtils();
      _companies = utils.companies;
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

  /// Locations and pay periods in one request (§5), then the queue and totals.
  Future<void> _loadCompanyScopedData() async {
    await _fetchScopedOptions();
    await Future.wait([fetchRuns(page: 1), fetchSummary()]);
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

  Future<void> selectCompany(int? id) async {
    if (id == null || id == _selectedCompanyId) return;
    _selectedCompanyId = id;
    _selectedLocationId = null;
    _selectedPayPeriodId = null;
    _runs.search = '';
    notifyListeners();
    await _loadCompanyScopedData();
  }

  Future<void> selectLocation(int? id) async {
    _selectedLocationId = id;
    notifyListeners();
    await Future.wait([fetchRuns(page: 1), fetchSummary()]);
  }

  Future<void> selectPayPeriod(int? id) async {
    _selectedPayPeriodId = id;
    notifyListeners();
    await Future.wait([fetchRuns(page: 1), fetchSummary()]);
  }

  Future<void> resetFilters() async {
    _selectedLocationId = null;
    _selectedPayPeriodId = null;
    _runs.search = '';
    _selectedCompanyId = _companies.firstOrNull?.id;
    notifyListeners();
    if (_selectedCompanyId != null) await _loadCompanyScopedData();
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

  // ── Queue + totals ────────────────────────────────────────────────────────

  Future<PayrollPagedResult<PayrollDisbursementRun>> _runsPage(
    int page,
    int pageSize,
    String search,
  ) async {
    final result = await _repository.fetchRuns(
      companyId: _selectedCompanyId!,
      locationId: _selectedLocationId,
      payPeriodId: _selectedPayPeriodId,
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

  /// KPI totals for the same filters. A failure leaves the sheet's tiles
  /// empty rather than failing the queue.
  Future<void> fetchSummary() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    final token = ++_summaryToken;
    _summaryStatus = DataUiStatus.loading;
    _summaryError = null;
    notifyListeners();
    try {
      final summary = await _repository.fetchSummary(
        companyId: companyId,
        locationId: _selectedLocationId,
        payPeriodId: _selectedPayPeriodId,
        search: _runs.search,
      );
      if (token != _summaryToken) return;
      _summary = summary;
      _summaryStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (token != _summaryToken) return;
      _summaryStatus = DataUiStatus.error;
      _summaryError = e.message ?? 'Failed to load the totals';
    } catch (_) {
      if (token != _summaryToken) return;
      _summaryStatus = DataUiStatus.error;
      _summaryError =
          'Network error. Please check your connection and try again.';
    }
    notifyListeners();
  }

  /// Pull-to-refresh and "something changed on a run's page".
  Future<void> refresh() async {
    await Future.wait([fetchRuns(silent: true), fetchSummary()]);
  }

  Future<void> handleSearch(String query) async {
    _runs.search = query.trim();
    await Future.wait([fetchRuns(page: 1), fetchSummary()]);
  }

  Future<void> clearSearch() => handleSearch('');

  // ── Pagination ────────────────────────────────────────────────────────────

  Future<void> goToPage(int page) =>
      _runs.goTo(page, _runsPage, notifyListeners);
  Future<void> goToNextPage() => goToPage(currentPage + 1);
  Future<void> goToPreviousPage() => goToPage(currentPage - 1);
  Future<void> goToFirstPage() => goToPage(1);
  Future<void> goToLastPage() => goToPage(totalPages);
  Future<void> changePageSize(int value) =>
      _runs.changePageSize(value, _runsPage, notifyListeners);
}
