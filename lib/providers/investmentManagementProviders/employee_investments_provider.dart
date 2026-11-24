import '../../models/audit_history_models.dart';
import '../../models/investmentManagement/investment_models.dart';
import '../../repositories/investmentManagementRepositories/employee_investment_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import 'investment_employee_source.dart';
import 'investments_provider_base.dart';

/// State for the Employee Investment Management list screen. Permissions, the
/// Investment Type / Fiscal Year / Status filters, search and the paginated list
/// come from [InvestmentsProviderBase]; this adds the Company and Employee
/// filters (the employee lookup is scoped on the company), creating a
/// declaration on an employee's behalf with its own company-scoped employee
/// lookup, and the audit history.
class EmployeeInvestmentsProvider extends InvestmentsProviderBase
    implements InvestmentEmployeeSource {
  final EmployeeInvestmentRepository _employeeRepository;

  EmployeeInvestmentsProvider({
    required EmployeeInvestmentRepository repository,
  }) : _employeeRepository = repository,
       super(
         repository: repository,
         permissionFeature: PermissionFeature.employeeInvestmentManagement,
         extraPermissionActions: const [
           PermissionAction.auditView,
           PermissionAction.auditViewModel,
         ],
       );

  bool get hasAuditViewPermission => hasPermission(PermissionAction.auditView);
  bool get hasAuditViewModelPermission =>
      hasPermission(PermissionAction.auditViewModel);

  // ── Filters: company + employee (scoped on the company) ───────────────────

  int? _selectedCompanyId;
  String? _selectedEmployeeId;
  final PagedOptionList<InvestmentEmployeeOptionModel> _filterEmployees =
      PagedOptionList();

  int? get selectedCompanyId => _selectedCompanyId;
  String? get selectedEmployeeId => _selectedEmployeeId;
  List<InvestmentEmployeeOptionModel> get filterEmployees =>
      _filterEmployees.items;
  bool get filterEmployeesHasMore => _filterEmployees.hasMore;
  bool get filterEmployeesLoadingMore => _filterEmployees.isLoadingMore;

  InvestmentCompanyModel? get selectedCompany {
    for (final company in companies) {
      if (company.id == _selectedCompanyId) return company;
    }
    return null;
  }

  @override
  int? get companyFilterId => _selectedCompanyId;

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

  /// The company-filter convention: auto-select the first company.
  @override
  void onStaticUtilsLoaded() {
    if (_selectedCompanyId == null && companies.isNotEmpty) {
      _selectedCompanyId = companies.first.id;
    }
  }

  @override
  Future<void> loadScopeFilterOptions() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    await _filterEmployees.search(
      '',
      _employeeFetcher(companyId),
      notifyListeners,
    );
  }

  /// Back to the first company with no employee picked.
  @override
  void clearScopeFilters() {
    _selectedEmployeeId = null;
    _filterEmployees.reset();
    _selectedCompanyId = companies.isEmpty ? null : companies.first.id;
  }

  PagedOptionFetcher<InvestmentEmployeeOptionModel> _employeeFetcher(
    int companyId,
  ) {
    return (search, pageParams) async {
      try {
        return await _employeeRepository.fetchEmployees(
          companyId: companyId,
          search: search,
          pageParams: pageParams,
        );
      } catch (_) {
        // Option loading is non-fatal: the dropdown just keeps what it has.
        return null;
      }
    };
  }

  Future<void> selectCompany(int? id) async {
    if (id == _selectedCompanyId) return;
    _selectedCompanyId = id;
    _selectedEmployeeId = null;
    _filterEmployees.reset();
    notifyListeners();
    await Future.wait([loadScopeFilterOptions(), fetchInvestments(page: 1)]);
  }

  Future<void> selectEmployee(String? id) async {
    if (id == _selectedEmployeeId) return;
    _selectedEmployeeId = id;
    notifyListeners();
    await fetchInvestments(page: 1);
  }

  Future<void> searchFilterEmployees(String query) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    await _filterEmployees.search(
      query,
      _employeeFetcher(companyId),
      notifyListeners,
    );
  }

  Future<void> loadMoreFilterEmployees() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    await _filterEmployees.loadMore(
      _employeeFetcher(companyId),
      notifyListeners,
    );
  }

  // ── Create form: employees of the form's own company ──────────────────────

  final PagedOptionList<InvestmentEmployeeOptionModel> _formEmployees =
      PagedOptionList();
  bool _formEmployeesLoading = false;

  @override
  List<InvestmentEmployeeOptionModel> get formEmployees => _formEmployees.items;
  @override
  bool get formEmployeesHasMore => _formEmployees.hasMore;
  @override
  bool get formEmployeesLoadingMore => _formEmployees.isLoadingMore;
  @override
  bool get formEmployeesLoading => _formEmployeesLoading;

  @override
  Future<void> loadFormEmployees({required int companyId}) async {
    _formEmployees.reset();
    _formEmployeesLoading = true;
    notifyListeners();
    try {
      await _formEmployees.search(
        '',
        _employeeFetcher(companyId),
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
    required String query,
  }) => _formEmployees.search(
    query,
    _employeeFetcher(companyId),
    notifyListeners,
  );

  @override
  Future<void> loadMoreFormEmployees({required int companyId}) =>
      _formEmployees.loadMore(_employeeFetcher(companyId), notifyListeners);

  @override
  void clearFormEmployees() {
    _formEmployees.reset();
    notifyListeners();
  }

  // ── Create ────────────────────────────────────────────────────────────────

  /// Creates a Draft declaration for `data.employeeId` and returns its id (null
  /// on failure). The company never goes into the payload.
  Future<int?> createInvestment(InvestmentFormData data) {
    return runCreate(() => _employeeRepository.createInvestment(data));
  }

  // ── Audit history by id ───────────────────────────────────────────────────

  DataUiStatus _historyStatus = DataUiStatus.initial;
  String? _historyError;
  AuditHistoryByIdResponse<InvestmentHistoryByIdData>? _historyById;

  DataUiStatus get historyStatus => _historyStatus;
  String? get historyError => _historyError;
  AuditHistoryByIdResponse<InvestmentHistoryByIdData>? get historyById =>
      _historyById;

  Future<void> fetchHistoryById({
    required int investmentId,
    bool force = false,
  }) async {
    if (!force && _historyStatus == DataUiStatus.loading) return;
    _historyStatus = DataUiStatus.loading;
    _historyError = null;
    notifyListeners();
    try {
      final result = await _employeeRepository.fetchHistoryById(investmentId);
      _historyById = result;
      _historyStatus = result.history.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (error) {
      _historyById = null;
      _historyStatus = DataUiStatus.error;
      _historyError = error.message ?? 'Failed to load investment history';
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
      'company': _selectedCompanyId,
      'employee': _selectedEmployeeId,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    super.restoreNavigationState(state);
    _selectedCompanyId = state['company'] as int?;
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
