
import '../../models/salary/bonus_record_models.dart' show BonusEmployeeOption;
import '../../models/salaryAppraisal/salary_increment_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/salaryAppraisalRepositories/salary_increment_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

const String _networkError =
    'Network error. Please check your connection and try again.';

/// The option lists and the current salary of the create / edit form of a
/// salary increment request, owned by the form so it works the same from the
/// list and from the details page, for HR and for the employee.
///
/// A company's designations, active salary structures, locations and
/// departments (and, for HR, its active employees) are paged, server-searched
/// lists; the first page of each loads in **one** utils call. The create form
/// can change company, which starts the lists over; the edit form fixes it.
///
/// It serves the salary appraisal forms too: any [SalaryIncrementOptionsSource]
/// will do, and [loadCurrentSalary] is a no-op for one that cannot tell what an
/// employee is paid (the automated appraisal approval).
class SalaryIncrementFormProvider extends SafeChangeNotifier {
  final SalaryIncrementOptionsSource _repository;
  final bool _withEmployees;
  int? _companyId;

  SalaryIncrementFormProvider({
    required SalaryIncrementOptionsSource repository,
    int? companyId,
    bool withEmployees = false,
  }) : _repository = repository,
       _companyId = companyId,
       _withEmployees = withEmployees;

  DataUiStatus _status = DataUiStatus.initial;
  String? _error;
  int _loadToken = 0;

  final PagedOptionList<SalaryIncrementOption> _designations =
      PagedOptionList<SalaryIncrementOption>();
  final PagedOptionList<SalaryIncrementOption> _structures =
      PagedOptionList<SalaryIncrementOption>();
  final PagedOptionList<SalaryIncrementOption> _locations =
      PagedOptionList<SalaryIncrementOption>();
  final PagedOptionList<SalaryIncrementOption> _departments =
      PagedOptionList<SalaryIncrementOption>();
  final PagedOptionList<BonusEmployeeOption> _employees =
      PagedOptionList<BonusEmployeeOption>();

  DataUiStatus get status => _status;

  /// Why the lists could not load; the form stays usable on what it has.
  String? get error => _error;
  int? get companyId => _companyId;

  List<SalaryIncrementOption> get designations => _designations.items;
  bool get designationsHasMore => _designations.hasMore;
  bool get designationsLoadingMore => _designations.isLoadingMore;

  List<SalaryIncrementOption> get salaryStructures => _structures.items;
  bool get salaryStructuresHasMore => _structures.hasMore;
  bool get salaryStructuresLoadingMore => _structures.isLoadingMore;

  List<SalaryIncrementOption> get locations => _locations.items;
  bool get locationsHasMore => _locations.hasMore;
  bool get locationsLoadingMore => _locations.isLoadingMore;

  List<SalaryIncrementOption> get departments => _departments.items;
  bool get departmentsHasMore => _departments.hasMore;
  bool get departmentsLoadingMore => _departments.isLoadingMore;

  List<BonusEmployeeOption> get employees => _employees.items;
  bool get employeesHasMore => _employees.hasMore;
  bool get employeesLoadingMore => _employees.isLoadingMore;

  /// Loads the first page of every list for the current company.
  Future<void> load() async {
    final companyId = _companyId;
    if (companyId == null) return;

    final token = ++_loadToken;
    _status = DataUiStatus.loading;
    _error = null;
    notifyListeners();

    try {
      final response = await _repository.fetchOptions(
        companyId: companyId,
        designations: true,
        salaryStructures: true,
        locations: true,
        departments: true,
        employees: _withEmployees,
      );
      // A company switched in the meantime has started the lists over.
      if (token != _loadToken) return;
      _designations.setPage(response.designations);
      _structures.setPage(response.salaryStructures);
      _locations.setPage(response.locations);
      _departments.setPage(response.departments);
      _employees.setPage(response.employees);
      _status = DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (token != _loadToken) return;
      _status = DataUiStatus.error;
      _error = e.message ?? 'Failed to load the form options';
    } catch (_) {
      if (token != _loadToken) return;
      _status = DataUiStatus.error;
      _error = _networkError;
    }
    notifyListeners();
  }

  /// Create form only: every option belongs to the company, so a new one
  /// empties the lists and loads its own.
  Future<void> setCompany(int? companyId) async {
    if (companyId == _companyId) return;
    _companyId = companyId;
    _loadToken++;
    _designations.reset();
    _structures.reset();
    _locations.reset();
    _departments.reset();
    _employees.reset();
    _status = DataUiStatus.initial;
    _error = null;
    notifyListeners();
    await load();
  }

  Future<UtilsPaginatedList<SalaryIncrementOption>?> _fetch(
    String? search,
    Map<String, dynamic>? pageParams, {
    required UtilsPaginatedList<SalaryIncrementOption>? Function(
      SalaryIncrementUtilsResponse,
    )
    pick,
    bool designations = false,
    bool salaryStructures = false,
    bool locations = false,
    bool departments = false,
  }) async {
    final companyId = _companyId;
    if (companyId == null) return null;
    try {
      final response = await _repository.fetchOptions(
        companyId: companyId,
        designations: designations,
        salaryStructures: salaryStructures,
        locations: locations,
        departments: departments,
        designationSearch: search,
        salaryStructureSearch: search,
        locationSearch: search,
        departmentSearch: search,
        pageParams: pageParams,
      );
      return pick(response) ??
          UtilsPaginatedList<SalaryIncrementOption>.initial();
    } catch (_) {
      return null;
    }
  }

  Future<UtilsPaginatedList<SalaryIncrementOption>?> _fetchDesignations(
    String? search,
    Map<String, dynamic>? pageParams,
  ) => _fetch(
    search,
    pageParams,
    designations: true,
    pick: (r) => r.designations,
  );

  Future<UtilsPaginatedList<SalaryIncrementOption>?> _fetchStructures(
    String? search,
    Map<String, dynamic>? pageParams,
  ) => _fetch(
    search,
    pageParams,
    salaryStructures: true,
    pick: (r) => r.salaryStructures,
  );

  Future<UtilsPaginatedList<SalaryIncrementOption>?> _fetchLocations(
    String? search,
    Map<String, dynamic>? pageParams,
  ) => _fetch(search, pageParams, locations: true, pick: (r) => r.locations);

  Future<UtilsPaginatedList<SalaryIncrementOption>?> _fetchDepartments(
    String? search,
    Map<String, dynamic>? pageParams,
  ) =>
      _fetch(search, pageParams, departments: true, pick: (r) => r.departments);

  Future<UtilsPaginatedList<BonusEmployeeOption>?> _fetchEmployees(
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    final companyId = _companyId;
    if (companyId == null) return null;
    try {
      final response = await _repository.fetchOptions(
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

  Future<void> searchDesignations(String q) =>
      _designations.search(q, _fetchDesignations, notifyListeners);
  Future<void> loadMoreDesignations() =>
      _designations.loadMore(_fetchDesignations, notifyListeners);

  Future<void> searchSalaryStructures(String q) =>
      _structures.search(q, _fetchStructures, notifyListeners);
  Future<void> loadMoreSalaryStructures() =>
      _structures.loadMore(_fetchStructures, notifyListeners);

  Future<void> searchLocations(String q) =>
      _locations.search(q, _fetchLocations, notifyListeners);
  Future<void> loadMoreLocations() =>
      _locations.loadMore(_fetchLocations, notifyListeners);

  Future<void> searchDepartments(String q) =>
      _departments.search(q, _fetchDepartments, notifyListeners);
  Future<void> loadMoreDepartments() =>
      _departments.loadMore(_fetchDepartments, notifyListeners);

  Future<void> searchEmployees(String q) =>
      _employees.search(q, _fetchEmployees, notifyListeners);
  Future<void> loadMoreEmployees() =>
      _employees.loadMore(_fetchEmployees, notifyListeners);

  // ── Current salary ────────────────────────────────────────────────────────

  DataUiStatus _salaryStatus = DataUiStatus.initial;
  String? _salaryError;
  SalaryIncrementCurrentSalary? _currentSalary;
  int _salaryToken = 0;

  DataUiStatus get currentSalaryStatus => _salaryStatus;
  String? get currentSalaryError => _salaryError;
  SalaryIncrementCurrentSalary? get currentSalary => _currentSalary;

  /// The repository as a source of salaries, or null when it can't tell what an
  /// employee is paid.
  SalaryIncrementCurrentSalarySource? get _salarySource =>
      switch (_repository) {
        final SalaryIncrementCurrentSalarySource source => source,
        _ => null,
      };

  /// The salary a new request starts from: [employeeId]'s for HR, the signed-in
  /// employee's own when null. An employee with no active salary structure is
  /// an error the form shows (the backend refuses the request).
  Future<void> loadCurrentSalary({String? employeeId}) async {
    final source = _salarySource;
    if (source == null) return;

    final token = ++_salaryToken;
    _salaryStatus = DataUiStatus.loading;
    _salaryError = null;
    _currentSalary = null;
    notifyListeners();

    try {
      final salary = await source.fetchCurrentSalary(employeeId: employeeId);
      if (token != _salaryToken) return;
      _currentSalary = salary;
      _salaryStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (token != _salaryToken) return;
      _salaryStatus = DataUiStatus.error;
      _salaryError = e.message ?? 'Failed to fetch the current salary';
    } catch (_) {
      if (token != _salaryToken) return;
      _salaryStatus = DataUiStatus.error;
      _salaryError = _networkError;
    }
    notifyListeners();
  }

  /// Forgets the loaded salary (the employee was cleared or changed).
  void clearCurrentSalary() {
    _salaryToken++;
    _salaryStatus = DataUiStatus.initial;
    _salaryError = null;
    _currentSalary = null;
    notifyListeners();
  }
}
