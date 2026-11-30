import 'dart:async';
import 'dart:developer';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:nexora/repositories/attendanceRepositories/attendance_record_repository.dart';
import 'package:nexora/widgets/general/show_toast_message.dart';
import 'package:provider/provider.dart';

import '../../models/attendance/attendance_records_models.dart';
import '../../models/attendance/attendance_report_edit_models.dart';
import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/attendanceRepositories/manual_attendance_repository.dart';
import '../../services/download_manager.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import 'employee_report_source.dart';
import '../../routes/navigation_restorable.dart';

class AttendanceRecordProvider extends ChangeNotifier
    implements
        EmployeeReportSource,
        EmployeeReportAttendanceEditor,
        NavigationRestorable {
  final AttendanceRecordRepository _attendanceRecordRepository;

  /// Where edited report days are saved; without it the reports are read-only.
  final ManualAttendanceRepository? _manualAttendanceRepository;

  AttendanceRecordProvider({
    required AttendanceRecordRepository attendanceRecordRepository,
    ManualAttendanceRepository? manualAttendanceRepository,
  }) : _attendanceRecordRepository = attendanceRecordRepository,
       _manualAttendanceRepository = manualAttendanceRepository;

  int? _attendanceReportCompanyId;
  String? _attendanceReportEmployeeId;
  DateTime? _attendanceReportDate;
  DateTime? _attendanceReportDateFrom;
  DateTime? _attendanceReportDateTo;
  String? _attendanceReportErrorMessage;

  DataUiStatus _attendanceReportStatus = DataUiStatus.initial;

  int? get attendanceReportCompanyId => _attendanceReportCompanyId;
  String? get attendanceReportEmployeeId => _attendanceReportEmployeeId;
  DateTime? get attendanceReportDate => _attendanceReportDate;
  DateTime? get attendanceReportDateFrom => _attendanceReportDateFrom;
  DateTime? get attendanceReportDateTo => _attendanceReportDateTo;
  String? get attendanceReportErrorMessage => _attendanceReportErrorMessage;
  DataUiStatus get attendanceReportStatus => _attendanceReportStatus;

  void setAttendanceReportCompanyId(int? companyId) {
    _attendanceReportCompanyId = companyId;
    notifyListeners();
  }

  void setAttendanceReportEmployeeId(String? employeeId) {
    _attendanceReportEmployeeId = employeeId;
    notifyListeners();
  }

  void setAttendanceReportDate(DateTime? date) {
    _attendanceReportDate = date;
    notifyListeners();
  }

  void setAttendanceReportDateFrom(DateTime? date) {
    _attendanceReportDateFrom = date;
    notifyListeners();
  }

  void setAttendanceReportDateTo(DateTime? date) {
    _attendanceReportDateTo = date;
    notifyListeners();
  }

  Future<DownloadResult?> downloadAttendanceReport(
    AttendanceRecordType type,
  ) async {
    final companyId = _attendanceReportCompanyId;
    final employeeId = _attendanceReportEmployeeId;
    if (companyId == null || employeeId == null) {
      _attendanceReportErrorMessage = 'Company and employee are required';
      notifyListeners();
      return null;
    }

    _attendanceReportStatus = DataUiStatus.loading;
    _attendanceReportErrorMessage = null;
    notifyListeners();

    try {
      final result = await _attendanceRecordRepository.downloadAttendanceReport(
        type: type,
        companyId: companyId,
        employeeId: employeeId,
        attendanceReportDate: _attendanceReportDate,
        attendanceReportDateFrom: _attendanceReportDateFrom,
        attendanceReportDateTo: _attendanceReportDateTo,
      );

      _attendanceReportStatus = DataUiStatus.loaded;
      notifyListeners();
      CustomToast.showToast("Download Successful:\n${result?.fileName}");
      return result;
    } on ApiException catch (e) {
      _attendanceReportStatus = DataUiStatus.error;
      _attendanceReportErrorMessage = e.message ?? 'Download failed';
      notifyListeners();
      CustomToast.showToast(
        _attendanceReportErrorMessage!,
        type: ToastType.error,
      );
      return null;
    } catch (_) {
      _attendanceReportStatus = DataUiStatus.error;
      _attendanceReportErrorMessage =
          'Network error. Please check your connection and try again.';
      notifyListeners();
      CustomToast.showToast(
        _attendanceReportErrorMessage!,
        type: ToastType.error,
      );
      return null;
    }
  }

  Future<DownloadResult?> downloadCompanyAttendanceReport({
    required CompanyReportType type,
    required int companyId,
    DateTime? date,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    _attendanceReportStatus = DataUiStatus.loading;
    _attendanceReportErrorMessage = null;
    notifyListeners();

    try {
      final result = await _attendanceRecordRepository.downloadCompanyReport(
        type: type,
        companyId: companyId,
        date: date,
        startDate: startDate,
        endDate: endDate,
      );

      _attendanceReportStatus = DataUiStatus.loaded;
      notifyListeners();
      CustomToast.showToast("Download Successful:\n${result?.fileName}");
      return result;
    } on ApiException catch (e) {
      _attendanceReportStatus = DataUiStatus.error;
      _attendanceReportErrorMessage = e.message ?? 'Download failed';
      notifyListeners();
      CustomToast.showToast(
        _attendanceReportErrorMessage!,
        type: ToastType.error,
      );
      return null;
    } catch (_) {
      _attendanceReportStatus = DataUiStatus.error;
      _attendanceReportErrorMessage =
          'Network error. Please check your connection and try again.';
      notifyListeners();
      CustomToast.showToast(
        _attendanceReportErrorMessage!,
        type: ToastType.error,
      );
      return null;
    }
  }

  // ── EmployeeReportSource: the report sheets read the page's own date, company
  // and export rights.

  @override
  DateTime get reportDate => selectedDate;

  @override
  int? get reportCompanyId => selectedCompany?.id;

  @override
  String? get reportCompanyName => selectedCompany?.name;

  @override
  bool get canExportPdf => hasExportPermission;

  @override
  bool get canExportExcel => hasExcelExportPermission;

  @override
  bool get isDownloadingReport =>
      _attendanceReportStatus == DataUiStatus.loading;

  @override
  Future<EmployeeDailyReportModel> fetchDailyReport({
    required int companyId,
    required String employeeId,
    required DateTime date,
  }) => fetchEmployeeDailyReport(
    companyId: companyId,
    employeeId: employeeId,
    date: date,
  );

  @override
  Future<EmployeePeriodReportModel> fetchPeriodReport({
    required int companyId,
    required String employeeId,
    required DateTime date,
    required bool monthly,
  }) => fetchEmployeePeriodReport(
    companyId: companyId,
    employeeId: employeeId,
    date: date,
    monthly: monthly,
  );

  @override
  Future<void> downloadReport({
    required AttendanceRecordType type,
    required int companyId,
    required String employeeId,
    DateTime? date,
    DateTime? from,
    DateTime? to,
  }) async {
    setAttendanceReportCompanyId(companyId);
    setAttendanceReportEmployeeId(employeeId);
    setAttendanceReportDate(date);
    setAttendanceReportDateFrom(from);
    setAttendanceReportDateTo(to);
    await downloadAttendanceReport(type);
  }

  // ── EmployeeReportAttendanceEditor ──

  @override
  bool get canUpdateAttendance =>
      _manualAttendanceRepository != null && _hasManualUpdatePermission;

  @override
  bool get canCreateAttendance =>
      _manualAttendanceRepository != null && _hasManualCreatePermission;

  @override
  Future<ReportAttendanceSaveResult> saveAttendanceDays({
    required int companyId,
    required String employeeId,
    required String remarks,
    required List<Map<String, dynamic>> rows,
  }) async {
    final repository = _manualAttendanceRepository;
    if (repository == null) {
      throw ApiException(message: 'Attendance can not be edited here');
    }
    final result = await repository.employeeBulkSave(
      employeeId: employeeId,
      companyId: companyId,
      remarks: remarks,
      rows: rows,
    );
    // The day list behind the report shows the recalculated hours and statuses.
    unawaited(fetchRecords(page: _currentPage));
    return result;
  }

  Future<EmployeeDailyReportModel> fetchEmployeeDailyReport({
    required int companyId,
    required String employeeId,
    required DateTime date,
  }) {
    return _attendanceRecordRepository.fetchAttendanceReport(
      type: AttendanceRecordType.daily,
      companyId: companyId,
      employeeId: employeeId,
      date: date,
      parser: EmployeeDailyReportModel.fromJson,
    );
  }

  Future<EmployeePeriodReportModel> fetchEmployeePeriodReport({
    required int companyId,
    required String employeeId,
    required DateTime date,
    required bool monthly,
  }) {
    return _attendanceRecordRepository.fetchAttendanceReport(
      type: monthly
          ? AttendanceRecordType.monthly
          : AttendanceRecordType.weekly,
      companyId: companyId,
      employeeId: employeeId,
      date: date,
      parser: EmployeePeriodReportModel.fromJson,
    );
  }

  // ═══════════════════════════════════════════════════════════════════════
  // Attendance Records list screen
  // ═══════════════════════════════════════════════════════════════════════

  // ── Permissions ───────────────────────────────────────────────────────────

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  bool _hasViewPermission = false;
  bool _hasUpdatePermission = false;
  bool _hasExportPermission = false;
  bool _hasExcelExportPermission = false;
  bool _hasLockUnlockPermission = false;
  bool _hasAuditViewPermission = false;
  bool _hasAuditViewModelPermission = false;
  bool _hasManualCreatePermission = false;
  bool _hasManualUpdatePermission = false;

  DataUiStatus get permissionStatus => _permissionStatus;
  bool get hasViewPermission => _hasViewPermission;
  bool get hasUpdatePermission => _hasUpdatePermission;
  bool get hasExportPermission => _hasExportPermission;
  bool get hasExcelExportPermission => _hasExcelExportPermission;
  bool get hasLockUnlockPermission => _hasLockUnlockPermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;
  bool get hasAuditViewModelPermission => _hasAuditViewModelPermission;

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
          PermissionFeature.attendanceRecords,
          PermissionAction.view,
        ),
        PermissionCheckRequest(
          PermissionFeature.attendanceRecords,
          PermissionAction.update,
        ),
        PermissionCheckRequest(
          PermissionFeature.attendanceRecords,
          PermissionAction.export,
        ),
        PermissionCheckRequest(
          PermissionFeature.attendanceRecords,
          PermissionAction.excelExport,
        ),
        PermissionCheckRequest(
          PermissionFeature.attendanceRecords,
          PermissionAction.lockUnlockAttendance,
        ),
        PermissionCheckRequest(
          PermissionFeature.attendanceRecords,
          PermissionAction.auditView,
        ),
        PermissionCheckRequest(
          PermissionFeature.attendanceRecords,
          PermissionAction.auditViewModel,
        ),
        PermissionCheckRequest(
          PermissionFeature.manualAttendance,
          PermissionAction.create,
        ),
        PermissionCheckRequest(
          PermissionFeature.manualAttendance,
          PermissionAction.update,
        ),
      ],
      userId:
          permissionProvider.loadedUserId ??
          context.read<AuthProvider>().currentUser!.username,
      forceRefresh: forceRefresh,
    );

    for (final result in results) {
      // Shares action names with the records feature, so it is read apart.
      if (result.feature == PermissionFeature.manualAttendance) {
        if (result.action == PermissionAction.create) {
          _hasManualCreatePermission = result.allowed;
        } else if (result.action == PermissionAction.update) {
          _hasManualUpdatePermission = result.allowed;
        }
        continue;
      }
      switch (result.action) {
        case PermissionAction.view:
          _hasViewPermission = result.allowed;
          break;
        case PermissionAction.update:
          _hasUpdatePermission = result.allowed;
          break;
        case PermissionAction.export:
          _hasExportPermission = result.allowed;
          break;
        case PermissionAction.excelExport:
          _hasExcelExportPermission = result.allowed;
          break;
        case PermissionAction.lockUnlockAttendance:
          _hasLockUnlockPermission = result.allowed;
          break;
        case PermissionAction.auditView:
          _hasAuditViewPermission = result.allowed;
          break;
        case PermissionAction.auditViewModel:
          _hasAuditViewModelPermission = result.allowed;
          break;
      }
    }
    // log all permissions in console
    log(
      'view: $_hasViewPermission\n'
      'update: $_hasUpdatePermission\n'
      'export: $hasExportPermission\n'
      'excel export: $_hasExcelExportPermission\n'
      'lock Unlock: $_hasLockUnlockPermission\n'
      'audit view model: $_hasAuditViewModelPermission\n'
      'audit view: $_hasAuditViewModelPermission',
      name: 'Permissions',
    );
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  // ── Statuses / errors ─────────────────────────────────────────────────────

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  DataUiStatus _listStatus = DataUiStatus.initial;
  DataUiStatus _analyticsStatus = DataUiStatus.initial;
  DataUiStatus _historyByIdStatus = DataUiStatus.initial;

  String? _utilsError;
  String? _listError;
  String? _analyticsError;
  String? _historyByIdError;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get listStatus => _listStatus;
  DataUiStatus get analyticsStatus => _analyticsStatus;
  DataUiStatus get historyByIdStatus => _historyByIdStatus;

  String? get utilsError => _utilsError;
  String? get listError => _listError;
  String? get analyticsError => _analyticsError;
  String? get historyByIdError => _historyByIdError;

  // ── Company (filter) ──────────────────────────────────────────────────────

  List<AttendanceRecordsCompanyModel> _companies = const [];
  int? _selectedCompanyId;

  List<AttendanceRecordsCompanyModel> get filterCompanies => _companies;
  int? get selectedCompanyId => _selectedCompanyId;

  AttendanceRecordsCompanyModel? get selectedCompany {
    final id = _selectedCompanyId;
    if (id == null) return null;
    for (final c in _companies) {
      if (c.id == id) return c;
    }
    return null;
  }

  // ── Static choice maps ───────────────────────────────────────────────────

  Map<String, String> _employeeStatusChoices = const {};
  Map<String, String> _statusChoices = const {};
  Map<String, String> _methodChoices = const {};

  Map<String, String> get employeeStatusChoices => _employeeStatusChoices;
  Map<String, String> get statusChoices => _statusChoices;
  Map<String, String> get methodChoices => _methodChoices;

  // ── Filter locations (single-select, paginated) ──────────────────────────

  UtilsPaginatedList<AttendanceRecordsLocationModel> _filterLocationsPage =
      UtilsPaginatedList.initial();
  bool _filterLocationsLoadingMore = false;
  String _filterLocationSearch = '';
  int? _selectedLocationId;

  List<AttendanceRecordsLocationModel> get filterLocations =>
      _filterLocationsPage.results;
  bool get filterLocationsHasMore => _filterLocationsPage.hasMore;
  bool get filterLocationsLoadingMore => _filterLocationsLoadingMore;
  int? get selectedLocationId => _selectedLocationId;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedLocationId != null ? 1 : 0) +
      (_selectedDepartmentId != null ? 1 : 0) +
      (_selectedStatus != null ? 1 : 0);

  AttendanceRecordsLocationModel? get selectedLocation {
    final id = _selectedLocationId;
    if (id == null) return null;
    for (final location in _filterLocationsPage.results) {
      if (location.id == id) return location;
    }
    return null;
  }

  // ── Filter departments (single-select, paginated, scoped to selected location) ─

  UtilsPaginatedList<AttendanceRecordsDepartmentModel> _filterDepartmentsPage =
      UtilsPaginatedList.initial();
  bool _filterDepartmentsLoadingMore = false;
  String _filterDepartmentSearch = '';
  int? _selectedDepartmentId;

  List<AttendanceRecordsDepartmentModel> get filterDepartments =>
      _filterDepartmentsPage.results;
  bool get filterDepartmentsHasMore => _filterDepartmentsPage.hasMore;
  bool get filterDepartmentsLoadingMore => _filterDepartmentsLoadingMore;
  int? get selectedDepartmentId => _selectedDepartmentId;

  AttendanceRecordsDepartmentModel? get selectedDepartment {
    final id = _selectedDepartmentId;
    if (id == null) return null;
    for (final department in _filterDepartmentsPage.results) {
      if (department.id == id) return department;
    }
    return null;
  }

  // ── Status / date filters ─────────────────────────────────────────────────

  String? _selectedStatus;
  DateTime _selectedDate = DateTime.now();
  String? _searchQuery;

  String? get selectedStatus => _selectedStatus;
  DateTime get selectedDate => _selectedDate;

  // ── List data ─────────────────────────────────────────────────────────────

  List<AttendanceRecordListItemModel> _records = const [];
  List<AttendanceRecordListItemModel> get records => _records;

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

  bool _isDateLocked = false;
  String? _weekday;
  bool _isHoliday = false;
  String? _holidayName;
  AttendanceRecordsSummaryModel _summary =
      AttendanceRecordsSummaryModel.empty();

  bool get isDateLocked => _isDateLocked;
  String? get weekday => _weekday;
  bool get isHoliday => _isHoliday;
  String? get holidayName => _holidayName;
  AttendanceRecordsSummaryModel get summary => _summary;

  // ── Analytics ─────────────────────────────────────────────────────────────

  AttendanceAnalyticsModel? _analytics;
  int? _analyticsCompanyId;
  String? _analyticsDate;
  int _analyticsRequestId = 0;

  AttendanceAnalyticsModel? get analytics => _analytics;

  bool get analyticsIsCurrent {
    final companyId = _selectedCompanyId;
    if (companyId == null) return false;
    return _analyticsCompanyId == companyId &&
        _analyticsDate == DateFormat('yyyy-MM-dd').format(_selectedDate);
  }

  // ── Lock / Unlock / Sync BioTime ────────────────────────────────────────

  bool _lockUnlockLoading = false;
  bool _syncLoading = false;

  bool get lockUnlockLoading => _lockUnlockLoading;
  bool get syncLoading => _syncLoading;

  // ── Ingestion health ──────────────────────────────────────────────────────

  AttendanceIngestHealthResponseModel? _ingestHealth;

  AttendanceIngestHealthResponseModel? get ingestHealth => _ingestHealth;

  AttendanceIngestHealthCompanyModel? get ingestHealthCompany =>
      _ingestHealth?.company;

  bool get hasIngestHealthIssue => _ingestHealth?.company?.hasIssues ?? false;

  // ── History ───────────────────────────────────────────────────────────────

  AuditHistoryByIdResponse<AttendanceRecordsHistoryByIdData>? _historyById;
  int? _lastHistoryByIdId;

  AuditHistoryByIdResponse<AttendanceRecordsHistoryByIdData>? get historyById =>
      _historyById;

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
      final staticUtils = await _attendanceRecordRepository.fetchUtils(
        static_: true,
      );
      _companies = staticUtils.companies;
      _employeeStatusChoices = staticUtils.employeeStatusChoices;
      _statusChoices = staticUtils.statusChoices;
      _methodChoices = staticUtils.methodChoices;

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
    await _fetchScopedFilterOptions(locations: true, departments: true);
    await fetchRecords();
  }

  /// Fetches the requested filter option lists in a **single** utils call
  /// (the endpoint returns every flag's data at once), scoped to the
  /// currently-selected company and location. Used for the initial
  /// company-scoped load — the per-list `_fetchFilter*` methods are only for
  /// a single list's search / load-more. On the initial load no filter is
  /// selected yet, so department isn't location-scoped and both lists can be
  /// fetched together.
  Future<void> _fetchScopedFilterOptions({
    bool locations = false,
    bool departments = false,
  }) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;

    if (locations) _filterLocationsPage = UtilsPaginatedList.initial();
    if (departments) _filterDepartmentsPage = UtilsPaginatedList.initial();

    try {
      final result = await _attendanceRecordRepository.fetchUtils(
        companyId: companyId,
        location: locations,
        department: departments,
        locationId: _selectedLocationId,
        locationSearch: locations && _filterLocationSearch.isNotEmpty
            ? _filterLocationSearch
            : null,
        departmentSearch: departments && _filterDepartmentSearch.isNotEmpty
            ? _filterDepartmentSearch
            : null,
      );
      if (locations) {
        _filterLocationsPage =
            result.locations ??
            UtilsPaginatedList<AttendanceRecordsLocationModel>.initial();
      }
      if (departments) {
        _filterDepartmentsPage =
            result.departments ??
            UtilsPaginatedList<AttendanceRecordsDepartmentModel>.initial();
      }
    } catch (_) {
      // Filter option loading failures are non-fatal; the field just shows fewer/no options.
    } finally {
      notifyListeners();
    }
  }

  Future<void> selectCompany(int? id) async {
    if (id == _selectedCompanyId) return;

    _selectedCompanyId = id;
    _invalidateAnalytics();
    _selectedLocationId = null;
    _selectedDepartmentId = null;
    _filterLocationSearch = '';
    _filterDepartmentSearch = '';
    _filterLocationsPage = UtilsPaginatedList.initial();
    _filterDepartmentsPage = UtilsPaginatedList.initial();
    clearHistoryById();
    notifyListeners();

    if (id != null) {
      await _loadCompanyScopedData();
    } else {
      _records = const [];
      _listStatus = DataUiStatus.initial;
      notifyListeners();
    }
  }

  Future<void> resetFilters() async {
    _invalidateAnalytics();
    _selectedLocationId = null;
    _selectedDepartmentId = null;
    _selectedStatus = null;
    _selectedDate = DateTime.now();
    _filterLocationSearch = '';
    _filterDepartmentSearch = '';
    _filterLocationsPage = UtilsPaginatedList.initial();
    _filterDepartmentsPage = UtilsPaginatedList.initial();
    _searchQuery = null;

    final firstCompany = _companies.firstOrNull;
    _selectedCompanyId = firstCompany?.id;
    notifyListeners();

    if (_selectedCompanyId != null) {
      await _loadCompanyScopedData();
    }
  }

  // ── Filter locations ──────────────────────────────────────────────────────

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
      final result = await _attendanceRecordRepository.fetchUtils(
        companyId: companyId,
        location: true,
        locationSearch: _filterLocationSearch.isEmpty
            ? null
            : _filterLocationSearch,
        pageParams: loadMore ? _filterLocationsPage.nextPageQueryParams : null,
      );
      final page =
          result.locations ??
          UtilsPaginatedList<AttendanceRecordsLocationModel>.initial();
      _filterLocationsPage = loadMore
          ? _filterLocationsPage.appendPage(page)
          : page;
    } catch (_) {
      // Filter option loading failures are non-fatal; the field just shows fewer/no options.
    } finally {
      _filterLocationsLoadingMore = false;
      notifyListeners();
    }
  }

  Future<void> selectLocation(int? id) async {
    if (id == _selectedLocationId) return;
    _selectedLocationId = id;
    _selectedDepartmentId = null;
    _filterDepartmentSearch = '';
    _filterDepartmentsPage = UtilsPaginatedList.initial();
    notifyListeners();

    await _fetchFilterDepartments(reset: true);
    await fetchRecords();
  }

  Future<void> searchFilterLocations(String query) async {
    _filterLocationSearch = query;
    await _fetchFilterLocations(reset: true);
  }

  Future<void> loadMoreFilterLocations() =>
      _fetchFilterLocations(loadMore: true);

  // ── Filter departments ─────────────────────────────────────────────────────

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
      final result = await _attendanceRecordRepository.fetchUtils(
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
          UtilsPaginatedList<AttendanceRecordsDepartmentModel>.initial();
      _filterDepartmentsPage = loadMore
          ? _filterDepartmentsPage.appendPage(page)
          : page;
    } catch (_) {
      // Filter option loading failures are non-fatal; the field just shows fewer/no options.
    } finally {
      _filterDepartmentsLoadingMore = false;
      notifyListeners();
    }
  }

  Future<void> selectDepartment(int? id) async {
    if (id == _selectedDepartmentId) return;
    _selectedDepartmentId = id;
    notifyListeners();
    await fetchRecords();
  }

  Future<void> searchFilterDepartments(String query) async {
    _filterDepartmentSearch = query;
    await _fetchFilterDepartments(reset: true);
  }

  Future<void> loadMoreFilterDepartments() =>
      _fetchFilterDepartments(loadMore: true);

  // ── Status / date selection ───────────────────────────────────────────────

  /// Also used by the analytics modal's KPI tiles — tapping a tile selects
  /// that status here and refetches, per the product requirement that tile
  /// taps drive the main page's status filter.
  Future<void> selectStatus(String? status) async {
    if (status == _selectedStatus) return;
    _selectedStatus = status;
    notifyListeners();
    await fetchRecords();
  }

  Future<void> selectDate(DateTime date) async {
    final normalized = DateTime(date.year, date.month, date.day);
    if (normalized ==
        DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day)) {
      return;
    }
    _selectedDate = normalized;
    _invalidateAnalytics();
    notifyListeners();
    await fetchRecords();
  }

  // ── Search ────────────────────────────────────────────────────────────────

  Future<void> handleSearch(String query) async {
    _searchQuery = query.isEmpty ? null : query;
    await fetchRecords();
  }

  Future<void> clearSearch() async {
    _searchQuery = null;
    await fetchRecords();
  }

  // ── Pagination ────────────────────────────────────────────────────────────

  Future<void> goToFirstPage() async {
    if (_currentPage == 1) return;
    await fetchRecords(page: 1);
  }

  Future<void> goToPreviousPage() async {
    if (!canGoPrevious) return;
    await fetchRecords(page: _currentPage! - 1);
  }

  Future<void> goToNextPage() async {
    if (!canGoNext) return;
    await fetchRecords(page: _currentPage! + 1);
  }

  Future<void> goToLastPage() async {
    if (_currentPage == _totalPages) return;
    await fetchRecords(page: _totalPages);
  }

  Future<void> jumpToPage(int page) async {
    if (_totalPages == null || page < 1 || page > _totalPages!) return;
    await fetchRecords(page: page);
  }

  Future<void> changePageSize(int pageSize) async {
    if (_pageSize == pageSize) return;
    _pageSize = pageSize;
    notifyListeners();
    await fetchRecords(page: 1);
  }

  // ── List fetch ────────────────────────────────────────────────────────────

  Future<void> fetchRecords({int? page}) async {
    final restoredPage = _takeRestoredPage();
    if (page == null && restoredPage != null && restoredPage != 1) {
      await fetchRecords(page: restoredPage);
      // The data may have shrunk since the page was left.
      if (_listStatus == DataUiStatus.error) await fetchRecords(page: 1);
      return;
    }
    if (_listStatus == DataUiStatus.loading) return;
    _listStatus = DataUiStatus.loading;
    _listError = null;
    notifyListeners();

    try {
      final response = await _attendanceRecordRepository.fetchAttendanceRecords(
        companyId: _selectedCompanyId,
        locationId: _selectedLocationId,
        departmentId: _selectedDepartmentId,
        status: _selectedStatus,
        date: DateFormat('yyyy-MM-dd').format(_selectedDate),
        search: _searchQuery,
        page: page,
        pageSize: _pageSize,
      );
      _records = response.paginatedData.results;
      _currentPage = response.paginatedData.currentPage;
      _totalPages = response.paginatedData.totalPages;
      _isDateLocked = response.isLocked;
      _weekday = response.weekday;
      _isHoliday = response.isHoliday;
      _holidayName = response.holidayName;
      _summary = response.summary;
      _listStatus = _records.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _listStatus = DataUiStatus.error;
      _listError = e.message ?? 'Failed to load attendance records';
      notifyListeners();
    } catch (_) {
      _listStatus = DataUiStatus.error;
      _listError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  // ── Analytics fetch ───────────────────────────────────────────────────────

  Future<void> fetchAttendanceAnalytics({bool force = false}) async {
    final companyId = _selectedCompanyId;
    final date = DateFormat('yyyy-MM-dd').format(_selectedDate);

    if (companyId == null) {
      _analyticsStatus = DataUiStatus.error;
      _analyticsError = 'Select a company to view attendance analytics.';
      _analytics = null;
      notifyListeners();
      return;
    }

    final isSameRequest =
        _analyticsCompanyId == companyId && _analyticsDate == date;
    if (!force &&
        isSameRequest &&
        (_analyticsStatus == DataUiStatus.loading ||
            _analyticsStatus == DataUiStatus.loaded)) {
      return;
    }

    final requestId = ++_analyticsRequestId;
    _analyticsCompanyId = companyId;
    _analyticsDate = date;
    _analyticsStatus = DataUiStatus.loading;
    _analyticsError = null;
    notifyListeners();

    try {
      final result = await _attendanceRecordRepository.fetchAttendanceAnalytics(
        companyId: companyId,
        date: date,
      );
      if (requestId != _analyticsRequestId) return;

      _analytics = result;
      _analyticsStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      if (requestId != _analyticsRequestId) return;
      _analytics = null;
      _analyticsStatus = DataUiStatus.error;
      _analyticsError = e.message ?? 'Failed to load attendance analytics';
      notifyListeners();
    } catch (_) {
      if (requestId != _analyticsRequestId) return;
      _analytics = null;
      _analyticsStatus = DataUiStatus.error;
      _analyticsError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  void _invalidateAnalytics() {
    _analyticsRequestId++;
    _analyticsStatus = DataUiStatus.initial;
    _analyticsError = null;
    _analytics = null;
    _analyticsCompanyId = null;
    _analyticsDate = null;
  }

  // ── Lock / Unlock / Sync BioTime ────────────────────────────────────────

  Future<bool> lockAttendance({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return false;

    _lockUnlockLoading = true;
    notifyListeners();

    bool success = false;
    try {
      final message = await _attendanceRecordRepository.lockAttendance(
        companyId: companyId,
        startDate: DateFormat('yyyy-MM-dd').format(startDate),
        endDate: DateFormat('yyyy-MM-dd').format(endDate),
      );
      CustomToast.showToast(
        message != null
            ? 'Successfully locked $message Attendance Records'
            : 'Attendance records locked successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to lock attendance records',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }

    _lockUnlockLoading = false;
    notifyListeners();
    if (success) await fetchRecords();
    return success;
  }

  Future<bool> unlockAttendance({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return false;

    _lockUnlockLoading = true;
    notifyListeners();

    bool success = false;
    try {
      final message = await _attendanceRecordRepository.unlockAttendance(
        companyId: companyId,
        startDate: DateFormat('yyyy-MM-dd').format(startDate),
        endDate: DateFormat('yyyy-MM-dd').format(endDate),
      );
      CustomToast.showToast(
        message != null
            ? 'Successfully unlocked $message Attendance Records'
            : 'Attendance records unlocked successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to unlock attendance records',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }

    _lockUnlockLoading = false;
    notifyListeners();
    if (success) await fetchRecords();
    return success;
  }

  Future<bool> syncBiotime({
    required DateTime startDate,
    required DateTime endDate,
    int? locationId,
  }) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return false;

    _syncLoading = true;
    notifyListeners();

    bool success = false;
    try {
      final message = await _attendanceRecordRepository.syncBiotime(
        companyId: companyId,
        locationId: locationId,
        startDate: DateFormat('yyyy-MM-dd').format(startDate),
        endDate: DateFormat('yyyy-MM-dd').format(endDate),
      );
      CustomToast.showToast(
        message ?? 'BioTime sync completed successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to sync BioTime attendance data',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }

    _syncLoading = false;
    notifyListeners();
    if (success) await fetchRecords();
    return success;
  }

  // ── Ingestion health ──────────────────────────────────────────────────────

  /// Polled on a timer from the screen; failures are swallowed since this is
  /// a background health indicator, not a user-triggered action.
  Future<void> fetchIngestHealth() async {
    try {
      _ingestHealth = await _attendanceRecordRepository.fetchIngestHealth();
      notifyListeners();
    } catch (e) {
      log(
        'Failed to fetch attendance ingestion health: $e',
        name: 'Attendance',
      );
    }
  }

  // ── History ───────────────────────────────────────────────────────────────

  Future<void> fetchHistoryById({required int id, bool force = false}) async {
    if (!force &&
        (_historyByIdStatus == DataUiStatus.loading ||
            (_historyByIdStatus == DataUiStatus.loaded &&
                _lastHistoryByIdId == id))) {
      return;
    }

    _lastHistoryByIdId = id;
    _historyByIdStatus = DataUiStatus.loading;
    _historyByIdError = null;
    notifyListeners();

    try {
      final result = await _attendanceRecordRepository.fetchHistoryById(id);
      _historyById = result;
      _historyByIdStatus = result.history.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (_) {
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  void clearHistoryById() {
    _historyById = null;
    _historyByIdStatus = DataUiStatus.initial;
    _historyByIdError = null;
    _lastHistoryByIdId = null;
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
    _selectedStatus = state['status'] as String?;
    _selectedDate = (state['date'] as DateTime?) ?? DateTime.now();
    _searchQuery = state['search'] as String?;
    _restoredPage = state['page'] as int?;
    notifyListeners();
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetDataAndState() {
    _restoredPage = null;
    _permissionStatus = DataUiStatus.initial;
    _utilsStatus = DataUiStatus.initial;
    _listStatus = DataUiStatus.initial;
    _analyticsStatus = DataUiStatus.initial;
    _historyByIdStatus = DataUiStatus.initial;
    _utilsError = null;
    _listError = null;
    _analyticsError = null;
    _historyByIdError = null;

    _companies = const [];
    _selectedCompanyId = null;
    _employeeStatusChoices = const {};
    _statusChoices = const {};
    _methodChoices = const {};

    _filterLocationsPage = UtilsPaginatedList.initial();
    _filterLocationsLoadingMore = false;
    _filterLocationSearch = '';
    _selectedLocationId = null;

    _filterDepartmentsPage = UtilsPaginatedList.initial();
    _filterDepartmentsLoadingMore = false;
    _filterDepartmentSearch = '';
    _selectedDepartmentId = null;

    _selectedStatus = null;
    _selectedDate = DateTime.now();
    _searchQuery = null;

    _records = const [];
    _currentPage = null;
    _totalPages = null;
    _isDateLocked = false;
    _weekday = null;
    _isHoliday = false;
    _holidayName = null;
    _summary = AttendanceRecordsSummaryModel.empty();
    _analyticsRequestId++;
    _analytics = null;
    _analyticsCompanyId = null;
    _analyticsDate = null;

    _lockUnlockLoading = false;
    _syncLoading = false;

    _ingestHealth = null;

    _historyById = null;
    _lastHistoryByIdId = null;

    _hasViewPermission = false;
    _hasUpdatePermission = false;
    _hasExportPermission = false;
    _hasExcelExportPermission = false;
    _hasLockUnlockPermission = false;
    _hasAuditViewPermission = false;
    _hasAuditViewModelPermission = false;
    _hasManualCreatePermission = false;
    _hasManualUpdatePermission = false;

    notifyListeners();
  }
}
