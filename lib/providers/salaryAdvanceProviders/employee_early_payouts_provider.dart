import '../../models/audit_history_models.dart';
import '../../models/salaryAdvance/employee_early_payout_models.dart';
import '../../repositories/salaryAdvanceRepositories/employee_early_payout_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import 'early_payout_employee_source.dart';
import 'early_payouts_provider_base.dart';

/// State for the Employee Early Payouts list screen. Permissions, the Company /
/// Payroll Run / Status filters, search, the paginated list and the create form's
/// payroll-run lookup come from [EarlyPayoutsProviderBase]; this adds the
/// Employee filter (scoped on the selected payroll run), creating a request on an
/// employee's behalf with its own run-scoped employee lookup, and the audit
/// history.
class EmployeeEarlyPayoutsProvider extends EarlyPayoutsProviderBase
    implements EarlyPayoutEmployeeSource {
  final EmployeeEarlyPayoutRepository _employeeRepository;

  EmployeeEarlyPayoutsProvider({
    required EmployeeEarlyPayoutRepository repository,
  }) : _employeeRepository = repository,
       super(
         repository: repository,
         permissionFeature: PermissionFeature.employeeEarlyPayouts,
         extraPermissionActions: const [
           PermissionAction.auditView,
           PermissionAction.auditViewModel,
         ],
       );

  bool get hasAuditViewPermission => hasPermission(PermissionAction.auditView);
  bool get hasAuditViewModelPermission =>
      hasPermission(PermissionAction.auditViewModel);

  // ── Filter: employee (scoped on the payroll run) ──────────────────────────

  String? _selectedEmployeeId;
  final PagedOptionList<EarlyPayoutEmployeeOptionModel> _filterEmployees =
      PagedOptionList();

  String? get selectedEmployeeId => _selectedEmployeeId;
  List<EarlyPayoutEmployeeOptionModel> get filterEmployees =>
      _filterEmployees.items;
  bool get filterEmployeesHasMore => _filterEmployees.hasMore;
  bool get filterEmployeesLoadingMore => _filterEmployees.isLoadingMore;

  /// The employee lookup needs a payroll run, so the filter stays disabled until
  /// one is selected.
  bool get canFilterByEmployee => selectedRunId != null;

  @override
  String? get employeeFilterId => _selectedEmployeeId;

  @override
  bool get hasActiveFilters =>
      super.hasActiveFilters || _selectedEmployeeId != null;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  @override
  int get activeFilterCount =>
      super.activeFilterCount + (_selectedEmployeeId != null ? 1 : 0);

  @override
  void clearRunScopedFilters() {
    _selectedEmployeeId = null;
    _filterEmployees.reset();
  }

  @override
  Future<void> loadRunScopedFilterOptions() async {
    final scope = _filterScope();
    if (scope == null) return;
    await _filterEmployees.search(
      '',
      _employeeFetcher(scope.$1, scope.$2),
      notifyListeners,
    );
  }

  /// (company id, payroll run id) of the filter, or null until both are set.
  (int, int)? _filterScope() {
    final companyId = selectedCompanyId;
    final runId = selectedRunId;
    if (companyId == null || runId == null) return null;
    return (companyId, runId);
  }

  PagedOptionFetcher<EarlyPayoutEmployeeOptionModel> _employeeFetcher(
    int companyId,
    int payrollRunId,
  ) {
    return (search, pageParams) async {
      try {
        return await _employeeRepository.fetchEmployees(
          companyId: companyId,
          payrollRunId: payrollRunId,
          search: search,
          pageParams: pageParams,
        );
      } catch (_) {
        // Option loading is non-fatal: the dropdown just keeps what it has.
        return null;
      }
    };
  }

  Future<void> selectEmployee(String? id) async {
    if (id == _selectedEmployeeId) return;
    _selectedEmployeeId = id;
    notifyListeners();
    await fetchRequests(page: 1);
  }

  Future<void> searchFilterEmployees(String query) async {
    final scope = _filterScope();
    if (scope == null) return;
    await _filterEmployees.search(
      query,
      _employeeFetcher(scope.$1, scope.$2),
      notifyListeners,
    );
  }

  Future<void> loadMoreFilterEmployees() async {
    final scope = _filterScope();
    if (scope == null) return;
    await _filterEmployees.loadMore(
      _employeeFetcher(scope.$1, scope.$2),
      notifyListeners,
    );
  }

  // ── Create form: employees of the form's own company + payroll run ────────

  final PagedOptionList<EarlyPayoutEmployeeOptionModel> _formEmployees =
      PagedOptionList();
  bool _formEmployeesLoading = false;

  @override
  List<EarlyPayoutEmployeeOptionModel> get formEmployees =>
      _formEmployees.items;
  @override
  bool get formEmployeesHasMore => _formEmployees.hasMore;
  @override
  bool get formEmployeesLoadingMore => _formEmployees.isLoadingMore;
  @override
  bool get formEmployeesLoading => _formEmployeesLoading;

  @override
  Future<void> loadFormEmployees({
    required int companyId,
    required int payrollRunId,
  }) async {
    _formEmployees.reset();
    _formEmployeesLoading = true;
    notifyListeners();
    try {
      await _formEmployees.search(
        '',
        _employeeFetcher(companyId, payrollRunId),
        notifyListeners,
      );
    } finally {
      _formEmployeesLoading = false;
      notifyListeners();
    }
  }

  @override
  Future<void> searchFormEmployees({
    required int companyId,
    required int payrollRunId,
    required String query,
  }) => _formEmployees.search(
    query,
    _employeeFetcher(companyId, payrollRunId),
    notifyListeners,
  );

  @override
  Future<void> loadMoreFormEmployees({
    required int companyId,
    required int payrollRunId,
  }) => _formEmployees.loadMore(
    _employeeFetcher(companyId, payrollRunId),
    notifyListeners,
  );

  @override
  void clearFormEmployees() {
    _formEmployees.reset();
    notifyListeners();
  }

  // ── Create ────────────────────────────────────────────────────────────────

  /// Creates a Draft request for [employeeId] and returns its id (null on
  /// failure). [companyId] is sent as the payload's `company_id`.
  Future<int?> createRequest({
    required int companyId,
    required String employeeId,
    required int payrollRunId,
    required String reason,
    String remarks = '',
  }) {
    return runCreate(
      () => _employeeRepository.createRequest(
        companyId: companyId,
        employeeId: employeeId,
        payrollRunId: payrollRunId,
        reason: reason,
        remarks: remarks,
      ),
    );
  }

  // ── Audit history by id ───────────────────────────────────────────────────

  DataUiStatus _historyStatus = DataUiStatus.initial;
  String? _historyError;
  AuditHistoryByIdResponse<EarlyPayoutHistoryByIdData>? _historyById;

  DataUiStatus get historyStatus => _historyStatus;
  String? get historyError => _historyError;
  AuditHistoryByIdResponse<EarlyPayoutHistoryByIdData>? get historyById =>
      _historyById;

  Future<void> fetchHistoryById({
    required int requestId,
    bool force = false,
  }) async {
    if (!force && _historyStatus == DataUiStatus.loading) return;
    _historyStatus = DataUiStatus.loading;
    _historyError = null;
    notifyListeners();
    try {
      final result = await _employeeRepository.fetchHistoryById(requestId);
      _historyById = result;
      _historyStatus = result.history.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (error) {
      _historyById = null;
      _historyStatus = DataUiStatus.error;
      _historyError = error.message ?? 'Failed to load early payout history';
    } catch (_) {
      _historyById = null;
      _historyStatus = DataUiStatus.error;
      _historyError =
          'Network error. Please check your connection and try again.';
    }
    notifyListeners();
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  // ── Back navigation ───────────────────────────────────────────────────────

  @override
  Map<String, Object?>? captureNavigationState() {
    return {
      ...?super.captureNavigationState(),
      'employee': _selectedEmployeeId,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    super.restoreNavigationState(state);
    _selectedEmployeeId = state['employee'] as String?;
    notifyListeners();
  }

  @override
  void resetDataAndState() {
    _formEmployees.reset();
    _formEmployeesLoading = false;
    _historyStatus = DataUiStatus.initial;
    _historyError = null;
    _historyById = null;
    super.resetDataAndState();
  }
}
