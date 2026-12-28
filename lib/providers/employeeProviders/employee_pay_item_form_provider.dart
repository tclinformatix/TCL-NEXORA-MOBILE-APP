
import '../../models/employee/employee_pay_item_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/employeeRepositories/employee_pay_item_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import 'employee_provider_mixins.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The option lists of the assign forms (one record, and the bulk assign sheet):
/// the company's employees and its types, both paged and server-searched,
/// loaded in one utils call. Owned by the sheet (created with it, disposed with
/// it) rather than registered app-wide, so the same form works from the list and
/// needs nothing from the list's provider.
///
/// The company is the one the list is open on; the web's forms show it read-only
/// too, because a record belongs to the employee's company.
class EmployeePayItemFormProvider extends SafeChangeNotifier {
  final EmployeePayItemRepository _repository;
  final int companyId;

  EmployeePayItemFormProvider({
    required EmployeePayItemRepository repository,
    required this.companyId,
  }) : _repository = repository;

  final PagedOptionList<EmployeePayItemEmployeeOption> _employees =
      PagedOptionList();
  final PagedOptionList<EmployeePayItemTypeOption> _types = PagedOptionList();

  DataUiStatus _status = DataUiStatus.initial;
  String? _error;
  bool _disposed = false;

  DataUiStatus get status => _status;
  String? get error => _error;

  List<EmployeePayItemEmployeeOption> get employees => _employees.items;
  bool get employeesHasMore => _employees.hasMore;
  bool get employeesLoadingMore => _employees.isLoadingMore;

  List<EmployeePayItemTypeOption> get types => _types.items;
  bool get typesHasMore => _types.hasMore;
  bool get typesLoadingMore => _types.isLoadingMore;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load() async {
    _status = DataUiStatus.loading;
    _error = null;
    _notify();
    try {
      final response = await _repository.fetchScopedOptions(
        companyId: companyId,
        employees: true,
        types: true,
      );
      _employees.setPage(response.employees);
      _types.setPage(response.types);
      _status = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _status = DataUiStatus.error;
      _error = e.message ?? 'Failed to load the form options';
    } catch (_) {
      _status = DataUiStatus.error;
      _error = employeeNetworkError;
    }
    _notify();
  }

  // ── Paged lookups ─────────────────────────────────────────────────────────

  Future<UtilsPaginatedList<EmployeePayItemEmployeeOption>?> fetchEmployees(
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    try {
      final response = await _repository.fetchScopedOptions(
        companyId: companyId,
        employees: true,
        employeeSearch: search,
        pageParams: pageParams,
      );
      return response.employees ??
          UtilsPaginatedList<EmployeePayItemEmployeeOption>.initial();
    } on ApiException catch (e) {
      _error = e.message ?? 'Failed to load employees';
    } catch (_) {
      _error = employeeNetworkError;
    }
    return null;
  }

  Future<UtilsPaginatedList<EmployeePayItemTypeOption>?> _fetchTypes(
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    try {
      final response = await _repository.fetchScopedOptions(
        companyId: companyId,
        types: true,
        typeSearch: search,
        pageParams: pageParams,
      );
      return response.types ??
          UtilsPaginatedList<EmployeePayItemTypeOption>.initial();
    } on ApiException catch (e) {
      _error = e.message ?? 'Failed to load the types';
    } catch (_) {
      _error = employeeNetworkError;
    }
    return null;
  }

  Future<void> searchEmployees(String query) =>
      _employees.search(query, fetchEmployees, _notify);
  Future<void> loadMoreEmployees() =>
      _employees.loadMore(fetchEmployees, _notify);

  Future<void> searchTypes(String query) =>
      _types.search(query, _fetchTypes, _notify);
  Future<void> loadMoreTypes() => _types.loadMore(_fetchTypes, _notify);

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
