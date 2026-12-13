
import '../../models/employee/working_location_transfer_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/employeeRepositories/working_location_transfer_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import 'employee_provider_mixins.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The option lists of a transfer create or edit form, owned by the form so it
/// works the same from a list and from a details page, for HR and for the
/// employee.
///
/// A company's locations (and, for HR's create form, its employees) are paged,
/// server-searched lists; the first page of each loads in [load]. The company is
/// fixed for the life of the form (HR files under the company the list shows; an
/// edit keeps the one the list passed in).
class WorkingLocationTransferFormProvider extends SafeChangeNotifier {
  final WorkingLocationTransferLocationSource _locationSource;
  final WorkingLocationTransferEmployeeSource? _employeeSource;
  final int? companyId;

  WorkingLocationTransferFormProvider({
    required WorkingLocationTransferLocationSource locationSource,
    WorkingLocationTransferEmployeeSource? employeeSource,
    required this.companyId,
  }) : _locationSource = locationSource,
       _employeeSource = employeeSource;

  DataUiStatus _status = DataUiStatus.initial;
  String? _error;

  final PagedOptionList<WorkingLocationTransferLocation> _locations =
      PagedOptionList<WorkingLocationTransferLocation>();
  final PagedOptionList<WorkingLocationTransferEmployeeOption> _employees =
      PagedOptionList<WorkingLocationTransferEmployeeOption>();

  DataUiStatus get status => _status;

  /// Why the lists could not load; the form stays usable on what it has.
  String? get error => _error;

  /// Whether the form picks an employee (HR's create form).
  bool get hasEmployeeLookup => _employeeSource != null;

  List<WorkingLocationTransferLocation> get locations => _locations.items;
  bool get locationsHasMore => _locations.hasMore;
  bool get locationsLoadingMore => _locations.isLoadingMore;

  List<WorkingLocationTransferEmployeeOption> get employees => _employees.items;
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
      UtilsPaginatedList<WorkingLocationTransferLocation>? locations;
      UtilsPaginatedList<WorkingLocationTransferEmployeeOption>? employees;
      await Future.wait([
        _locationSource
            .fetchLocations(companyId: company)
            .then((page) => locations = page),
        if (employeeSource != null)
          employeeSource
              .fetchEmployees(companyId: company)
              .then((page) => employees = page),
      ]);
      _locations.setPage(locations);
      _employees.setPage(employees);
      _status = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _status = DataUiStatus.error;
      _error = e.message ?? 'Failed to load the form options';
    } catch (_) {
      _status = DataUiStatus.error;
      _error = employeeNetworkError;
    }
    notifyListeners();
  }

  Future<UtilsPaginatedList<WorkingLocationTransferLocation>?> _fetchLocations(
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    final company = companyId;
    if (company == null) return null;
    try {
      return await _locationSource.fetchLocations(
        companyId: company,
        search: search,
        pageParams: pageParams,
      );
    } catch (_) {
      // Option loading is non-fatal: the dropdown just keeps what it has.
      return null;
    }
  }

  Future<UtilsPaginatedList<WorkingLocationTransferEmployeeOption>?>
  _fetchEmployees(String? search, Map<String, dynamic>? pageParams) async {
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

  Future<void> searchLocations(String query) =>
      _locations.search(query, _fetchLocations, notifyListeners);

  Future<void> loadMoreLocations() =>
      _locations.loadMore(_fetchLocations, notifyListeners);

  Future<void> searchEmployees(String query) =>
      _employees.search(query, _fetchEmployees, notifyListeners);

  Future<void> loadMoreEmployees() =>
      _employees.loadMore(_fetchEmployees, notifyListeners);
}
