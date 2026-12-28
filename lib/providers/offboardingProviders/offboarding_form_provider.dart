
import '../../models/offboarding/offboarding_common_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/offboardingRepositories/offboarding_repository_base.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import 'offboarding_messages.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The option lists of a resignation / termination create or edit form, owned by
/// the form so it works the same from a list and from a details page, for HR and
/// for the employee.
///
/// A company's notice-period policies (and, for HR's create form, its employees)
/// are paged, server-searched lists; the first page of each loads in
/// [load]. The company is fixed for the life of the form (HR files under the
/// company the list shows; an edit keeps the record's own).
class OffboardingFormProvider extends SafeChangeNotifier {
  final OffboardingNoticePolicySource _policySource;
  final OffboardingEmployeeSource? _employeeSource;
  final int? companyId;

  OffboardingFormProvider({
    required OffboardingNoticePolicySource policySource,
    OffboardingEmployeeSource? employeeSource,
    required this.companyId,
  }) : _policySource = policySource,
       _employeeSource = employeeSource;

  DataUiStatus _status = DataUiStatus.initial;
  String? _error;

  final PagedOptionList<OffboardingNoticePolicyOption> _policies =
      PagedOptionList<OffboardingNoticePolicyOption>();
  final PagedOptionList<OffboardingEmployeeOption> _employees =
      PagedOptionList<OffboardingEmployeeOption>();

  DataUiStatus get status => _status;

  /// Why the lists could not load; the form stays usable on what it has.
  String? get error => _error;

  /// Whether the form picks an employee (HR's create form).
  bool get hasEmployeeLookup => _employeeSource != null;

  List<OffboardingNoticePolicyOption> get policies => _policies.items;
  bool get policiesHasMore => _policies.hasMore;
  bool get policiesLoadingMore => _policies.isLoadingMore;

  List<OffboardingEmployeeOption> get employees => _employees.items;
  bool get employeesHasMore => _employees.hasMore;
  bool get employeesLoadingMore => _employees.isLoadingMore;

  /// Loads the first page of every list for the company.
  Future<void> load() async {
    final company = companyId;
    if (company == null) {
      _status = DataUiStatus.error;
      _error = 'No company is selected for this form.';
      notifyListeners();
      return;
    }

    _status = DataUiStatus.loading;
    _error = null;
    notifyListeners();

    try {
      final employeeSource = _employeeSource;
      UtilsPaginatedList<OffboardingNoticePolicyOption>? policies;
      UtilsPaginatedList<OffboardingEmployeeOption>? employees;
      await Future.wait([
        _policySource
            .fetchPolicies(companyId: company)
            .then((page) => policies = page),
        if (employeeSource != null)
          employeeSource
              .fetchEmployees(companyId: company)
              .then((page) => employees = page),
      ]);
      _policies.setPage(policies);
      _employees.setPage(employees);
      _status = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _status = DataUiStatus.error;
      _error = e.message ?? 'Failed to load the form options';
    } catch (_) {
      _status = DataUiStatus.error;
      _error = offboardingNetworkError;
    }
    notifyListeners();
  }

  Future<UtilsPaginatedList<OffboardingNoticePolicyOption>?> _fetchPolicies(
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    final company = companyId;
    if (company == null) return null;
    try {
      return await _policySource.fetchPolicies(
        companyId: company,
        search: search,
        pageParams: pageParams,
      );
    } catch (_) {
      // Option loading is non-fatal: the dropdown just keeps what it has.
      return null;
    }
  }

  Future<UtilsPaginatedList<OffboardingEmployeeOption>?> _fetchEmployees(
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    final company = companyId;
    final source = _employeeSource;
    if (company == null || source == null) return null;
    try {
      return await source.fetchEmployees(
        companyId: company,
        search: search,
        pageParams: pageParams,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> searchPolicies(String query) =>
      _policies.search(query, _fetchPolicies, notifyListeners);

  Future<void> loadMorePolicies() =>
      _policies.loadMore(_fetchPolicies, notifyListeners);

  Future<void> searchEmployees(String query) =>
      _employees.search(query, _fetchEmployees, notifyListeners);

  Future<void> loadMoreEmployees() =>
      _employees.loadMore(_fetchEmployees, notifyListeners);
}
