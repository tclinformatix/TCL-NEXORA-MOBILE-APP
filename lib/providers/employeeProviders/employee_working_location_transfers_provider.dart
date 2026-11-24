import '../../models/audit_history_models.dart';
import '../../models/employee/employee_common_models.dart';
import '../../models/employee/working_location_transfer_models.dart';
import '../../repositories/employeeRepositories/working_location_transfer_repository.dart';
import '../../utils/permission_registry.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import 'employee_provider_mixins.dart';
import 'working_location_transfers_provider_base.dart';

/// State for the Employee Working Location Transfer Management list screen.
/// Permissions, the Status filter and the paginated list come from
/// [WorkingLocationTransfersProviderBase]; this adds the Company, Employee,
/// Current Location and Transferred Location filters (the lookups are scoped on
/// the company), search, filing a transfer on an employee's behalf, and the audit
/// history.
class EmployeeWorkingLocationTransfersProvider
    extends WorkingLocationTransfersProviderBase
    with EmployeeHistoryMixin {
  final EmployeeWorkingLocationTransferRepository _employeeRepository;

  EmployeeWorkingLocationTransfersProvider({
    required EmployeeWorkingLocationTransferRepository repository,
  }) : _employeeRepository = repository,
       super(
         repository: repository,
         permissionFeature:
             PermissionFeature.employeeWorkingLocationTransferManagement,
         extraPermissionActions: const [
           PermissionAction.auditView,
           PermissionAction.auditViewModel,
         ],
       );

  bool get hasAuditViewPermission => granted(PermissionAction.auditView);
  bool get hasAuditViewModelPermission =>
      granted(PermissionAction.auditViewModel);

  // ── Filters: company + employee + two locations (scoped on the company) ───

  int? _selectedCompanyId;
  String? _selectedEmployeeId;
  int? _selectedCurrentLocationId;
  int? _selectedTransferredLocationId;
  final PagedOptionList<WorkingLocationTransferEmployeeOption>
  _filterEmployees = PagedOptionList();
  final PagedOptionList<WorkingLocationTransferLocation>
  _filterCurrentLocations = PagedOptionList();
  final PagedOptionList<WorkingLocationTransferLocation>
  _filterTransferredLocations = PagedOptionList();

  int? get selectedCompanyId => _selectedCompanyId;
  String? get selectedEmployeeId => _selectedEmployeeId;
  int? get selectedCurrentLocationId => _selectedCurrentLocationId;
  int? get selectedTransferredLocationId => _selectedTransferredLocationId;

  List<WorkingLocationTransferEmployeeOption> get filterEmployees =>
      _filterEmployees.items;
  bool get filterEmployeesHasMore => _filterEmployees.hasMore;
  bool get filterEmployeesLoadingMore => _filterEmployees.isLoadingMore;

  List<WorkingLocationTransferLocation> get filterCurrentLocations =>
      _filterCurrentLocations.items;
  bool get filterCurrentLocationsHasMore => _filterCurrentLocations.hasMore;
  bool get filterCurrentLocationsLoadingMore =>
      _filterCurrentLocations.isLoadingMore;

  List<WorkingLocationTransferLocation> get filterTransferredLocations =>
      _filterTransferredLocations.items;
  bool get filterTransferredLocationsHasMore =>
      _filterTransferredLocations.hasMore;
  bool get filterTransferredLocationsLoadingMore =>
      _filterTransferredLocations.isLoadingMore;

  EmployeeCompanyOption? get selectedCompany {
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
  int? get currentLocationFilterId => _selectedCurrentLocationId;

  @override
  int? get transferredLocationFilterId => _selectedTransferredLocationId;

  @override
  bool get hasActiveFilters =>
      super.hasActiveFilters ||
      _selectedEmployeeId != null ||
      _selectedCurrentLocationId != null ||
      _selectedTransferredLocationId != null;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  @override
  int get activeFilterCount =>
      super.activeFilterCount +
      (_selectedEmployeeId != null ? 1 : 0) +
      (_selectedCurrentLocationId != null ? 1 : 0) +
      (_selectedTransferredLocationId != null ? 1 : 0);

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
      _filterCurrentLocations.search(
        '',
        _locationFetcher(companyId),
        notifyListeners,
      ),
      _filterTransferredLocations.search(
        '',
        _locationFetcher(companyId),
        notifyListeners,
      ),
    ]);
  }

  /// Back to the first company with no employee or location picked.
  @override
  void clearScopeFilters() {
    _selectedEmployeeId = null;
    _selectedCurrentLocationId = null;
    _selectedTransferredLocationId = null;
    _filterEmployees.reset();
    _filterCurrentLocations.reset();
    _filterTransferredLocations.reset();
    _selectedCompanyId = companies.isEmpty ? null : companies.first.id;
  }

  PagedOptionFetcher<WorkingLocationTransferEmployeeOption> _employeeFetcher(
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

  PagedOptionFetcher<WorkingLocationTransferLocation> _locationFetcher(
    int companyId,
  ) {
    return (search, pageParams) async {
      try {
        return await _employeeRepository.fetchLocations(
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
    _selectedCurrentLocationId = null;
    _selectedTransferredLocationId = null;
    _filterEmployees.reset();
    _filterCurrentLocations.reset();
    _filterTransferredLocations.reset();
    notifyListeners();
    await Future.wait([loadScopeFilterOptions(), fetchTransfers(page: 1)]);
  }

  Future<void> selectEmployee(String? id) async {
    if (id == _selectedEmployeeId) return;
    _selectedEmployeeId = id;
    notifyListeners();
    await fetchTransfers(page: 1);
  }

  Future<void> selectCurrentLocation(int? id) async {
    if (id == _selectedCurrentLocationId) return;
    _selectedCurrentLocationId = id;
    notifyListeners();
    await fetchTransfers(page: 1);
  }

  Future<void> selectTransferredLocation(int? id) async {
    if (id == _selectedTransferredLocationId) return;
    _selectedTransferredLocationId = id;
    notifyListeners();
    await fetchTransfers(page: 1);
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

  Future<void> searchFilterCurrentLocations(String query) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    await _filterCurrentLocations.search(
      query,
      _locationFetcher(companyId),
      notifyListeners,
    );
  }

  Future<void> loadMoreFilterCurrentLocations() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    await _filterCurrentLocations.loadMore(
      _locationFetcher(companyId),
      notifyListeners,
    );
  }

  Future<void> searchFilterTransferredLocations(String query) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    await _filterTransferredLocations.search(
      query,
      _locationFetcher(companyId),
      notifyListeners,
    );
  }

  Future<void> loadMoreFilterTransferredLocations() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    await _filterTransferredLocations.loadMore(
      _locationFetcher(companyId),
      notifyListeners,
    );
  }

  // ── Create ────────────────────────────────────────────────────────────────

  /// Creates a Draft transfer for `data.employeeId` and returns its id (null on
  /// failure). The company never goes into the payload.
  Future<int?> createTransfer(WorkingLocationTransferFormData data) {
    return runCreate(() => _employeeRepository.createTransfer(data));
  }

  // ── Audit history by id ───────────────────────────────────────────────────

  @override
  Future<AuditHistoryByIdResponse<EmployeeHistoryByIdData>> requestHistoryById(
    String id,
  ) => _employeeRepository.fetchHistoryById(id);

  // ── Reset ─────────────────────────────────────────────────────────────────

  // ── Back navigation ───────────────────────────────────────────────────────

  @override
  Map<String, Object?>? captureNavigationState() {
    return {
      ...?super.captureNavigationState(),
      'company': _selectedCompanyId,
      'employee': _selectedEmployeeId,
      'currentLocation': _selectedCurrentLocationId,
      'transferredLocation': _selectedTransferredLocationId,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    super.restoreNavigationState(state);
    _selectedCompanyId = state['company'] as int?;
    _selectedEmployeeId = state['employee'] as String?;
    _selectedCurrentLocationId = state['currentLocation'] as int?;
    _selectedTransferredLocationId = state['transferredLocation'] as int?;
    notifyListeners();
  }

  @override
  void resetDataAndState() {
    resetHistory();
    super.resetDataAndState();
  }
}
