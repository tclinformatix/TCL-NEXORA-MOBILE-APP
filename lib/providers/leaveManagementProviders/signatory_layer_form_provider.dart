
import '../../models/leaveManagement/signatory_layer_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/leaveManagementRepositories/signatory_layer_repository.dart';
import '../../utils/api_exception.dart';
import '../../widgets/general/show_toast_message.dart';
import 'paged_option_list.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// Option lists behind the create / bulk-create / edit modals.
///
/// Separate from [SignatoryLayersProvider] so the modals are self-sufficient
/// whichever screen opens them (the list screen or the details screen), and
/// so filling a form never disturbs the list's own state. Everything here is
/// scoped to the modal's *own* company selection, which can differ from the
/// step the list screen is on.
///
/// Employees are deliberately not held here: bulk create shows one signatory
/// picker per layer, each with its own search and pagination, so a shared list
/// would leak one picker's search into the others. Only the first page is kept
/// ([initialEmployees], batched into the initial load) to seed every picker;
/// [fetchEmployees] is a stateless fetch the pickers drive themselves.
class SignatoryLayerFormProvider extends SafeChangeNotifier {
  final SignatoryLayerRepository _repository;

  SignatoryLayerFormProvider({required SignatoryLayerRepository repository})
    : _repository = repository;

  List<SignatoryLayerCompanyModel> _companies = const [];
  bool _optionsLoading = false;
  bool _departmentsLoading = false;
  UtilsPaginatedList<SignatoryLayerEmployeeModel> _initialEmployees =
      UtilsPaginatedList<SignatoryLayerEmployeeModel>.initial();
  final _leaveTypes = PagedOptionList<SignatoryLayerLeaveTypeModel>();
  final _locations = PagedOptionList<SignatoryLayerLocationModel>();
  final _departments = PagedOptionList<SignatoryLayerDepartmentModel>();

  List<SignatoryLayerCompanyModel> get companies => _companies;
  bool get optionsLoading => _optionsLoading;
  bool get departmentsLoading => _departmentsLoading;
  UtilsPaginatedList<SignatoryLayerEmployeeModel> get initialEmployees =>
      _initialEmployees;

  List<SignatoryLayerLeaveTypeModel> get leaveTypes => _leaveTypes.items;
  bool get leaveTypesHasMore => _leaveTypes.hasMore;
  bool get leaveTypesLoadingMore => _leaveTypes.isLoadingMore;

  List<SignatoryLayerLocationModel> get locations => _locations.items;
  bool get locationsHasMore => _locations.hasMore;
  bool get locationsLoadingMore => _locations.isLoadingMore;

  List<SignatoryLayerDepartmentModel> get departments => _departments.items;
  bool get departmentsHasMore => _departments.hasMore;
  bool get departmentsLoadingMore => _departments.isLoadingMore;

  Future<void> loadCompanies() async {
    try {
      final result = await _repository.fetchUtils(staticData: true);
      _companies = result.companies;
      notifyListeners();
    } on ApiException catch (error) {
      _showLoadError(error.message);
    } catch (_) {
      _showLoadError(null);
    }
  }

  /// Loads every requested list for [companyId] in **one** utils call. Pass
  /// [locationId] together with [department] to scope the departments to it.
  Future<void> loadOptions({
    required int companyId,
    int? locationId,
    bool leave = false,
    bool location = false,
    bool department = false,
    bool employee = false,
  }) async {
    _optionsLoading = true;
    notifyListeners();
    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        locationId: locationId,
        leave: leave,
        location: location,
        department: department,
        employee: employee,
      );
      if (leave) _leaveTypes.setPage(result.leaveTypes);
      if (location) _locations.setPage(result.locations);
      if (department) _departments.setPage(result.departments);
      if (employee) _initialEmployees = _employeesOrEmpty(result.employees);
    } on ApiException catch (error) {
      _showLoadError(error.message);
    } catch (_) {
      _showLoadError(null);
    } finally {
      _optionsLoading = false;
      notifyListeners();
    }
  }

  /// Re-fetches only the departments, after the location changed.
  Future<void> reloadDepartments({
    required int companyId,
    required int locationId,
  }) async {
    _departments.reset();
    _departmentsLoading = true;
    notifyListeners();
    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        locationId: locationId,
        department: true,
      );
      _departments.setPage(result.departments);
    } on ApiException catch (error) {
      _showLoadError(error.message);
    } catch (_) {
      _showLoadError(null);
    } finally {
      _departmentsLoading = false;
      notifyListeners();
    }
  }

  /// Drops everything scoped to the previously selected company.
  void clearCompanyScopedOptions() {
    _leaveTypes.reset();
    _locations.reset();
    _departments.reset();
    _initialEmployees =
        UtilsPaginatedList<SignatoryLayerEmployeeModel>.initial();
    notifyListeners();
  }

  void clearDepartments() {
    _departments.reset();
    notifyListeners();
  }

  Future<void> searchLeaveTypes(int companyId, String query) =>
      _leaveTypes.search(query, _leaveTypeFetcher(companyId), notifyListeners);
  Future<void> loadMoreLeaveTypes(int companyId) =>
      _leaveTypes.loadMore(_leaveTypeFetcher(companyId), notifyListeners);

  Future<void> searchLocations(int companyId, String query) =>
      _locations.search(query, _locationFetcher(companyId), notifyListeners);
  Future<void> loadMoreLocations(int companyId) =>
      _locations.loadMore(_locationFetcher(companyId), notifyListeners);

  Future<void> searchDepartments(int companyId, int locationId, String query) =>
      _departments.search(
        query,
        _departmentFetcher(companyId, locationId),
        notifyListeners,
      );
  Future<void> loadMoreDepartments(int companyId, int locationId) =>
      _departments.loadMore(
        _departmentFetcher(companyId, locationId),
        notifyListeners,
      );

  /// Stateless page fetch for a signatory picker. Null on failure.
  Future<UtilsPaginatedList<SignatoryLayerEmployeeModel>?> fetchEmployees({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        employee: true,
        employeeSearch: search,
        pageParams: pageParams,
      );
      return result.employees;
    } catch (_) {
      return null;
    }
  }

  PagedOptionFetcher<SignatoryLayerLeaveTypeModel> _leaveTypeFetcher(
    int companyId,
  ) {
    return (search, pageParams) async {
      try {
        final result = await _repository.fetchUtils(
          companyId: companyId,
          leave: true,
          leaveSearch: search,
          pageParams: pageParams,
        );
        return result.leaveTypes;
      } catch (_) {
        return null;
      }
    };
  }

  PagedOptionFetcher<SignatoryLayerLocationModel> _locationFetcher(
    int companyId,
  ) {
    return (search, pageParams) async {
      try {
        final result = await _repository.fetchUtils(
          companyId: companyId,
          location: true,
          locationSearch: search,
          pageParams: pageParams,
        );
        return result.locations;
      } catch (_) {
        return null;
      }
    };
  }

  PagedOptionFetcher<SignatoryLayerDepartmentModel> _departmentFetcher(
    int companyId,
    int locationId,
  ) {
    return (search, pageParams) async {
      try {
        final result = await _repository.fetchUtils(
          companyId: companyId,
          locationId: locationId,
          department: true,
          departmentSearch: search,
          pageParams: pageParams,
        );
        return result.departments;
      } catch (_) {
        return null;
      }
    };
  }

  UtilsPaginatedList<SignatoryLayerEmployeeModel> _employeesOrEmpty(
    UtilsPaginatedList<SignatoryLayerEmployeeModel>? page,
  ) => page ?? UtilsPaginatedList<SignatoryLayerEmployeeModel>.initial();

  void _showLoadError(String? message) {
    CustomToast.showToast(
      message ?? 'Network error. Please check your connection and try again.',
      type: ToastType.error,
    );
  }

  /// Called when a modal opens, so it never shows the previous modal's lists.
  void resetState() {
    _companies = const [];
    _optionsLoading = false;
    _departmentsLoading = false;
    _initialEmployees =
        UtilsPaginatedList<SignatoryLayerEmployeeModel>.initial();
    _leaveTypes.reset();
    _locations.reset();
    _departments.reset();
    notifyListeners();
  }
}
