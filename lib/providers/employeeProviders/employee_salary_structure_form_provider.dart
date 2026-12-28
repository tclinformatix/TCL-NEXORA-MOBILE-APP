
import '../../models/employee/add_employee_models.dart'
    show EmployeeSalaryStructureOption;
import '../../models/employee/employee_salary_structure_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/employeeRepositories/employee_salary_structure_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import 'employee_provider_mixins.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The option lists of the assignment form. Owned by the form sheet (created
/// with it, disposed with it) rather than registered app-wide, so the same form
/// works from the list and from the details page without either provider
/// carrying the other's lookups.
///
/// Both lists are scoped to the form's company ([companyId]) and loaded in one
/// utils call; [selectCompany] switches the company and starts them over. When
/// the employee is already known ([employeeFixed], the edit form) the employee
/// list is not loaded at all.
class EmployeeSalaryStructureFormProvider extends SafeChangeNotifier {
  final EmployeeSalaryStructureRepository _repository;
  final bool employeeFixed;
  int _companyId;

  EmployeeSalaryStructureFormProvider({
    required EmployeeSalaryStructureRepository repository,
    required int companyId,
    this.employeeFixed = false,
  }) : _repository = repository,
       _companyId = companyId;

  final PagedOptionList<EmployeeSalaryStructureEmployeeOption> _employees =
      PagedOptionList();
  final PagedOptionList<EmployeeSalaryStructureOption> _structures =
      PagedOptionList();

  DataUiStatus _status = DataUiStatus.initial;
  String? _error;
  bool _disposed = false;

  /// Bumped per load: an answer for a company the user has since left is
  /// dropped.
  int _loadToken = 0;

  int get companyId => _companyId;

  DataUiStatus get status => _status;
  String? get error => _error;

  List<EmployeeSalaryStructureEmployeeOption> get employees => _employees.items;
  bool get employeesHasMore => _employees.hasMore;
  bool get employeesLoadingMore => _employees.isLoadingMore;

  List<EmployeeSalaryStructureOption> get structures => _structures.items;
  bool get structuresHasMore => _structures.hasMore;
  bool get structuresLoadingMore => _structures.isLoadingMore;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load() async {
    final token = ++_loadToken;
    _status = DataUiStatus.loading;
    _error = null;
    _notify();
    try {
      final response = await _repository.fetchScopedOptions(
        companyId: _companyId,
        employees: !employeeFixed,
        structures: true,
      );
      if (token != _loadToken) return;
      _employees.setPage(response.employees);
      _structures.setPage(response.structures);
      _status = DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (token != _loadToken) return;
      _status = DataUiStatus.error;
      _error = e.message ?? 'Failed to load the form options';
    } catch (_) {
      if (token != _loadToken) return;
      _status = DataUiStatus.error;
      _error = employeeNetworkError;
    }
    _notify();
  }

  /// Moves the form to [id]: the employees and structures belong to the company,
  /// so both lists (and any search in them) start over and are loaded again.
  Future<void> selectCompany(int id) async {
    if (id == _companyId) return;
    _companyId = id;
    _employees.reset();
    _structures.reset();
    await load();
  }

  // ── Paged lookups ─────────────────────────────────────────────────────────

  Future<UtilsPaginatedList<EmployeeSalaryStructureEmployeeOption>?>
  _fetchEmployees(String? search, Map<String, dynamic>? pageParams) async {
    try {
      final response = await _repository.fetchScopedOptions(
        companyId: _companyId,
        employees: true,
        employeeSearch: search,
        pageParams: pageParams,
      );
      return response.employees ??
          UtilsPaginatedList<EmployeeSalaryStructureEmployeeOption>.initial();
    } on ApiException catch (e) {
      _error = e.message ?? 'Failed to load employees';
    } catch (_) {
      _error = employeeNetworkError;
    }
    return null;
  }

  Future<UtilsPaginatedList<EmployeeSalaryStructureOption>?> _fetchStructures(
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    try {
      final response = await _repository.fetchScopedOptions(
        companyId: _companyId,
        structures: true,
        structureSearch: search,
        pageParams: pageParams,
      );
      return response.structures ??
          UtilsPaginatedList<EmployeeSalaryStructureOption>.initial();
    } on ApiException catch (e) {
      _error = e.message ?? 'Failed to load salary structures';
    } catch (_) {
      _error = employeeNetworkError;
    }
    return null;
  }

  Future<void> searchEmployees(String query) =>
      _employees.search(query, _fetchEmployees, _notify);
  Future<void> loadMoreEmployees() =>
      _employees.loadMore(_fetchEmployees, _notify);

  Future<void> searchStructures(String query) =>
      _structures.search(query, _fetchStructures, _notify);
  Future<void> loadMoreStructures() =>
      _structures.loadMore(_fetchStructures, _notify);

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
