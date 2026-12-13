import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/attendance/holiday_models.dart';
import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/attendanceRepositories/holiday_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../../routes/navigation_restorable.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

enum HolidayFormEntity { location, department, designation, employee }

class EmployeeSpecificHolidayProvider extends SafeChangeNotifier
    implements NavigationRestorable {
  final HolidayRepository _repository;

  EmployeeSpecificHolidayProvider({required HolidayRepository repository})
    : _repository = repository;

  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;
  bool _hasUpdatePermission = false;
  bool _hasDeletePermission = false;
  bool _hasAuditViewPermission = false;
  bool _hasAuditViewModelPermission = false;
  DataUiStatus _actionPermissionStatus = DataUiStatus.initial;

  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;
  bool get hasUpdatePermission => _hasUpdatePermission;
  bool get hasDeletePermission => _hasDeletePermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;
  bool get hasAuditViewModelPermission => _hasAuditViewModelPermission;
  DataUiStatus get actionPermissionStatus => _actionPermissionStatus;

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _actionPermissionStatus = DataUiStatus.loading;
    notifyListeners();
    final permissionProvider = context.read<PermissionsProvider>();
    final results = await permissionProvider.bulkCheckPermissions(
      requests: [
        for (final action in const [
          PermissionAction.view,
          PermissionAction.create,
          PermissionAction.update,
          PermissionAction.delete,
          PermissionAction.auditView,
          PermissionAction.auditViewModel,
        ])
          PermissionCheckRequest(
            PermissionFeature.employeeSpecificHoliday,
            action,
          ),
      ],
      userId:
          permissionProvider.loadedUserId ??
          context.read<AuthProvider>().currentUser!.username,
      forceRefresh: forceRefresh,
    );
    for (final result in results) {
      switch (result.action) {
        case PermissionAction.view:
          _hasViewPermission = result.allowed;
        case PermissionAction.create:
          _hasCreatePermission = result.allowed;
        case PermissionAction.update:
          _hasUpdatePermission = result.allowed;
        case PermissionAction.delete:
          _hasDeletePermission = result.allowed;
        case PermissionAction.auditView:
          _hasAuditViewPermission = result.allowed;
        case PermissionAction.auditViewModel:
          _hasAuditViewModelPermission = result.allowed;
      }
    }
    _actionPermissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  DataUiStatus _listStatus = DataUiStatus.initial;
  DataUiStatus _historyStatus = DataUiStatus.initial;
  String? _utilsError;
  String? _listError;
  String? _historyError;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get listStatus => _listStatus;
  DataUiStatus get historyStatus => _historyStatus;
  String? get utilsError => _utilsError;
  String? get listError => _listError;
  String? get historyError => _historyError;

  List<HolidayCompanyModel> _companies = const [];
  Map<String, String> _dayChoices = const {};
  int? _selectedCompanyId;
  int? _selectedLocationId;
  int? _selectedDepartmentId;
  int? _selectedDesignationId;
  String? _selectedEmployeeId;

  List<HolidayCompanyModel> get companies => _companies;
  Map<String, String> get dayChoices => _dayChoices;
  int? get selectedCompanyId => _selectedCompanyId;
  int? get selectedLocationId => _selectedLocationId;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedLocationId != null ? 1 : 0) +
      (_selectedDepartmentId != null ? 1 : 0) +
      (_selectedDesignationId != null ? 1 : 0) +
      (_selectedEmployeeId != null ? 1 : 0);
  int? get selectedDepartmentId => _selectedDepartmentId;
  int? get selectedDesignationId => _selectedDesignationId;
  String? get selectedEmployeeId => _selectedEmployeeId;
  HolidayCompanyModel? get selectedCompany =>
      _companies.where((item) => item.id == _selectedCompanyId).firstOrNull;

  UtilsPaginatedList<HolidayLocationModel> _locations =
      UtilsPaginatedList.initial();
  UtilsPaginatedList<HolidayDepartmentModel> _departments =
      UtilsPaginatedList.initial();
  UtilsPaginatedList<HolidayDesignationModel> _designations =
      UtilsPaginatedList.initial();
  UtilsPaginatedList<HolidayEmployeeOptionModel> _employees =
      UtilsPaginatedList.initial();
  final Map<HolidayFormEntity, bool> _filterLoadingMore = {};
  final Map<HolidayFormEntity, String> _filterSearch = {};

  List<HolidayLocationModel> get locations => _locations.results;
  List<HolidayDepartmentModel> get departments => _departments.results;
  List<HolidayDesignationModel> get designations => _designations.results;
  List<HolidayEmployeeOptionModel> get employees => _employees.results;
  bool filterHasMore(HolidayFormEntity entity) => _filterPage(entity).hasMore;
  bool filterIsLoadingMore(HolidayFormEntity entity) =>
      _filterLoadingMore[entity] ?? false;

  List<EmployeeSpecificHolidayModel> _holidays = const [];
  int? _currentPage;
  int? _totalPages;
  int _pageSize = 20;
  String? _search;
  List<EmployeeSpecificHolidayModel> get holidays => _holidays;
  int? get currentPage => _currentPage;
  int? get totalPages => _totalPages;
  int get pageSize => _pageSize;
  bool get canGoPrevious => (_currentPage ?? 1) > 1;
  bool get canGoNext =>
      _currentPage != null &&
      _totalPages != null &&
      _currentPage! < _totalPages!;

  AuditHistoryByIdResponse<EmployeeHolidayHistoryData>? _history;
  AuditHistoryByIdResponse<EmployeeHolidayHistoryData>? get history => _history;

  UtilsPaginatedList<HolidayLocationModel> _formLocations =
      UtilsPaginatedList.initial();
  UtilsPaginatedList<HolidayDepartmentModel> _formDepartments =
      UtilsPaginatedList.initial();
  UtilsPaginatedList<HolidayDesignationModel> _formDesignations =
      UtilsPaginatedList.initial();
  UtilsPaginatedList<HolidayEmployeeOptionModel> _formEmployees =
      UtilsPaginatedList.initial();
  final Map<HolidayFormEntity, bool> _formLoading = {};
  final Map<HolidayFormEntity, bool> _formLoadingMore = {};
  final Map<HolidayFormEntity, String> _formSearch = {};

  List<HolidayLocationModel> get formLocations => _formLocations.results;
  List<HolidayDepartmentModel> get formDepartments => _formDepartments.results;
  List<HolidayDesignationModel> get formDesignations =>
      _formDesignations.results;
  List<HolidayEmployeeOptionModel> get formEmployees => _formEmployees.results;
  bool formIsLoading(HolidayFormEntity entity) => _formLoading[entity] ?? false;
  bool formIsLoadingMore(HolidayFormEntity entity) =>
      _formLoadingMore[entity] ?? false;
  bool formHasMore(HolidayFormEntity entity) => _formPage(entity).hasMore;

  bool _isBulkUpdating = false;
  EmployeeHolidayBulkResult? _bulkResult;
  bool get isBulkUpdating => _isBulkUpdating;
  EmployeeHolidayBulkResult? get bulkResult => _bulkResult;

  Future<void> fetchUtils({bool force = false}) async {
    if (!force &&
        (_utilsStatus == DataUiStatus.loading ||
            _utilsStatus == DataUiStatus.loaded)) {
      return;
    }
    _utilsStatus = DataUiStatus.loading;
    _utilsError = null;
    notifyListeners();
    try {
      final result = await _repository.fetchEmployeeHolidayUtils(
        staticData: true,
      );
      _companies = result.companies;
      _dayChoices = result.dayChoices;
      _selectedCompanyId ??= _companies.firstOrNull?.id;
      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
      if (_selectedCompanyId != null) await _loadCompanyData();
    } on ApiException catch (error) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = error.message ?? 'Failed to load employee holiday filters';
      notifyListeners();
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> _loadCompanyData() async {
    _selectedLocationId = null;
    _selectedDepartmentId = null;
    _selectedDesignationId = null;
    _selectedEmployeeId = null;
    _filterSearch.clear();
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    try {
      final result = await _repository.fetchEmployeeHolidayUtils(
        companyId: companyId,
        location: true,
        department: true,
        designation: true,
        employee: true,
      );
      _applyFilterResult(result);
    } on ApiException catch (error) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = error.message ?? 'Failed to load employee holiday filters';
      return;
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError =
          'Network error. Please check your connection and try again.';
      return;
    } finally {
      notifyListeners();
    }
    await fetchHolidays(force: true);
  }

  void _applyFilterResult(EmployeeHolidayUtilsResponse result) {
    _locations = result.locations ?? _locations;
    _departments = result.departments ?? _departments;
    _designations = result.designations ?? _designations;
    _employees = result.employees ?? _employees;
  }

  Future<void> selectCompany(int? id) async {
    if (id == _selectedCompanyId) return;
    _selectedCompanyId = id;
    notifyListeners();
    if (id == null) {
      _clearFilterPages();
      _holidays = const [];
      _listStatus = DataUiStatus.initial;
      notifyListeners();
      return;
    }
    await _loadCompanyData();
  }

  Future<void> selectLocation(int? id) async {
    if (id == _selectedLocationId) return;
    _selectedLocationId = id;
    _selectedDepartmentId = null;
    _selectedDesignationId = null;
    _selectedEmployeeId = null;
    notifyListeners();
    await _reloadDependentFilterOptions(
      department: true,
      designation: true,
      employee: true,
    );
    await fetchHolidays(force: true);
  }

  Future<void> selectDepartment(int? id) async {
    if (id == _selectedDepartmentId) return;
    _selectedDepartmentId = id;
    _selectedDesignationId = null;
    _selectedEmployeeId = null;
    notifyListeners();
    await _reloadDependentFilterOptions(designation: true, employee: true);
    await fetchHolidays(force: true);
  }

  Future<void> selectDesignation(int? id) async {
    _selectedDesignationId = id;
    notifyListeners();
    await fetchHolidays(force: true);
  }

  Future<void> selectEmployee(String? id) async {
    _selectedEmployeeId = id;
    notifyListeners();
    await fetchHolidays(force: true);
  }

  Future<void> _reloadDependentFilterOptions({
    bool department = false,
    bool designation = false,
    bool employee = false,
  }) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    try {
      final result = await _repository.fetchEmployeeHolidayUtils(
        companyId: companyId,
        locationId: _selectedLocationId,
        departmentId: _selectedDepartmentId,
        department: department,
        designation: designation,
        employee: employee,
      );
      _applyFilterResult(result);
      notifyListeners();
    } catch (_) {
      // A filter option failure is non-fatal; preserve the current pages.
    }
  }

  Future<void> searchFilterEntity(
    HolidayFormEntity entity,
    String query,
  ) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    _filterSearch[entity] = query;
    try {
      final result = await _fetchEntityUtils(
        entity: entity,
        companyId: companyId,
        locationId: _selectedLocationId,
        departmentId: _selectedDepartmentId,
        search: query,
      );
      _setFilterPage(entity, _pageFromResult(entity, result));
      notifyListeners();
    } catch (_) {
      // A filter option failure is non-fatal; preserve the current page.
    }
  }

  Future<void> loadMoreFilterEntity(HolidayFormEntity entity) async {
    final companyId = _selectedCompanyId;
    final page = _filterPage(entity);
    if (companyId == null ||
        !page.hasMore ||
        (_filterLoadingMore[entity] ?? false)) {
      return;
    }
    _filterLoadingMore[entity] = true;
    notifyListeners();
    try {
      final result = await _fetchEntityUtils(
        entity: entity,
        companyId: companyId,
        locationId: _selectedLocationId,
        departmentId: _selectedDepartmentId,
        search: _filterSearch[entity] ?? '',
        pageParams: page.nextPageQueryParams,
      );
      _appendFilterPage(entity, _pageFromResult(entity, result));
    } catch (_) {
      // Keep the already-loaded options when an incremental page fails.
    } finally {
      _filterLoadingMore[entity] = false;
      notifyListeners();
    }
  }

  Future<void> resetFilters() async {
    _search = null;
    _selectedCompanyId = _companies.firstOrNull?.id;
    await _loadCompanyData();
  }

  Future<void> handleSearch(String query) async {
    _search = query.trim().isEmpty ? null : query.trim();
    await fetchHolidays(force: true);
  }

  Future<void> fetchHolidays({int? page, bool force = false}) async {
    final restoredPage = _takeRestoredPage();
    if (page == null && restoredPage != null && restoredPage != 1) {
      await fetchHolidays(force: force, page: restoredPage);
      // The data may have shrunk since the page was left.
      if (_listStatus == DataUiStatus.error) {
        await fetchHolidays(force: force, page: 1);
      }
      return;
    }
    if (!force && _listStatus == DataUiStatus.loading) return;
    _listStatus = DataUiStatus.loading;
    _listError = null;
    notifyListeners();
    try {
      final response = await _repository.fetchEmployeeHolidays(
        companyId: _selectedCompanyId,
        locationId: _selectedLocationId,
        departmentId: _selectedDepartmentId,
        designationId: _selectedDesignationId,
        employeeId: _selectedEmployeeId,
        page: page,
        search: _search,
        pageSize: _pageSize,
      );
      _holidays = response.results;
      _currentPage = response.currentPage;
      _totalPages = response.totalPages;
      _listStatus = _holidays.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (error) {
      _listStatus = DataUiStatus.error;
      _listError = error.message ?? 'Failed to load employee holidays';
    } catch (_) {
      _listStatus = DataUiStatus.error;
      _listError = 'Network error. Please check your connection and try again.';
    }
    notifyListeners();
  }

  Future<void> goToFirstPage() => fetchHolidays(page: 1, force: true);
  Future<void> goToPreviousPage() =>
      fetchHolidays(page: (_currentPage ?? 2) - 1, force: true);
  Future<void> goToNextPage() =>
      fetchHolidays(page: (_currentPage ?? 0) + 1, force: true);
  Future<void> goToLastPage() => fetchHolidays(page: _totalPages, force: true);
  Future<void> jumpToPage(int page) => fetchHolidays(page: page, force: true);

  Future<void> changePageSize(int pageSize) async {
    if (_pageSize == pageSize) return;
    _pageSize = pageSize;
    notifyListeners();
    await fetchHolidays(page: 1, force: true);
  }

  Future<bool> createHoliday(Map<String, dynamic> data) async => _mutate(
    () => _repository.createEmployeeHoliday(data),
    success: 'Employee holiday created successfully',
    failure: 'Failed to create employee holiday',
  );

  Future<bool> updateHoliday(int id, Map<String, dynamic> data) async =>
      _mutate(
        () => _repository.updateEmployeeHoliday(id, data),
        success: 'Employee holiday updated successfully',
        failure: 'Failed to update employee holiday',
      );

  Future<bool> deleteHoliday(int id) async => _mutate(
    () => _repository.deleteEmployeeHoliday(id),
    success: 'Employee holiday deleted successfully',
    failure: 'Failed to delete employee holiday',
  );

  Future<bool> _mutate(
    Future<Object?> Function() operation, {
    required String success,
    required String failure,
  }) async {
    try {
      await operation();
      CustomToast.showToast(success, type: ToastType.success);
      await fetchHolidays(force: true);
      return true;
    } on ApiException catch (error) {
      CustomToast.showToast(error.message ?? failure, type: ToastType.error);
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    return false;
  }

  Future<void> fetchHistory(int id, {bool force = false}) async {
    if (!force && _historyStatus == DataUiStatus.loading) return;
    _historyStatus = DataUiStatus.loading;
    _historyError = null;
    notifyListeners();
    try {
      _history = await _repository.fetchEmployeeHolidayHistory(id);
      _historyStatus = _history!.history.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (error) {
      _historyStatus = DataUiStatus.error;
      _historyError =
          error.message ?? 'Failed to load employee holiday history';
    } catch (_) {
      _historyStatus = DataUiStatus.error;
      _historyError =
          'Network error. Please check your connection and try again.';
    }
    notifyListeners();
  }

  Future<void> loadFormOptions({
    required int companyId,
    int? locationId,
    int? departmentId,
    bool includeLocations = true,
  }) async {
    for (final entity in HolidayFormEntity.values) {
      _formLoading[entity] = true;
      _formSearch[entity] = '';
    }
    notifyListeners();
    try {
      final result = await _repository.fetchEmployeeHolidayUtils(
        companyId: companyId,
        locationId: locationId,
        departmentId: departmentId,
        location: includeLocations,
        department: true,
        designation: true,
        employee: true,
      );
      if (includeLocations) {
        _formLocations = result.locations ?? UtilsPaginatedList.initial();
      }
      _formDepartments = result.departments ?? UtilsPaginatedList.initial();
      _formDesignations = result.designations ?? UtilsPaginatedList.initial();
      _formEmployees = result.employees ?? UtilsPaginatedList.initial();
    } catch (_) {
      _formLocations = UtilsPaginatedList.initial();
      _formDepartments = UtilsPaginatedList.initial();
      _formDesignations = UtilsPaginatedList.initial();
      _formEmployees = UtilsPaginatedList.initial();
    } finally {
      _formLoading.clear();
      notifyListeners();
    }
  }

  Future<void> reloadFormDependents({
    required int companyId,
    int? locationId,
    int? departmentId,
    required bool includeDepartment,
  }) async {
    final requested = <HolidayFormEntity>{
      if (includeDepartment) HolidayFormEntity.department,
      HolidayFormEntity.designation,
      HolidayFormEntity.employee,
    };
    for (final entity in requested) {
      _formLoading[entity] = true;
      _formSearch[entity] = '';
    }
    notifyListeners();
    try {
      final result = await _repository.fetchEmployeeHolidayUtils(
        companyId: companyId,
        locationId: locationId,
        departmentId: departmentId,
        department: includeDepartment,
        designation: true,
        employee: true,
      );
      if (includeDepartment) {
        _formDepartments = result.departments ?? UtilsPaginatedList.initial();
      }
      _formDesignations = result.designations ?? UtilsPaginatedList.initial();
      _formEmployees = result.employees ?? UtilsPaginatedList.initial();
    } catch (_) {
      if (includeDepartment) {
        _formDepartments = UtilsPaginatedList.initial();
      }
      _formDesignations = UtilsPaginatedList.initial();
      _formEmployees = UtilsPaginatedList.initial();
    } finally {
      for (final entity in requested) {
        _formLoading[entity] = false;
      }
      notifyListeners();
    }
  }

  Future<void> searchFormEntity({
    required HolidayFormEntity entity,
    required int companyId,
    int? locationId,
    int? departmentId,
    required String query,
  }) async {
    _formSearch[entity] = query;
    _formLoading[entity] = true;
    notifyListeners();
    try {
      final result = await _fetchEntityUtils(
        entity: entity,
        companyId: companyId,
        locationId: locationId,
        departmentId: departmentId,
        search: query,
      );
      _setFormPage(entity, _pageFromResult(entity, result));
    } catch (_) {
      _setFormPage(entity, _emptyPage(entity));
    } finally {
      _formLoading[entity] = false;
      notifyListeners();
    }
  }

  Future<void> loadMoreFormEntity({
    required HolidayFormEntity entity,
    required int companyId,
    int? locationId,
    int? departmentId,
  }) async {
    final page = _formPage(entity);
    if (!page.hasMore || (_formLoadingMore[entity] ?? false)) return;
    _formLoadingMore[entity] = true;
    notifyListeners();
    try {
      final result = await _fetchEntityUtils(
        entity: entity,
        companyId: companyId,
        locationId: locationId,
        departmentId: departmentId,
        search: _formSearch[entity] ?? '',
        pageParams: page.nextPageQueryParams,
      );
      _appendFormPage(entity, _pageFromResult(entity, result));
    } catch (_) {
      // Keep the already-loaded options when an incremental page fails.
    } finally {
      _formLoadingMore[entity] = false;
      notifyListeners();
    }
  }

  Future<EmployeeHolidayUtilsResponse> _fetchEntityUtils({
    required HolidayFormEntity entity,
    required int companyId,
    int? locationId,
    int? departmentId,
    String search = '',
    Map<String, dynamic>? pageParams,
  }) {
    return _repository.fetchEmployeeHolidayUtils(
      companyId: companyId,
      locationId: locationId,
      departmentId: departmentId,
      location: entity == HolidayFormEntity.location,
      department: entity == HolidayFormEntity.department,
      designation: entity == HolidayFormEntity.designation,
      employee: entity == HolidayFormEntity.employee,
      locationSearch: entity == HolidayFormEntity.location ? search : null,
      departmentSearch: entity == HolidayFormEntity.department ? search : null,
      designationSearch: entity == HolidayFormEntity.designation
          ? search
          : null,
      employeeSearch: entity == HolidayFormEntity.employee ? search : null,
      locationPageParams: entity == HolidayFormEntity.location
          ? pageParams
          : null,
      departmentPageParams: entity == HolidayFormEntity.department
          ? pageParams
          : null,
      designationPageParams: entity == HolidayFormEntity.designation
          ? pageParams
          : null,
      employeePageParams: entity == HolidayFormEntity.employee
          ? pageParams
          : null,
    );
  }

  UtilsPaginatedList<dynamic> _pageFromResult(
    HolidayFormEntity entity,
    EmployeeHolidayUtilsResponse result,
  ) => switch (entity) {
    HolidayFormEntity.location =>
      result.locations ?? UtilsPaginatedList<HolidayLocationModel>.initial(),
    HolidayFormEntity.department =>
      result.departments ??
          UtilsPaginatedList<HolidayDepartmentModel>.initial(),
    HolidayFormEntity.designation =>
      result.designations ??
          UtilsPaginatedList<HolidayDesignationModel>.initial(),
    HolidayFormEntity.employee =>
      result.employees ??
          UtilsPaginatedList<HolidayEmployeeOptionModel>.initial(),
  };

  UtilsPaginatedList<dynamic> _emptyPage(HolidayFormEntity entity) =>
      switch (entity) {
        HolidayFormEntity.location =>
          UtilsPaginatedList<HolidayLocationModel>.initial(),
        HolidayFormEntity.department =>
          UtilsPaginatedList<HolidayDepartmentModel>.initial(),
        HolidayFormEntity.designation =>
          UtilsPaginatedList<HolidayDesignationModel>.initial(),
        HolidayFormEntity.employee =>
          UtilsPaginatedList<HolidayEmployeeOptionModel>.initial(),
      };

  UtilsPaginatedList<dynamic> _filterPage(HolidayFormEntity entity) =>
      switch (entity) {
        HolidayFormEntity.location => _locations,
        HolidayFormEntity.department => _departments,
        HolidayFormEntity.designation => _designations,
        HolidayFormEntity.employee => _employees,
      };

  UtilsPaginatedList<dynamic> _formPage(HolidayFormEntity entity) =>
      switch (entity) {
        HolidayFormEntity.location => _formLocations,
        HolidayFormEntity.department => _formDepartments,
        HolidayFormEntity.designation => _formDesignations,
        HolidayFormEntity.employee => _formEmployees,
      };

  void _setFilterPage(HolidayFormEntity entity, dynamic page) {
    switch (entity) {
      case HolidayFormEntity.location:
        _locations = page as UtilsPaginatedList<HolidayLocationModel>;
      case HolidayFormEntity.department:
        _departments = page as UtilsPaginatedList<HolidayDepartmentModel>;
      case HolidayFormEntity.designation:
        _designations = page as UtilsPaginatedList<HolidayDesignationModel>;
      case HolidayFormEntity.employee:
        _employees = page as UtilsPaginatedList<HolidayEmployeeOptionModel>;
    }
  }

  void _setFormPage(HolidayFormEntity entity, dynamic page) {
    switch (entity) {
      case HolidayFormEntity.location:
        _formLocations = page as UtilsPaginatedList<HolidayLocationModel>;
      case HolidayFormEntity.department:
        _formDepartments = page as UtilsPaginatedList<HolidayDepartmentModel>;
      case HolidayFormEntity.designation:
        _formDesignations = page as UtilsPaginatedList<HolidayDesignationModel>;
      case HolidayFormEntity.employee:
        _formEmployees = page as UtilsPaginatedList<HolidayEmployeeOptionModel>;
    }
  }

  void _appendFilterPage(
    HolidayFormEntity entity,
    UtilsPaginatedList<dynamic> page,
  ) {
    switch (entity) {
      case HolidayFormEntity.location:
        _locations = _locations.appendPage(
          page as UtilsPaginatedList<HolidayLocationModel>,
        );
      case HolidayFormEntity.department:
        _departments = _departments.appendPage(
          page as UtilsPaginatedList<HolidayDepartmentModel>,
        );
      case HolidayFormEntity.designation:
        _designations = _designations.appendPage(
          page as UtilsPaginatedList<HolidayDesignationModel>,
        );
      case HolidayFormEntity.employee:
        _employees = _employees.appendPage(
          page as UtilsPaginatedList<HolidayEmployeeOptionModel>,
        );
    }
  }

  void _appendFormPage(
    HolidayFormEntity entity,
    UtilsPaginatedList<dynamic> page,
  ) {
    switch (entity) {
      case HolidayFormEntity.location:
        _formLocations = _formLocations.appendPage(
          page as UtilsPaginatedList<HolidayLocationModel>,
        );
      case HolidayFormEntity.department:
        _formDepartments = _formDepartments.appendPage(
          page as UtilsPaginatedList<HolidayDepartmentModel>,
        );
      case HolidayFormEntity.designation:
        _formDesignations = _formDesignations.appendPage(
          page as UtilsPaginatedList<HolidayDesignationModel>,
        );
      case HolidayFormEntity.employee:
        _formEmployees = _formEmployees.appendPage(
          page as UtilsPaginatedList<HolidayEmployeeOptionModel>,
        );
    }
  }

  void _clearFilterPages() {
    _locations = UtilsPaginatedList.initial();
    _departments = UtilsPaginatedList.initial();
    _designations = UtilsPaginatedList.initial();
    _employees = UtilsPaginatedList.initial();
  }

  Future<EmployeeHolidayBulkResult?> submitBulkUpdate(
    List<HolidayEmployeeOptionModel> employees,
    List<String> days,
  ) async {
    if (_isBulkUpdating) return null;
    _isBulkUpdating = true;
    _bulkResult = null;
    notifyListeners();
    try {
      final result = await _repository.bulkUpdateEmployeeHolidays({
        'employees': employees
            .map(
              (employee) => {
                'employee': employee.employeeId,
                'holiday_days': days,
              },
            )
            .toList(growable: false),
      });
      _bulkResult = result;
      CustomToast.showToast(
        result.failed == 0
            ? '${result.successful} employee holidays updated successfully'
            : '${result.successful} succeeded, ${result.failed} failed',
        type: result.failed == 0 ? ToastType.success : ToastType.warning,
      );
      await fetchHolidays(force: true);
      return result;
    } on ApiException catch (error) {
      CustomToast.showToast(
        error.message ?? 'Failed to bulk update employee holidays',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    } finally {
      _isBulkUpdating = false;
      notifyListeners();
    }
    return null;
  }
  // ── Back navigation ───────────────────────────────────────────────────────

  /// The page the list was on, used once by the first list fetch after a
  /// restore (a page that no longer exists falls back to the first).
  int? _restoredPage;

  int? _takeRestoredPage() {
    final page = _restoredPage;
    _restoredPage = null;
    return page;
  }

  @override
  Map<String, Object?>? captureNavigationState() {
    return {
      'page': _currentPage ?? _restoredPage,
      'company': _selectedCompanyId,
      'location': _selectedLocationId,
      'department': _selectedDepartmentId,
      'designation': _selectedDesignationId,
      'employee': _selectedEmployeeId,
      'search': _search,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as int?;
    _selectedLocationId = state['location'] as int?;
    _selectedDepartmentId = state['department'] as int?;
    _selectedDesignationId = state['designation'] as int?;
    _selectedEmployeeId = state['employee'] as String?;
    _search = state['search'] as String?;
    _restoredPage = state['page'] as int?;
    notifyListeners();
  }

  void resetDataAndState() {
    _restoredPage = null;
    _utilsStatus = DataUiStatus.initial;
    _listStatus = DataUiStatus.initial;
    _historyStatus = DataUiStatus.initial;
    _utilsError = null;
    _listError = null;
    _historyError = null;
    _companies = const [];
    _dayChoices = const {};
    _selectedCompanyId = null;
    _selectedLocationId = null;
    _selectedDepartmentId = null;
    _selectedDesignationId = null;
    _selectedEmployeeId = null;
    _clearFilterPages();
    _filterLoadingMore.clear();
    _filterSearch.clear();
    _holidays = const [];
    _currentPage = null;
    _totalPages = null;
    _search = null;
    _history = null;
    _formLocations = UtilsPaginatedList.initial();
    _formDepartments = UtilsPaginatedList.initial();
    _formDesignations = UtilsPaginatedList.initial();
    _formEmployees = UtilsPaginatedList.initial();
    _formLoading.clear();
    _formLoadingMore.clear();
    _formSearch.clear();
    _bulkResult = null;
    _isBulkUpdating = false;
    _hasViewPermission = false;
    _hasCreatePermission = false;
    _hasUpdatePermission = false;
    _hasDeletePermission = false;
    _hasAuditViewPermission = false;
    _hasAuditViewModelPermission = false;
    _actionPermissionStatus = DataUiStatus.initial;
    notifyListeners();
  }
}
