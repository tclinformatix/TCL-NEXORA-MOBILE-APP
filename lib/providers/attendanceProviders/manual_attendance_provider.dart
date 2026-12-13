import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../models/attendance/manual_attendance_models.dart';
import '../../models/permission_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/attendanceRepositories/manual_attendance_repository.dart';
import '../../services/download_manager.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../../routes/navigation_restorable.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

class ManualAttendanceProvider extends SafeChangeNotifier
    implements NavigationRestorable {
  final ManualAttendanceRepository _repository;

  ManualAttendanceProvider({required ManualAttendanceRepository repository})
    : _repository = repository;

  // ── Permissions ───────────────────────────────────────────────────────────

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;
  bool _hasUpdatePermission = false;
  bool _hasAuditViewModelPermission = false;
  bool _hasBulkUploadPermission = false;

  DataUiStatus get permissionStatus => _permissionStatus;
  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;
  bool get hasUpdatePermission => _hasUpdatePermission;
  bool get hasAuditViewModelPermission => _hasAuditViewModelPermission;
  bool get hasBulkUploadPermission => _hasBulkUploadPermission;

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();

    final permissionProvider = context.read<PermissionsProvider>();

    final results = await permissionProvider.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(
          PermissionFeature.manualAttendance,
          PermissionAction.view,
        ),
        PermissionCheckRequest(
          PermissionFeature.manualAttendance,
          PermissionAction.create,
        ),
        PermissionCheckRequest(
          PermissionFeature.manualAttendance,
          PermissionAction.update,
        ),
        PermissionCheckRequest(
          PermissionFeature.manualAttendance,
          PermissionAction.auditViewModel,
        ),
        PermissionCheckRequest(
          PermissionFeature.manualAttendance,
          PermissionAction.bulkUpload,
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
          break;
        case PermissionAction.create:
          _hasCreatePermission = result.allowed;
          break;
        case PermissionAction.update:
          _hasUpdatePermission = result.allowed;
          break;
        case PermissionAction.auditViewModel:
          _hasAuditViewModelPermission = result.allowed;
          break;
        case PermissionAction.bulkUpload:
          _hasBulkUploadPermission = result.allowed;
          break;
      }
    }

    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  // ── Statuses / errors ─────────────────────────────────────────────────────

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  DataUiStatus _listStatus = DataUiStatus.initial;

  String? _utilsError;
  String? _listError;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get listStatus => _listStatus;

  String? get utilsError => _utilsError;
  String? get listError => _listError;

  // ── Company (filter) ──────────────────────────────────────────────────────

  List<ManualAttendanceCompanyModel> _companies = const [];
  int? _selectedCompanyId;

  List<ManualAttendanceCompanyModel> get filterCompanies => _companies;
  int? get selectedCompanyId => _selectedCompanyId;

  ManualAttendanceCompanyModel? get selectedCompany {
    final id = _selectedCompanyId;
    if (id == null) return null;
    for (final c in _companies) {
      if (c.id == id) return c;
    }
    return null;
  }

  // ── Static choice maps ───────────────────────────────────────────────────

  Map<String, String> _statusChoices = const {};
  Map<String, String> get statusChoices => _statusChoices;

  // ── Filter locations (single-select, paginated) ──────────────────────────

  UtilsPaginatedList<ManualAttendanceLocationModel> _filterLocationsPage =
      UtilsPaginatedList.initial();
  bool _filterLocationsLoadingMore = false;
  String _filterLocationSearch = '';
  int? _selectedLocationId;

  List<ManualAttendanceLocationModel> get filterLocations =>
      _filterLocationsPage.results;
  bool get filterLocationsHasMore => _filterLocationsPage.hasMore;
  bool get filterLocationsLoadingMore => _filterLocationsLoadingMore;
  int? get selectedLocationId => _selectedLocationId;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedLocationId != null ? 1 : 0) +
      (_selectedDepartmentId != null ? 1 : 0) +
      (_selectedEmployeeId != null ? 1 : 0) +
      (_selectedStatus != null ? 1 : 0);

  // ── Filter departments (single-select, paginated, scoped to location) ────

  UtilsPaginatedList<ManualAttendanceDepartmentModel> _filterDepartmentsPage =
      UtilsPaginatedList.initial();
  bool _filterDepartmentsLoadingMore = false;
  String _filterDepartmentSearch = '';
  int? _selectedDepartmentId;

  List<ManualAttendanceDepartmentModel> get filterDepartments =>
      _filterDepartmentsPage.results;
  bool get filterDepartmentsHasMore => _filterDepartmentsPage.hasMore;
  bool get filterDepartmentsLoadingMore => _filterDepartmentsLoadingMore;
  int? get selectedDepartmentId => _selectedDepartmentId;

  // ── Filter employees (single-select, paginated) ─────────────────────────

  UtilsPaginatedList<ManualAttendanceEmployeeRefModel> _filterEmployeesPage =
      UtilsPaginatedList.initial();
  bool _filterEmployeesLoadingMore = false;
  String _filterEmployeeSearch = '';
  String? _selectedEmployeeId;

  List<ManualAttendanceEmployeeRefModel> get filterEmployees =>
      _filterEmployeesPage.results;
  bool get filterEmployeesHasMore => _filterEmployeesPage.hasMore;
  bool get filterEmployeesLoadingMore => _filterEmployeesLoadingMore;
  String? get selectedEmployeeId => _selectedEmployeeId;

  // ── Status / date filters ────────────────────────────────────────────────

  String? _selectedStatus;
  DateTime _selectedDate = DateTime.now();
  String? _searchQuery;

  String? get selectedStatus => _selectedStatus;
  DateTime get selectedDate => _selectedDate;

  // ── List data ────────────────────────────────────────────────────────────

  List<ManualAttendanceListItemModel> _items = const [];
  List<ManualAttendanceListItemModel> get items => _items;

  int _totalEmployees = 0;
  int get totalEmployees => _totalEmployees;

  int? _currentPage;
  int? _totalPages;
  int _pageSize = 20;
  int? get currentPage => _currentPage;
  int? get totalPages => _totalPages;
  int get pageSize => _pageSize;

  bool get canGoPrevious => _currentPage != null && _currentPage! > 1;
  bool get canGoNext =>
      _currentPage != null &&
      _totalPages != null &&
      _currentPage! < _totalPages!;

  // ── Form (create/update) entities ────────────────────────────────────────
  //
  // The create form needs an employee picker and (for the "on leave" status)
  // a leave-policy picker, both scoped to the currently-selected company.
  // Kept as their own state rather than reusing the filter lists so opening
  // the form never mutates what the list screen is filtered to.

  UtilsPaginatedList<ManualAttendanceEmployeeRefModel> _formEmployeesPage =
      UtilsPaginatedList.initial();
  bool _formEmployeesLoading = false;
  bool _formEmployeesLoadingMore = false;
  String _formEmployeeSearch = '';

  UtilsPaginatedList<ManualAttendanceLeavePolicyModel> _formLeavePoliciesPage =
      UtilsPaginatedList.initial();
  bool _formLeavePoliciesLoading = false;
  bool _formLeavePoliciesLoadingMore = false;

  List<ManualAttendanceEmployeeRefModel> get formEmployees =>
      _formEmployeesPage.results;
  bool get formEmployeesLoading => _formEmployeesLoading;
  bool get formEmployeesHasMore => _formEmployeesPage.hasMore;
  bool get formEmployeesLoadingMore => _formEmployeesLoadingMore;

  List<ManualAttendanceLeavePolicyModel> get formLeavePolicies =>
      _formLeavePoliciesPage.results;
  bool get formLeavePoliciesLoading => _formLeavePoliciesLoading;
  bool get formLeavePoliciesHasMore => _formLeavePoliciesPage.hasMore;
  bool get formLeavePoliciesLoadingMore => _formLeavePoliciesLoadingMore;

  // ── Bulk update form ─────────────────────────────────────────────────────
  //
  // The bulk-update modal has its own company/location/department selection
  // (kept in the modal's local state) plus a multi-select employee picker.
  // Only the paginated option lists + loading flags live here; the fetch
  // methods take company/location/department ids explicitly so the modal can
  // target a company other than the one the list screen is filtered to.

  UtilsPaginatedList<ManualAttendanceLocationModel> _bulkLocationsPage =
      UtilsPaginatedList.initial();
  UtilsPaginatedList<ManualAttendanceDepartmentModel> _bulkDepartmentsPage =
      UtilsPaginatedList.initial();
  bool _bulkLocationsLoading = false;
  bool _bulkDepartmentsLoading = false;

  UtilsPaginatedList<ManualAttendanceEmployeeRefModel> _bulkEmployeesPage =
      UtilsPaginatedList.initial();
  bool _bulkEmployeesLoading = false;
  bool _bulkEmployeesLoadingMore = false;
  String _bulkEmployeeSearch = '';

  DataUiStatus _bulkUpdateStatus = DataUiStatus.initial;
  String? _bulkUpdateError;
  ManualAttendanceBulkUpdateResult? _lastBulkUpdateResult;

  List<ManualAttendanceLocationModel> get bulkLocations =>
      _bulkLocationsPage.results;
  List<ManualAttendanceDepartmentModel> get bulkDepartments =>
      _bulkDepartmentsPage.results;
  bool get bulkLocationsLoading => _bulkLocationsLoading;
  bool get bulkDepartmentsLoading => _bulkDepartmentsLoading;

  List<ManualAttendanceEmployeeRefModel> get bulkEmployees =>
      _bulkEmployeesPage.results;
  bool get bulkEmployeesLoading => _bulkEmployeesLoading;
  bool get bulkEmployeesHasMore => _bulkEmployeesPage.hasMore;
  bool get bulkEmployeesLoadingMore => _bulkEmployeesLoadingMore;

  bool get isBulkUpdating => _bulkUpdateStatus == DataUiStatus.loading;
  String? get bulkUpdateError => _bulkUpdateError;
  ManualAttendanceBulkUpdateResult? get lastBulkUpdateResult =>
      _lastBulkUpdateResult;

  /// Initial load for the bulk-update modal: location + department + employee
  /// lists in a **single** utils call, scoped to [companyId]. The employee
  /// list is also scoped to [date] (see the [fetchUtils] `date` param).
  Future<void> loadBulkForm({
    required int companyId,
    required String date,
  }) async {
    _bulkEmployeeSearch = '';
    _bulkLocationsPage = UtilsPaginatedList.initial();
    _bulkDepartmentsPage = UtilsPaginatedList.initial();
    _bulkEmployeesPage = UtilsPaginatedList.initial();
    _bulkLocationsLoading = true;
    _bulkDepartmentsLoading = true;
    _bulkEmployeesLoading = true;
    notifyListeners();

    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        location: true,
        department: true,
        employee: true,
        date: date,
      );
      _bulkLocationsPage = result.locations ?? UtilsPaginatedList.initial();
      _bulkDepartmentsPage = result.departments ?? UtilsPaginatedList.initial();
      _bulkEmployeesPage = result.employees ?? UtilsPaginatedList.initial();
    } catch (_) {
      // Non-fatal: the dropdowns just show no options.
    } finally {
      _bulkLocationsLoading = false;
      _bulkDepartmentsLoading = false;
      _bulkEmployeesLoading = false;
      notifyListeners();
    }
  }

  /// Location changed — re-fetch the department + employee lists scoped to
  /// [locationId] (employees also carry [date]) in a single utils call.
  Future<void> reloadBulkFormForLocation({
    required int companyId,
    int? locationId,
    required String date,
  }) async {
    _bulkEmployeeSearch = '';
    _bulkDepartmentsPage = UtilsPaginatedList.initial();
    _bulkEmployeesPage = UtilsPaginatedList.initial();
    _bulkDepartmentsLoading = true;
    _bulkEmployeesLoading = true;
    notifyListeners();

    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        department: true,
        employee: true,
        locationId: locationId,
        date: date,
      );
      _bulkDepartmentsPage = result.departments ?? UtilsPaginatedList.initial();
      _bulkEmployeesPage = result.employees ?? UtilsPaginatedList.initial();
    } catch (_) {
      // Non-fatal.
    } finally {
      _bulkDepartmentsLoading = false;
      _bulkEmployeesLoading = false;
      notifyListeners();
    }
  }

  /// Re-fetches a fresh first page of employees scoped to company + location
  /// + department + [date]. [search] `null` keeps the current search text,
  /// `''` clears it, any other value applies it. Used on department change,
  /// start-date change, and search.
  Future<void> reloadBulkFormEmployees({
    required int companyId,
    int? locationId,
    int? departmentId,
    required String date,
    String? search,
  }) async {
    if (search != null) _bulkEmployeeSearch = search;
    final effectiveSearch = _bulkEmployeeSearch;
    _bulkEmployeesPage = UtilsPaginatedList.initial();
    _bulkEmployeesLoading = true;
    notifyListeners();

    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        employee: true,
        locationId: locationId,
        departmentId: departmentId,
        date: date,
        employeeSearch: effectiveSearch.isEmpty ? null : effectiveSearch,
      );
      _bulkEmployeesPage = result.employees ?? UtilsPaginatedList.initial();
    } catch (_) {
      // Non-fatal.
    } finally {
      _bulkEmployeesLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadMoreBulkFormEmployees({
    required int companyId,
    int? locationId,
    int? departmentId,
    required String date,
  }) async {
    if (_bulkEmployeesLoadingMore || !_bulkEmployeesPage.hasMore) return;

    _bulkEmployeesLoadingMore = true;
    notifyListeners();

    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        employee: true,
        locationId: locationId,
        departmentId: departmentId,
        date: date,
        employeeSearch: _bulkEmployeeSearch.isEmpty
            ? null
            : _bulkEmployeeSearch,
        pageParams: _bulkEmployeesPage.nextPageQueryParams,
      );
      final page =
          result.employees ??
          UtilsPaginatedList<ManualAttendanceEmployeeRefModel>.initial();
      _bulkEmployeesPage = _bulkEmployeesPage.appendPage(page);
    } catch (_) {
      // Non-fatal.
    } finally {
      _bulkEmployeesLoadingMore = false;
      notifyListeners();
    }
  }

  Future<ManualAttendanceBulkUpdateResult?> submitBulkUpdate(
    Map<String, dynamic> data,
  ) async {
    _bulkUpdateStatus = DataUiStatus.loading;
    _bulkUpdateError = null;
    _lastBulkUpdateResult = null;
    notifyListeners();

    try {
      final result = await _repository.bulkUpdate(data);
      _lastBulkUpdateResult = result;
      _bulkUpdateStatus = DataUiStatus.loaded;
      notifyListeners();

      final applied = result.totalCreated + result.totalUpdated;
      if (result.hasErrors) {
        CustomToast.showToast(
          'Bulk update finished: $applied applied, '
          '${result.errors.isNotEmpty ? result.errors.length : result.errorsCount} failed',
          type: ToastType.warning,
        );
      } else {
        CustomToast.showToast(
          result.message ??
              'Bulk update complete: ${result.totalUpdated} updated, '
                  '${result.totalCreated} created',
          type: ToastType.success,
        );
      }

      await fetchList(page: _currentPage);
      return result;
    } on ApiException catch (e) {
      _bulkUpdateStatus = DataUiStatus.error;
      _bulkUpdateError = e.message ?? 'Bulk update failed';
      notifyListeners();
      CustomToast.showToast(_bulkUpdateError!, type: ToastType.error);
      return null;
    } catch (_) {
      _bulkUpdateStatus = DataUiStatus.error;
      _bulkUpdateError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
      CustomToast.showToast(_bulkUpdateError!, type: ToastType.error);
      return null;
    }
  }

  void resetBulkUpdateState() {
    _bulkLocationsPage = UtilsPaginatedList.initial();
    _bulkDepartmentsPage = UtilsPaginatedList.initial();
    _bulkLocationsLoading = false;
    _bulkDepartmentsLoading = false;
    _bulkEmployeesPage = UtilsPaginatedList.initial();
    _bulkEmployeesLoading = false;
    _bulkEmployeesLoadingMore = false;
    _bulkEmployeeSearch = '';
    _bulkUpdateStatus = DataUiStatus.initial;
    _bulkUpdateError = null;
    _lastBulkUpdateResult = null;
    notifyListeners();
  }

  // ── Bulk upload ──────────────────────────────────────────────────────────

  DataUiStatus _templateDownloadStatus = DataUiStatus.initial;
  DataUiStatus _bulkUploadStatus = DataUiStatus.initial;
  String? _bulkUploadError;
  ManualAttendanceBulkUploadResult? _lastBulkUploadResult;
  PlatformFile? _selectedBulkFile;

  bool get isTemplateDownloading =>
      _templateDownloadStatus == DataUiStatus.loading;
  bool get isBulkUploading => _bulkUploadStatus == DataUiStatus.loading;
  String? get bulkUploadError => _bulkUploadError;
  ManualAttendanceBulkUploadResult? get lastBulkUploadResult =>
      _lastBulkUploadResult;
  PlatformFile? get selectedBulkFile => _selectedBulkFile;

  // ── Utils / company selection ────────────────────────────────────────────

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
      final staticUtils = await _repository.fetchUtils(static_: true);
      _companies = staticUtils.companies;
      _statusChoices = staticUtils.statusChoices;

      if (_selectedCompanyId == null && _companies.isNotEmpty) {
        _selectedCompanyId = _companies.first.id;
      }

      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();

      if (_selectedCompanyId != null) {
        await _loadCompanyScopedData();
      }
    } on ApiException catch (e) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load companies';
      notifyListeners();
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> _loadCompanyScopedData() async {
    await _fetchScopedFilterOptions(
      locations: true,
      departments: true,
      employees: true,
    );
    await fetchList();
  }

  /// Fetches the requested filter option lists in a **single** utils call
  /// (the endpoint returns every flag's data at once), scoped to the
  /// currently-selected company and location. Used for the initial
  /// company-scoped load and whenever the location changes — the per-list
  /// `_fetchFilter*` methods are only for a single list's search / load-more.
  Future<void> _fetchScopedFilterOptions({
    bool locations = false,
    bool departments = false,
    bool employees = false,
  }) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;

    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        location: locations,
        department: departments,
        employee: employees,
        locationId: _selectedLocationId,
        locationSearch: locations && _filterLocationSearch.isNotEmpty
            ? _filterLocationSearch
            : null,
        departmentSearch: departments && _filterDepartmentSearch.isNotEmpty
            ? _filterDepartmentSearch
            : null,
        employeeSearch: employees && _filterEmployeeSearch.isNotEmpty
            ? _filterEmployeeSearch
            : null,
      );
      if (locations) {
        _filterLocationsPage = result.locations ?? UtilsPaginatedList.initial();
      }
      if (departments) {
        _filterDepartmentsPage =
            result.departments ?? UtilsPaginatedList.initial();
      }
      if (employees) {
        _filterEmployeesPage = result.employees ?? UtilsPaginatedList.initial();
      }
    } catch (_) {
      // Filter option loading failures are non-fatal.
    } finally {
      notifyListeners();
    }
  }

  Future<void> selectCompany(int? id) async {
    if (id == _selectedCompanyId) return;

    _selectedCompanyId = id;
    _selectedLocationId = null;
    _selectedDepartmentId = null;
    _selectedEmployeeId = null;
    _filterLocationSearch = '';
    _filterDepartmentSearch = '';
    _filterEmployeeSearch = '';
    _filterLocationsPage = UtilsPaginatedList.initial();
    _filterDepartmentsPage = UtilsPaginatedList.initial();
    _filterEmployeesPage = UtilsPaginatedList.initial();
    notifyListeners();

    if (id != null) {
      await _loadCompanyScopedData();
    } else {
      _items = const [];
      _listStatus = DataUiStatus.initial;
      notifyListeners();
    }
  }

  Future<void> resetFilters() async {
    _selectedLocationId = null;
    _selectedDepartmentId = null;
    _selectedEmployeeId = null;
    _selectedStatus = null;
    _selectedDate = DateTime.now();
    _filterLocationSearch = '';
    _filterDepartmentSearch = '';
    _filterEmployeeSearch = '';
    _filterLocationsPage = UtilsPaginatedList.initial();
    _filterDepartmentsPage = UtilsPaginatedList.initial();
    _filterEmployeesPage = UtilsPaginatedList.initial();
    _searchQuery = null;

    final firstCompany = _companies.firstOrNull;
    _selectedCompanyId = firstCompany?.id;
    notifyListeners();

    if (_selectedCompanyId != null) {
      await _loadCompanyScopedData();
    }
  }

  // ── Filter locations ─────────────────────────────────────────────────────

  Future<void> _fetchFilterLocations({
    bool reset = false,
    bool loadMore = false,
  }) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;

    if (loadMore) {
      if (_filterLocationsLoadingMore || !_filterLocationsPage.hasMore) return;
      _filterLocationsLoadingMore = true;
      notifyListeners();
    } else if (reset) {
      _filterLocationsPage = UtilsPaginatedList.initial();
    }

    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        location: true,
        locationSearch: _filterLocationSearch.isEmpty
            ? null
            : _filterLocationSearch,
        pageParams: loadMore ? _filterLocationsPage.nextPageQueryParams : null,
      );
      final page =
          result.locations ??
          UtilsPaginatedList<ManualAttendanceLocationModel>.initial();
      _filterLocationsPage = loadMore
          ? _filterLocationsPage.appendPage(page)
          : page;
    } catch (_) {
      // Filter option loading failures are non-fatal.
    } finally {
      _filterLocationsLoadingMore = false;
      notifyListeners();
    }
  }

  Future<void> selectLocation(int? id) async {
    if (id == _selectedLocationId) return;
    _selectedLocationId = id;
    // Department and employee are both scoped to the selected location — clear
    // their selection/search and re-fetch their options for the new scope.
    _selectedDepartmentId = null;
    _selectedEmployeeId = null;
    _filterDepartmentSearch = '';
    _filterEmployeeSearch = '';
    _filterDepartmentsPage = UtilsPaginatedList.initial();
    _filterEmployeesPage = UtilsPaginatedList.initial();
    notifyListeners();

    await _fetchScopedFilterOptions(departments: true, employees: true);
    await fetchList();
  }

  Future<void> searchFilterLocations(String query) async {
    _filterLocationSearch = query;
    await _fetchFilterLocations(reset: true);
  }

  Future<void> loadMoreFilterLocations() =>
      _fetchFilterLocations(loadMore: true);

  // ── Filter departments ───────────────────────────────────────────────────

  Future<void> _fetchFilterDepartments({
    bool reset = false,
    bool loadMore = false,
  }) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;

    if (loadMore) {
      if (_filterDepartmentsLoadingMore || !_filterDepartmentsPage.hasMore) {
        return;
      }
      _filterDepartmentsLoadingMore = true;
      notifyListeners();
    } else if (reset) {
      _filterDepartmentsPage = UtilsPaginatedList.initial();
    }

    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        department: true,
        locationId: _selectedLocationId,
        departmentSearch: _filterDepartmentSearch.isEmpty
            ? null
            : _filterDepartmentSearch,
        pageParams: loadMore
            ? _filterDepartmentsPage.nextPageQueryParams
            : null,
      );
      final page =
          result.departments ??
          UtilsPaginatedList<ManualAttendanceDepartmentModel>.initial();
      _filterDepartmentsPage = loadMore
          ? _filterDepartmentsPage.appendPage(page)
          : page;
    } catch (_) {
      // Filter option loading failures are non-fatal.
    } finally {
      _filterDepartmentsLoadingMore = false;
      notifyListeners();
    }
  }

  Future<void> selectDepartment(int? id) async {
    if (id == _selectedDepartmentId) return;
    _selectedDepartmentId = id;
    notifyListeners();
    await fetchList();
  }

  Future<void> searchFilterDepartments(String query) async {
    _filterDepartmentSearch = query;
    await _fetchFilterDepartments(reset: true);
  }

  Future<void> loadMoreFilterDepartments() =>
      _fetchFilterDepartments(loadMore: true);

  // ── Filter employees ─────────────────────────────────────────────────────

  Future<void> _fetchFilterEmployees({
    bool reset = false,
    bool loadMore = false,
  }) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;

    if (loadMore) {
      if (_filterEmployeesLoadingMore || !_filterEmployeesPage.hasMore) return;
      _filterEmployeesLoadingMore = true;
      notifyListeners();
    } else if (reset) {
      _filterEmployeesPage = UtilsPaginatedList.initial();
    }

    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        employee: true,
        locationId: _selectedLocationId,
        employeeSearch: _filterEmployeeSearch.isEmpty
            ? null
            : _filterEmployeeSearch,
        pageParams: loadMore ? _filterEmployeesPage.nextPageQueryParams : null,
      );
      final page =
          result.employees ??
          UtilsPaginatedList<ManualAttendanceEmployeeRefModel>.initial();
      _filterEmployeesPage = loadMore
          ? _filterEmployeesPage.appendPage(page)
          : page;
    } catch (_) {
      // Filter option loading failures are non-fatal.
    } finally {
      _filterEmployeesLoadingMore = false;
      notifyListeners();
    }
  }

  Future<void> selectEmployee(String? id) async {
    if (id == _selectedEmployeeId) return;
    _selectedEmployeeId = id;
    notifyListeners();
    await fetchList();
  }

  Future<void> searchFilterEmployees(String query) async {
    _filterEmployeeSearch = query;
    await _fetchFilterEmployees(reset: true);
  }

  Future<void> loadMoreFilterEmployees() =>
      _fetchFilterEmployees(loadMore: true);

  // ── Status / date / search ───────────────────────────────────────────────

  Future<void> selectStatus(String? status) async {
    if (status == _selectedStatus) return;
    _selectedStatus = status;
    notifyListeners();
    await fetchList();
  }

  Future<void> selectDate(DateTime date) async {
    final normalized = DateTime(date.year, date.month, date.day);
    if (normalized ==
        DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day)) {
      return;
    }
    _selectedDate = normalized;
    notifyListeners();
    await fetchList();
  }

  Future<void> handleSearch(String query) async {
    _searchQuery = query.isEmpty ? null : query;
    await fetchList();
  }

  Future<void> clearSearch() async {
    _searchQuery = null;
    await fetchList();
  }

  // ── Pagination ───────────────────────────────────────────────────────────

  Future<void> goToFirstPage() async {
    if (_currentPage == 1) return;
    await fetchList(page: 1);
  }

  Future<void> goToPreviousPage() async {
    if (!canGoPrevious) return;
    await fetchList(page: _currentPage! - 1);
  }

  Future<void> goToNextPage() async {
    if (!canGoNext) return;
    await fetchList(page: _currentPage! + 1);
  }

  Future<void> goToLastPage() async {
    if (_currentPage == _totalPages) return;
    await fetchList(page: _totalPages);
  }

  Future<void> jumpToPage(int page) async {
    if (_totalPages == null || page < 1 || page > (_totalPages ?? 1)) return;
    await fetchList(page: page);
  }

  Future<void> changePageSize(int pageSize) async {
    if (_pageSize == pageSize) return;
    _pageSize = pageSize;
    notifyListeners();
    await fetchList(page: 1);
  }

  // ── List fetch ───────────────────────────────────────────────────────────

  Future<void> fetchList({int? page}) async {
    final restoredPage = _takeRestoredPage();
    if (page == null && restoredPage != null && restoredPage != 1) {
      await fetchList(page: restoredPage);
      // The data may have shrunk since the page was left.
      if (_listStatus == DataUiStatus.error) await fetchList(page: 1);
      return;
    }
    if (_listStatus == DataUiStatus.loading) return;
    _listStatus = DataUiStatus.loading;
    _listError = null;
    notifyListeners();

    try {
      final response = await _repository.fetchList(
        companyId: _selectedCompanyId,
        locationId: _selectedLocationId,
        departmentId: _selectedDepartmentId,
        employeeId: _selectedEmployeeId,
        status: _selectedStatus,
        date: DateFormat('yyyy-MM-dd').format(_selectedDate),
        search: _searchQuery,
        page: page,
        pageSize: _pageSize,
      );
      _items = response.paginatedData.results;
      _totalEmployees = response.totalEmployees;
      _currentPage = response.paginatedData.currentPage;
      _totalPages = response.paginatedData.totalPages;
      _listStatus = _items.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _listStatus = DataUiStatus.error;
      _listError = e.message ?? 'Failed to load manual attendance';
      notifyListeners();
    } catch (_) {
      _listStatus = DataUiStatus.error;
      _listError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  // ── Create / Update ──────────────────────────────────────────────────────

  Future<bool> createAttendance(Map<String, dynamic> data) async {
    bool success = false;
    try {
      final message = await _repository.createAttendance(data);
      CustomToast.showToast(
        message ?? 'Attendance record created successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to create attendance record',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    if (success) await fetchList(page: _currentPage);
    return success;
  }

  Future<bool> updateAttendance(Map<String, dynamic> data) async {
    bool success = false;
    try {
      final message = await _repository.updateAttendance(data);
      CustomToast.showToast(
        message ?? 'Attendance record updated successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to update attendance record',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    if (success) await fetchList(page: _currentPage);
    return success;
  }

  // ── Form entities (employee + leave policy pickers) ──────────────────────

  Future<void> loadFormEntities() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;

    _formEmployeeSearch = '';
    _formEmployeesPage = UtilsPaginatedList.initial();
    _formLeavePoliciesPage = UtilsPaginatedList.initial();
    _formEmployeesLoading = true;
    _formLeavePoliciesLoading = true;
    notifyListeners();

    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        employee: true,
        leave: true,
      );
      _formEmployeesPage = result.employees ?? UtilsPaginatedList.initial();
      _formLeavePoliciesPage =
          result.leavePolicies ?? UtilsPaginatedList.initial();
    } catch (_) {
      // Non-fatal: the pickers just show no options.
    } finally {
      _formEmployeesLoading = false;
      _formLeavePoliciesLoading = false;
      notifyListeners();
    }
  }

  Future<void> searchFormEmployees(String query) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;

    _formEmployeeSearch = query;
    _formEmployeesLoading = true;
    _formEmployeesPage = UtilsPaginatedList.initial();
    notifyListeners();

    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        employee: true,
        employeeSearch: query.isEmpty ? null : query,
      );
      _formEmployeesPage = result.employees ?? UtilsPaginatedList.initial();
    } catch (_) {
      // Non-fatal.
    } finally {
      _formEmployeesLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadMoreFormEmployees() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    if (_formEmployeesLoadingMore || !_formEmployeesPage.hasMore) return;

    _formEmployeesLoadingMore = true;
    notifyListeners();

    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        employee: true,
        employeeSearch: _formEmployeeSearch.isEmpty
            ? null
            : _formEmployeeSearch,
        pageParams: _formEmployeesPage.nextPageQueryParams,
      );
      final page =
          result.employees ??
          UtilsPaginatedList<ManualAttendanceEmployeeRefModel>.initial();
      _formEmployeesPage = _formEmployeesPage.appendPage(page);
    } catch (_) {
      // Non-fatal.
    } finally {
      _formEmployeesLoadingMore = false;
      notifyListeners();
    }
  }

  Future<void> loadMoreFormLeavePolicies() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    if (_formLeavePoliciesLoadingMore || !_formLeavePoliciesPage.hasMore) {
      return;
    }

    _formLeavePoliciesLoadingMore = true;
    notifyListeners();

    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        leave: true,
        pageParams: _formLeavePoliciesPage.nextPageQueryParams,
      );
      final page =
          result.leavePolicies ??
          UtilsPaginatedList<ManualAttendanceLeavePolicyModel>.initial();
      _formLeavePoliciesPage = _formLeavePoliciesPage.appendPage(page);
    } catch (_) {
      // Non-fatal.
    } finally {
      _formLeavePoliciesLoadingMore = false;
      notifyListeners();
    }
  }

  // ── Bulk upload ──────────────────────────────────────────────────────────

  Future<DownloadResult?> downloadBulkTemplate() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) {
      _bulkUploadError = 'Select a company first';
      notifyListeners();
      return null;
    }

    _templateDownloadStatus = DataUiStatus.loading;
    _bulkUploadError = null;
    notifyListeners();

    try {
      final result = await _repository.downloadTemplate(companyId: companyId);
      _templateDownloadStatus = DataUiStatus.loaded;
      notifyListeners();
      return result;
    } on ApiException catch (e) {
      _templateDownloadStatus = DataUiStatus.error;
      _bulkUploadError = e.message ?? 'Download failed';
      notifyListeners();
      return null;
    } catch (_) {
      _templateDownloadStatus = DataUiStatus.error;
      _bulkUploadError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
      return null;
    }
  }

  Future<PlatformFile?> pickBulkFile({int uploadSizeLimitMb = 10}) async {
    _bulkUploadError = null;

    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['xlsx', 'xls', 'csv'],
    );

    if (file == null) return null;

    final maxBytes = uploadSizeLimitMb * 1024 * 1024;
    final pickedFileSize = await file.length();

    if (pickedFileSize == null) {
      _bulkUploadError = 'Failed to get file size';
      notifyListeners();
      return null;
    }
    if (pickedFileSize > maxBytes) {
      _bulkUploadError =
          'File is too large. Max size is ${uploadSizeLimitMb}MB';
      notifyListeners();
      return null;
    }

    _selectedBulkFile = file;
    notifyListeners();
    return file;
  }

  void clearBulkFile() {
    _selectedBulkFile = null;
    notifyListeners();
  }

  Future<ManualAttendanceBulkUploadResult?> uploadBulkFile() async {
    final companyId = _selectedCompanyId;
    final file = _selectedBulkFile;

    if (companyId == null) {
      _bulkUploadError = 'Select a company first';
      notifyListeners();
      return null;
    }
    if (file == null) {
      _bulkUploadError = 'Choose a file first';
      notifyListeners();
      return null;
    }

    _bulkUploadStatus = DataUiStatus.loading;
    _bulkUploadError = null;
    _lastBulkUploadResult = null;
    notifyListeners();

    try {
      final multipart = await _toMultipartFile(file);
      final result = await _repository.bulkUpload(
        companyId: companyId,
        file: multipart,
      );
      _lastBulkUploadResult = result;
      _bulkUploadStatus = DataUiStatus.loaded;
      notifyListeners();
      if (!result.hasError) await fetchList(page: _currentPage);
      return result;
    } on ApiException catch (e) {
      _bulkUploadStatus = DataUiStatus.error;
      _bulkUploadError = e.message ?? 'Bulk upload failed';
      notifyListeners();
      return null;
    } catch (_) {
      _bulkUploadStatus = DataUiStatus.error;
      _bulkUploadError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
      return null;
    }
  }

  void resetBulkUploadState() {
    _templateDownloadStatus = DataUiStatus.initial;
    _bulkUploadStatus = DataUiStatus.initial;
    _bulkUploadError = null;
    _lastBulkUploadResult = null;
    _selectedBulkFile = null;
    notifyListeners();
  }

  Future<MultipartFile> _toMultipartFile(PlatformFile file) async {
    final filename = file.name;
    if (kIsWeb) {
      final bytes = await file.readAsBytes();
      return MultipartFile.fromBytes(bytes, filename: filename);
    }
    final path = file.path;
    if (path == null || path.isEmpty) throw Exception('Unable to read file');
    return MultipartFile.fromFile(path, filename: filename);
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
      'employee': _selectedEmployeeId,
      'status': _selectedStatus,
      'date': _selectedDate,
      'search': _searchQuery,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as int?;
    _selectedLocationId = state['location'] as int?;
    _selectedDepartmentId = state['department'] as int?;
    _selectedEmployeeId = state['employee'] as String?;
    _selectedStatus = state['status'] as String?;
    _selectedDate = (state['date'] as DateTime?) ?? DateTime.now();
    _searchQuery = state['search'] as String?;
    _restoredPage = state['page'] as int?;
    notifyListeners();
  }

  // ── Reset ────────────────────────────────────────────────────────────────

  void resetDataAndState() {
    _restoredPage = null;
    _permissionStatus = DataUiStatus.initial;
    _utilsStatus = DataUiStatus.initial;
    _listStatus = DataUiStatus.initial;
    _utilsError = null;
    _listError = null;

    _companies = const [];
    _selectedCompanyId = null;
    _statusChoices = const {};

    _filterLocationsPage = UtilsPaginatedList.initial();
    _filterLocationsLoadingMore = false;
    _filterLocationSearch = '';
    _selectedLocationId = null;

    _filterDepartmentsPage = UtilsPaginatedList.initial();
    _filterDepartmentsLoadingMore = false;
    _filterDepartmentSearch = '';
    _selectedDepartmentId = null;

    _filterEmployeesPage = UtilsPaginatedList.initial();
    _filterEmployeesLoadingMore = false;
    _filterEmployeeSearch = '';
    _selectedEmployeeId = null;

    _selectedStatus = null;
    _selectedDate = DateTime.now();
    _searchQuery = null;

    _items = const [];
    _totalEmployees = 0;
    _currentPage = null;
    _totalPages = null;

    _formEmployeesPage = UtilsPaginatedList.initial();
    _formEmployeesLoading = false;
    _formEmployeesLoadingMore = false;
    _formEmployeeSearch = '';

    _formLeavePoliciesPage = UtilsPaginatedList.initial();
    _formLeavePoliciesLoading = false;
    _formLeavePoliciesLoadingMore = false;

    _templateDownloadStatus = DataUiStatus.initial;
    _bulkUploadStatus = DataUiStatus.initial;
    _bulkUploadError = null;
    _lastBulkUploadResult = null;
    _selectedBulkFile = null;

    _bulkLocationsPage = UtilsPaginatedList.initial();
    _bulkDepartmentsPage = UtilsPaginatedList.initial();
    _bulkLocationsLoading = false;
    _bulkDepartmentsLoading = false;
    _bulkEmployeesPage = UtilsPaginatedList.initial();
    _bulkEmployeesLoading = false;
    _bulkEmployeesLoadingMore = false;
    _bulkEmployeeSearch = '';
    _bulkUpdateStatus = DataUiStatus.initial;
    _bulkUpdateError = null;
    _lastBulkUpdateResult = null;

    _hasViewPermission = false;
    _hasCreatePermission = false;
    _hasUpdatePermission = false;
    _hasAuditViewModelPermission = false;
    _hasBulkUploadPermission = false;

    notifyListeners();
  }
}
