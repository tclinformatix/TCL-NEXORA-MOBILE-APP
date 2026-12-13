import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/attendance/overtime_models.dart';
import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/attendanceRepositories/overtime_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../../routes/navigation_restorable.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

class OvertimeRecordProvider extends SafeChangeNotifier
    implements NavigationRestorable {
  final OvertimeRepository _repository;

  OvertimeRecordProvider({required OvertimeRepository repository})
    : _repository = repository;

  // ── Permissions ───────────────────────────────────────────────────────────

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
        PermissionCheckRequest(
          PermissionFeature.overtimeRecord,
          PermissionAction.view,
        ),
        PermissionCheckRequest(
          PermissionFeature.overtimeRecord,
          PermissionAction.create,
        ),
        PermissionCheckRequest(
          PermissionFeature.overtimeRecord,
          PermissionAction.update,
        ),
        PermissionCheckRequest(
          PermissionFeature.overtimeRecord,
          PermissionAction.delete,
        ),
        PermissionCheckRequest(
          PermissionFeature.overtimeRecord,
          PermissionAction.auditView,
        ),
        PermissionCheckRequest(
          PermissionFeature.overtimeRecord,
          PermissionAction.auditViewModel,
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
        case PermissionAction.delete:
          _hasDeletePermission = result.allowed;
          break;
        case PermissionAction.auditView:
          _hasAuditViewPermission = result.allowed;
          break;
        case PermissionAction.auditViewModel:
          _hasAuditViewModelPermission = result.allowed;
          break;
      }
    }
    _actionPermissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  // ── Statuses / errors ─────────────────────────────────────────────────────

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  DataUiStatus _listStatus = DataUiStatus.initial;
  DataUiStatus _historyByIdStatus = DataUiStatus.initial;

  String? _utilsError;
  String? _listError;
  String? _historyByIdError;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get listStatus => _listStatus;
  DataUiStatus get historyByIdStatus => _historyByIdStatus;

  String? get utilsError => _utilsError;
  String? get listError => _listError;
  String? get historyByIdError => _historyByIdError;

  // ── Company (filter) ──────────────────────────────────────────────────────

  List<OvertimeCompanyModel> _companies = const [];
  int? _selectedCompanyId;

  List<OvertimeCompanyModel> get filterCompanies => _companies;
  int? get selectedCompanyId => _selectedCompanyId;

  OvertimeCompanyModel? get selectedCompany {
    final id = _selectedCompanyId;
    if (id == null) return null;
    for (final c in _companies) {
      if (c.id == id) return c;
    }
    return null;
  }

  Map<String, String> _status = const {};
  Map<String, String> get statusMap => _status;
  List<KeyLabelOption> get statusOptions => keyLabelOptionsFromMap(_status);

  String statusLabel(String key) => _status[key] ?? key;

  // ── Filter: Overtime Type / Employee (single-select, paginated, company-scoped) ─

  UtilsPaginatedList<OvertimeTypeRefModel> _filterOvertimeTypesPage =
      UtilsPaginatedList.initial();
  bool _filterOvertimeTypesLoadingMore = false;
  String _filterOvertimeTypeSearch = '';
  int? _selectedOvertimeTypeId;

  List<OvertimeTypeRefModel> get filterOvertimeTypes =>
      _filterOvertimeTypesPage.results;
  bool get filterOvertimeTypesHasMore => _filterOvertimeTypesPage.hasMore;
  bool get filterOvertimeTypesLoadingMore => _filterOvertimeTypesLoadingMore;
  int? get selectedOvertimeTypeId => _selectedOvertimeTypeId;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedOvertimeTypeId != null ? 1 : 0) +
      (_selectedEmployeeId != null ? 1 : 0) +
      (_selectedStatus != null ? 1 : 0);

  UtilsPaginatedList<OvertimeEmployeeOptionModel> _filterEmployeesPage =
      UtilsPaginatedList.initial();
  bool _filterEmployeesLoadingMore = false;
  String _filterEmployeeSearch = '';
  String? _selectedEmployeeId;

  List<OvertimeEmployeeOptionModel> get filterEmployees =>
      _filterEmployeesPage.results;
  bool get filterEmployeesHasMore => _filterEmployeesPage.hasMore;
  bool get filterEmployeesLoadingMore => _filterEmployeesLoadingMore;
  String? get selectedEmployeeId => _selectedEmployeeId;

  String? _selectedStatus;
  String? get selectedStatus => _selectedStatus;

  // ── Form: Employee / Overtime Type / Pay Period (independent of each other,
  // all scoped to whichever company the form has selected) ────────────────

  UtilsPaginatedList<OvertimeEmployeeOptionModel> _formEmployeesPage =
      UtilsPaginatedList.initial();
  bool _formEmployeesLoading = false;
  bool _formEmployeesLoadingMore = false;
  String _formEmployeeSearch = '';

  UtilsPaginatedList<OvertimeTypeRefModel> _formOvertimeTypesPage =
      UtilsPaginatedList.initial();
  bool _formOvertimeTypesLoading = false;
  bool _formOvertimeTypesLoadingMore = false;
  String _formOvertimeTypeSearch = '';

  UtilsPaginatedList<OvertimePayPeriodModel> _formPayPeriodsPage =
      UtilsPaginatedList.initial();
  bool _formPayPeriodsLoading = false;
  bool _formPayPeriodsLoadingMore = false;
  String _formPayPeriodSearch = '';

  List<OvertimeEmployeeOptionModel> get formEmployees =>
      _formEmployeesPage.results;
  bool get formEmployeesHasMore => _formEmployeesPage.hasMore;
  bool get formEmployeesLoading => _formEmployeesLoading;
  bool get formEmployeesLoadingMore => _formEmployeesLoadingMore;

  List<OvertimeTypeRefModel> get formOvertimeTypes =>
      _formOvertimeTypesPage.results;
  bool get formOvertimeTypesHasMore => _formOvertimeTypesPage.hasMore;
  bool get formOvertimeTypesLoading => _formOvertimeTypesLoading;
  bool get formOvertimeTypesLoadingMore => _formOvertimeTypesLoadingMore;

  List<OvertimePayPeriodModel> get formPayPeriods =>
      _formPayPeriodsPage.results;
  bool get formPayPeriodsHasMore => _formPayPeriodsPage.hasMore;
  bool get formPayPeriodsLoading => _formPayPeriodsLoading;
  bool get formPayPeriodsLoadingMore => _formPayPeriodsLoadingMore;

  // ── List data ─────────────────────────────────────────────────────────────

  List<OvertimeRecordListItemModel> _records = const [];
  List<OvertimeRecordListItemModel> get records => _records;

  String? _searchQuery;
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

  // ── History ───────────────────────────────────────────────────────────────

  AuditHistoryByIdResponse<OvertimeRecordHistoryByIdData>? _historyById;
  AuditHistoryByIdResponse<OvertimeRecordHistoryByIdData>? get historyById =>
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
      final staticUtils = await _repository.fetchOvertimeRecordUtils(
        static_: true,
      );
      _companies = staticUtils.companies;
      _status = staticUtils.status;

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
    await _fetchFilterOptions(reset: true);
    await fetchRecords();
  }

  Future<void> selectCompany(int? id) async {
    if (id == _selectedCompanyId) return;

    _selectedCompanyId = id;
    _selectedOvertimeTypeId = null;
    _selectedEmployeeId = null;
    _filterOvertimeTypeSearch = '';
    _filterEmployeeSearch = '';
    _filterOvertimeTypesPage = UtilsPaginatedList.initial();
    _filterEmployeesPage = UtilsPaginatedList.initial();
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
    _selectedOvertimeTypeId = null;
    _selectedEmployeeId = null;
    _selectedStatus = null;
    _filterOvertimeTypeSearch = '';
    _filterEmployeeSearch = '';
    _filterOvertimeTypesPage = UtilsPaginatedList.initial();
    _filterEmployeesPage = UtilsPaginatedList.initial();
    _searchQuery = null;

    final firstCompany = _companies.firstOrNull;
    _selectedCompanyId = firstCompany?.id;
    notifyListeners();

    if (_selectedCompanyId != null) {
      await _loadCompanyScopedData();
    }
  }

  // ── Filter: Overtime Type + Employee (batched, company-scoped) ──────────

  Future<void> _fetchFilterOptions({bool reset = false}) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;

    if (reset) {
      _filterOvertimeTypesPage = UtilsPaginatedList.initial();
      _filterEmployeesPage = UtilsPaginatedList.initial();
    }

    try {
      final result = await _repository.fetchOvertimeRecordUtils(
        companyId: companyId,
        overtimeType: true,
        overtimeTypeSearch: _filterOvertimeTypeSearch.isEmpty
            ? null
            : _filterOvertimeTypeSearch,
        employee: true,
        employeeSearch: _filterEmployeeSearch.isEmpty
            ? null
            : _filterEmployeeSearch,
      );
      _filterOvertimeTypesPage =
          result.overtimeTypes ?? UtilsPaginatedList.initial();
      _filterEmployeesPage = result.employees ?? UtilsPaginatedList.initial();
    } catch (_) {
      // Filter option loading failures are non-fatal; the fields just show fewer/no options.
    } finally {
      notifyListeners();
    }
  }

  Future<void> selectOvertimeType(int? id) async {
    if (id == _selectedOvertimeTypeId) return;
    _selectedOvertimeTypeId = id;
    notifyListeners();
    await fetchRecords();
  }

  Future<void> searchFilterOvertimeTypes(String query) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    _filterOvertimeTypeSearch = query;
    _filterOvertimeTypesPage = UtilsPaginatedList.initial();
    notifyListeners();

    try {
      final result = await _repository.fetchOvertimeRecordUtils(
        companyId: companyId,
        overtimeType: true,
        overtimeTypeSearch: query.isEmpty ? null : query,
      );
      _filterOvertimeTypesPage =
          result.overtimeTypes ?? UtilsPaginatedList.initial();
    } catch (_) {
    } finally {
      notifyListeners();
    }
  }

  Future<void> loadMoreFilterOvertimeTypes() async {
    final companyId = _selectedCompanyId;
    if (companyId == null ||
        _filterOvertimeTypesLoadingMore ||
        !_filterOvertimeTypesPage.hasMore) {
      return;
    }

    _filterOvertimeTypesLoadingMore = true;
    notifyListeners();

    try {
      final result = await _repository.fetchOvertimeRecordUtils(
        companyId: companyId,
        overtimeType: true,
        overtimeTypeSearch: _filterOvertimeTypeSearch.isEmpty
            ? null
            : _filterOvertimeTypeSearch,
        overtimeTypePageParams: _filterOvertimeTypesPage.nextPageQueryParams,
      );
      final page =
          result.overtimeTypes ??
          UtilsPaginatedList<OvertimeTypeRefModel>.initial();
      _filterOvertimeTypesPage = _filterOvertimeTypesPage.appendPage(page);
    } catch (_) {
    } finally {
      _filterOvertimeTypesLoadingMore = false;
      notifyListeners();
    }
  }

  Future<void> selectEmployee(String? id) async {
    if (id == _selectedEmployeeId) return;
    _selectedEmployeeId = id;
    notifyListeners();
    await fetchRecords();
  }

  Future<void> searchFilterEmployees(String query) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    _filterEmployeeSearch = query;
    _filterEmployeesPage = UtilsPaginatedList.initial();
    notifyListeners();

    try {
      final result = await _repository.fetchOvertimeRecordUtils(
        companyId: companyId,
        employee: true,
        employeeSearch: query.isEmpty ? null : query,
      );
      _filterEmployeesPage = result.employees ?? UtilsPaginatedList.initial();
    } catch (_) {
    } finally {
      notifyListeners();
    }
  }

  Future<void> loadMoreFilterEmployees() async {
    final companyId = _selectedCompanyId;
    if (companyId == null ||
        _filterEmployeesLoadingMore ||
        !_filterEmployeesPage.hasMore) {
      return;
    }

    _filterEmployeesLoadingMore = true;
    notifyListeners();

    try {
      final result = await _repository.fetchOvertimeRecordUtils(
        companyId: companyId,
        employee: true,
        employeeSearch: _filterEmployeeSearch.isEmpty
            ? null
            : _filterEmployeeSearch,
        employeePageParams: _filterEmployeesPage.nextPageQueryParams,
      );
      final page =
          result.employees ??
          UtilsPaginatedList<OvertimeEmployeeOptionModel>.initial();
      _filterEmployeesPage = _filterEmployeesPage.appendPage(page);
    } catch (_) {
    } finally {
      _filterEmployeesLoadingMore = false;
      notifyListeners();
    }
  }

  Future<void> selectStatus(String? status) async {
    if (status == _selectedStatus) return;
    _selectedStatus = status;
    notifyListeners();
    await fetchRecords();
  }

  // ── Form (create/update): Employee / Overtime Type / Pay Period ─────────
  //
  // None of these depend on each other — they only share the same company
  // scope — so a single company selection batches all three into one utils
  // call, per the §5 batching convention. State here is independent of the
  // filter drawer's own Employee/Overtime Type lists/search (the form lets
  // the user pick a different company than the one currently filtered).

  Future<void> loadFormEntities({required int companyId}) async {
    _formEmployeeSearch = '';
    _formOvertimeTypeSearch = '';
    _formPayPeriodSearch = '';
    _formEmployeesPage = UtilsPaginatedList.initial();
    _formOvertimeTypesPage = UtilsPaginatedList.initial();
    _formPayPeriodsPage = UtilsPaginatedList.initial();
    _formEmployeesLoading = true;
    _formOvertimeTypesLoading = true;
    _formPayPeriodsLoading = true;
    notifyListeners();

    try {
      final result = await _repository.fetchOvertimeRecordUtils(
        companyId: companyId,
        employee: true,
        overtimeType: true,
        payPeriod: true,
      );
      _formEmployeesPage = result.employees ?? UtilsPaginatedList.initial();
      _formOvertimeTypesPage =
          result.overtimeTypes ?? UtilsPaginatedList.initial();
      _formPayPeriodsPage = result.payPeriods ?? UtilsPaginatedList.initial();
    } catch (_) {
      // Non-fatal: the dropdowns just show no options.
    } finally {
      _formEmployeesLoading = false;
      _formOvertimeTypesLoading = false;
      _formPayPeriodsLoading = false;
      notifyListeners();
    }
  }

  Future<void> searchFormEmployees({
    required int companyId,
    required String query,
  }) async {
    _formEmployeeSearch = query;
    _formEmployeesLoading = true;
    _formEmployeesPage = UtilsPaginatedList.initial();
    notifyListeners();

    try {
      final result = await _repository.fetchOvertimeRecordUtils(
        companyId: companyId,
        employee: true,
        employeeSearch: query.isEmpty ? null : query,
      );
      _formEmployeesPage = result.employees ?? UtilsPaginatedList.initial();
    } catch (_) {
    } finally {
      _formEmployeesLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadMoreFormEmployees({required int companyId}) async {
    if (_formEmployeesLoadingMore || !_formEmployeesPage.hasMore) return;

    _formEmployeesLoadingMore = true;
    notifyListeners();

    try {
      final result = await _repository.fetchOvertimeRecordUtils(
        companyId: companyId,
        employee: true,
        employeeSearch: _formEmployeeSearch.isEmpty
            ? null
            : _formEmployeeSearch,
        employeePageParams: _formEmployeesPage.nextPageQueryParams,
      );
      final page =
          result.employees ??
          UtilsPaginatedList<OvertimeEmployeeOptionModel>.initial();
      _formEmployeesPage = _formEmployeesPage.appendPage(page);
    } catch (_) {
    } finally {
      _formEmployeesLoadingMore = false;
      notifyListeners();
    }
  }

  Future<void> searchFormOvertimeTypes({
    required int companyId,
    required String query,
  }) async {
    _formOvertimeTypeSearch = query;
    _formOvertimeTypesLoading = true;
    _formOvertimeTypesPage = UtilsPaginatedList.initial();
    notifyListeners();

    try {
      final result = await _repository.fetchOvertimeRecordUtils(
        companyId: companyId,
        overtimeType: true,
        overtimeTypeSearch: query.isEmpty ? null : query,
      );
      _formOvertimeTypesPage =
          result.overtimeTypes ?? UtilsPaginatedList.initial();
    } catch (_) {
    } finally {
      _formOvertimeTypesLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadMoreFormOvertimeTypes({required int companyId}) async {
    if (_formOvertimeTypesLoadingMore || !_formOvertimeTypesPage.hasMore) {
      return;
    }

    _formOvertimeTypesLoadingMore = true;
    notifyListeners();

    try {
      final result = await _repository.fetchOvertimeRecordUtils(
        companyId: companyId,
        overtimeType: true,
        overtimeTypeSearch: _formOvertimeTypeSearch.isEmpty
            ? null
            : _formOvertimeTypeSearch,
        overtimeTypePageParams: _formOvertimeTypesPage.nextPageQueryParams,
      );
      final page =
          result.overtimeTypes ??
          UtilsPaginatedList<OvertimeTypeRefModel>.initial();
      _formOvertimeTypesPage = _formOvertimeTypesPage.appendPage(page);
    } catch (_) {
    } finally {
      _formOvertimeTypesLoadingMore = false;
      notifyListeners();
    }
  }

  Future<void> searchFormPayPeriods({
    required int companyId,
    required String query,
  }) async {
    _formPayPeriodSearch = query;
    _formPayPeriodsLoading = true;
    _formPayPeriodsPage = UtilsPaginatedList.initial();
    notifyListeners();

    try {
      final result = await _repository.fetchOvertimeRecordUtils(
        companyId: companyId,
        payPeriod: true,
        payPeriodSearch: query.isEmpty ? null : query,
      );
      _formPayPeriodsPage = result.payPeriods ?? UtilsPaginatedList.initial();
    } catch (_) {
    } finally {
      _formPayPeriodsLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadMoreFormPayPeriods({required int companyId}) async {
    if (_formPayPeriodsLoadingMore || !_formPayPeriodsPage.hasMore) return;

    _formPayPeriodsLoadingMore = true;
    notifyListeners();

    try {
      final result = await _repository.fetchOvertimeRecordUtils(
        companyId: companyId,
        payPeriod: true,
        payPeriodSearch: _formPayPeriodSearch.isEmpty
            ? null
            : _formPayPeriodSearch,
        payPeriodPageParams: _formPayPeriodsPage.nextPageQueryParams,
      );
      final page =
          result.payPeriods ??
          UtilsPaginatedList<OvertimePayPeriodModel>.initial();
      _formPayPeriodsPage = _formPayPeriodsPage.appendPage(page);
    } catch (_) {
    } finally {
      _formPayPeriodsLoadingMore = false;
      notifyListeners();
    }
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
    if (_totalPages == null || page < 1 || page > (_totalPages ?? 1)) return;
    await fetchRecords(page: page);
  }

  Future<void> changePageSize(int pageSize) async {
    if (_pageSize == pageSize) return;
    _pageSize = pageSize;
    notifyListeners();
    await fetchRecords(page: 1);
  }

  // ── List CRUD ─────────────────────────────────────────────────────────────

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
      final response = await _repository.fetchOvertimeRecords(
        companyId: _selectedCompanyId,
        overtimeTypeId: _selectedOvertimeTypeId,
        employeeId: _selectedEmployeeId,
        status: _selectedStatus,
        search: _searchQuery,
        page: page,
        pageSize: _pageSize,
      );
      _records = response.results;
      _currentPage = response.currentPage;
      _totalPages = response.totalPages;
      _listStatus = response.results.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _listStatus = DataUiStatus.error;
      _listError = e.message ?? 'Failed to load overtime records';
      notifyListeners();
    } catch (_) {
      _listStatus = DataUiStatus.error;
      _listError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<bool> createRecord(Map<String, dynamic> data) async {
    bool success = false;
    try {
      await _repository.createOvertimeRecord(data);
      CustomToast.showToast(
        'Overtime record created successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to create overtime record',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    if (success) await fetchRecords();
    return success;
  }

  Future<bool> deleteRecord(int id) async {
    bool success = false;
    try {
      final message = await _repository.deleteOvertimeRecord(id);
      CustomToast.showToast(
        message ?? 'Overtime record deleted successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to delete overtime record',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    if (success) await fetchRecords();
    return success;
  }

  // ── History ───────────────────────────────────────────────────────────────

  Future<void> fetchHistoryById({required int id, bool force = false}) async {
    if (!force && _historyByIdStatus == DataUiStatus.loading) return;

    _historyByIdStatus = DataUiStatus.loading;
    _historyByIdError = null;
    notifyListeners();

    try {
      final result = await _repository.fetchOvertimeRecordHistoryById(id);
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
      'overtimeType': _selectedOvertimeTypeId,
      'employee': _selectedEmployeeId,
      'status': _selectedStatus,
      'search': _searchQuery,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as int?;
    _selectedOvertimeTypeId = state['overtimeType'] as int?;
    _selectedEmployeeId = state['employee'] as String?;
    _selectedStatus = state['status'] as String?;
    _searchQuery = state['search'] as String?;
    _restoredPage = state['page'] as int?;
    notifyListeners();
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetDataAndState() {
    _restoredPage = null;
    _utilsStatus = DataUiStatus.initial;
    _listStatus = DataUiStatus.initial;
    _historyByIdStatus = DataUiStatus.initial;
    _utilsError = null;
    _listError = null;
    _historyByIdError = null;

    _companies = const [];
    _selectedCompanyId = null;
    _status = const {};

    _filterOvertimeTypesPage = UtilsPaginatedList.initial();
    _filterOvertimeTypesLoadingMore = false;
    _filterOvertimeTypeSearch = '';
    _selectedOvertimeTypeId = null;

    _filterEmployeesPage = UtilsPaginatedList.initial();
    _filterEmployeesLoadingMore = false;
    _filterEmployeeSearch = '';
    _selectedEmployeeId = null;

    _selectedStatus = null;

    _formEmployeesPage = UtilsPaginatedList.initial();
    _formEmployeesLoading = false;
    _formEmployeesLoadingMore = false;
    _formEmployeeSearch = '';

    _formOvertimeTypesPage = UtilsPaginatedList.initial();
    _formOvertimeTypesLoading = false;
    _formOvertimeTypesLoadingMore = false;
    _formOvertimeTypeSearch = '';

    _formPayPeriodsPage = UtilsPaginatedList.initial();
    _formPayPeriodsLoading = false;
    _formPayPeriodsLoadingMore = false;
    _formPayPeriodSearch = '';

    _records = const [];
    _searchQuery = null;
    _currentPage = null;
    _totalPages = null;

    _historyById = null;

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
