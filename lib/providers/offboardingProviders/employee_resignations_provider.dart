import '../../models/audit_history_models.dart';
import '../../models/offboarding/offboarding_common_models.dart';
import '../../models/offboarding/resignation_models.dart';
import '../../repositories/offboardingRepositories/employee_resignation_repository.dart';
import '../../utils/permission_registry.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import 'offboarding_history_mixin.dart';
import 'resignations_provider_base.dart';

/// State for the Employee Resignation Management list screen. Permissions, the
/// Status / Reason filters, search and the paginated list come from
/// [ResignationsProviderBase]; this adds the Company, Employee and Notice Period
/// Type filters (the employee and policy lookups are scoped on the company),
/// creating a resignation on an employee's behalf, and the audit history.
class EmployeeResignationsProvider extends ResignationsProviderBase
    with OffboardingHistoryMixin {
  final EmployeeResignationRepository _employeeRepository;

  EmployeeResignationsProvider({
    required EmployeeResignationRepository repository,
  }) : _employeeRepository = repository,
       super(
         repository: repository,
         permissionFeature: PermissionFeature.employeeResignationManagement,
         extraPermissionActions: const [
           PermissionAction.auditView,
           PermissionAction.auditViewModel,
         ],
       );

  bool get hasAuditViewPermission => hasPermission(PermissionAction.auditView);
  bool get hasAuditViewModelPermission =>
      hasPermission(PermissionAction.auditViewModel);

  // ── Filters: company + employee + notice policy (scoped on the company) ───

  int? _selectedCompanyId;
  String? _selectedEmployeeId;
  int? _selectedPolicyId;
  final PagedOptionList<OffboardingEmployeeOption> _filterEmployees =
      PagedOptionList();
  final PagedOptionList<OffboardingNoticePolicyOption> _filterPolicies =
      PagedOptionList();

  int? get selectedCompanyId => _selectedCompanyId;
  String? get selectedEmployeeId => _selectedEmployeeId;
  int? get selectedPolicyId => _selectedPolicyId;

  List<OffboardingEmployeeOption> get filterEmployees => _filterEmployees.items;
  bool get filterEmployeesHasMore => _filterEmployees.hasMore;
  bool get filterEmployeesLoadingMore => _filterEmployees.isLoadingMore;

  List<OffboardingNoticePolicyOption> get filterPolicies =>
      _filterPolicies.items;
  bool get filterPoliciesHasMore => _filterPolicies.hasMore;
  bool get filterPoliciesLoadingMore => _filterPolicies.isLoadingMore;

  OffboardingCompanyModel? get selectedCompany {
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
  int? get noticePeriodFilterId => _selectedPolicyId;

  @override
  bool get hasActiveFilters =>
      super.hasActiveFilters ||
      _selectedEmployeeId != null ||
      _selectedPolicyId != null;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  @override
  int get activeFilterCount =>
      super.activeFilterCount +
      (_selectedEmployeeId != null ? 1 : 0) +
      (_selectedPolicyId != null ? 1 : 0);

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
    await Future.wait([
      _filterEmployees.search('', _employeeFetcher(companyId), notifyListeners),
      _filterPolicies.search('', _policyFetcher(companyId), notifyListeners),
    ]);
  }

  /// Back to the first company with no employee or policy picked.
  @override
  void clearScopeFilters() {
    _selectedEmployeeId = null;
    _selectedPolicyId = null;
    _filterEmployees.reset();
    _filterPolicies.reset();
    _selectedCompanyId = companies.isEmpty ? null : companies.first.id;
  }

  PagedOptionFetcher<OffboardingEmployeeOption> _employeeFetcher(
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

  PagedOptionFetcher<OffboardingNoticePolicyOption> _policyFetcher(
    int companyId,
  ) {
    return (search, pageParams) async {
      try {
        return await _employeeRepository.fetchPolicies(
          companyId: companyId,
          search: search,
          pageParams: pageParams,
        );
      } catch (_) {
        return null;
      }
    };
  }

  Future<void> selectCompany(int? id) async {
    if (id == _selectedCompanyId) return;
    _selectedCompanyId = id;
    _selectedEmployeeId = null;
    _selectedPolicyId = null;
    _filterEmployees.reset();
    _filterPolicies.reset();
    notifyListeners();
    await Future.wait([loadScopeFilterOptions(), fetchResignations(page: 1)]);
  }

  Future<void> selectEmployee(String? id) async {
    if (id == _selectedEmployeeId) return;
    _selectedEmployeeId = id;
    notifyListeners();
    await fetchResignations(page: 1);
  }

  Future<void> selectPolicy(int? id) async {
    if (id == _selectedPolicyId) return;
    _selectedPolicyId = id;
    notifyListeners();
    await fetchResignations(page: 1);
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

  Future<void> searchFilterPolicies(String query) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    await _filterPolicies.search(
      query,
      _policyFetcher(companyId),
      notifyListeners,
    );
  }

  Future<void> loadMoreFilterPolicies() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    await _filterPolicies.loadMore(_policyFetcher(companyId), notifyListeners);
  }

  // ── Create ────────────────────────────────────────────────────────────────

  /// Creates a Draft resignation for `data.employeeId` and returns its id (null
  /// on failure). The company never goes into the payload.
  Future<int?> createResignation(ResignationFormData data) {
    return runCreate(() => _employeeRepository.createResignation(data));
  }

  // ── Audit history by id ───────────────────────────────────────────────────

  @override
  Future<AuditHistoryByIdResponse<OffboardingHistoryByIdData>>
  requestHistoryById(int id) => _employeeRepository.fetchHistoryById(id);

  // ── Reset ─────────────────────────────────────────────────────────────────

  // ── Back navigation ───────────────────────────────────────────────────────

  @override
  Map<String, Object?>? captureNavigationState() {
    return {
      ...?super.captureNavigationState(),
      'company': _selectedCompanyId,
      'employee': _selectedEmployeeId,
      'policy': _selectedPolicyId,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    super.restoreNavigationState(state);
    _selectedCompanyId = state['company'] as int?;
    _selectedEmployeeId = state['employee'] as String?;
    _selectedPolicyId = state['policy'] as int?;
    notifyListeners();
  }

  @override
  void resetDataAndState() {
    resetHistory();
    super.resetDataAndState();
  }
}
