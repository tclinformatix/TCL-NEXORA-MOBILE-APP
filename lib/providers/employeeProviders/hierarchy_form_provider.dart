
import '../../models/employee/employee_hierarchy_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/employeeRepositories/employee_hierarchy_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import 'employee_provider_mixins.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The employee picker behind the reporting-line sheets (add / edit, bulk
/// assign, reassign): the company's employees, paged and server-searched.
/// Owned by the sheet (created with it, disposed with it) rather than registered
/// app-wide, so the same sheet works from the lines list, the integrity report
/// and an employee's Reporting tab.
///
/// A line's employee and its manager both come from the company, so one list
/// serves every picker of a sheet.
class HierarchyFormProvider extends SafeChangeNotifier {
  final EmployeeHierarchyRepository _repository;
  final int companyId;

  HierarchyFormProvider({
    required EmployeeHierarchyRepository repository,
    required this.companyId,
  }) : _repository = repository;

  final PagedOptionList<HierarchyEmployeeOption> _employees = PagedOptionList();

  DataUiStatus _status = DataUiStatus.initial;
  String? _error;
  bool _disposed = false;

  DataUiStatus get status => _status;
  String? get error => _error;

  List<HierarchyEmployeeOption> get employees => _employees.items;
  bool get employeesHasMore => _employees.hasMore;
  bool get employeesLoadingMore => _employees.isLoadingMore;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load() async {
    _status = DataUiStatus.loading;
    _error = null;
    _notify();
    try {
      final response = await _repository.fetchScopedUtils(companyId: companyId);
      _employees.setPage(response.employees);
      _status = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _status = DataUiStatus.error;
      _error = e.message ?? 'Failed to load the employees';
    } catch (_) {
      _status = DataUiStatus.error;
      _error = employeeNetworkError;
    }
    _notify();
  }

  /// One page of the company's employees for [search]; null on failure so a
  /// failed search leaves what is shown untouched. Also the fetcher a picker
  /// that keeps its own search results (one per row) hands to a
  /// [PagedOptionList].
  Future<UtilsPaginatedList<HierarchyEmployeeOption>?> fetchEmployees(
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    try {
      final response = await _repository.fetchScopedUtils(
        companyId: companyId,
        employeeSearch: search,
        pageParams: pageParams,
      );
      return response.employees ??
          UtilsPaginatedList<HierarchyEmployeeOption>.initial();
    } on ApiException catch (e) {
      _error = e.message ?? 'Failed to load the employees';
    } catch (_) {
      _error = employeeNetworkError;
    }
    return null;
  }

  Future<void> searchEmployees(String query) =>
      _employees.search(query, fetchEmployees, _notify);

  Future<void> loadMoreEmployees() =>
      _employees.loadMore(fetchEmployees, _notify);

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
