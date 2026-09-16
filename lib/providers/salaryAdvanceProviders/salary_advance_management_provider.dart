import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../models/salaryAdvance/salary_advance_management_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/salaryAdvanceRepositories/salary_advance_management_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';

class SalaryAdvanceManagementProvider extends ChangeNotifier {
  final SalaryAdvanceManagementRepository _repository;

  SalaryAdvanceManagementProvider({
    required SalaryAdvanceManagementRepository repository,
  }) : _repository = repository;

  // ── Permissions ───────────────────────────────────────────────────────────

  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;
  bool _hasDeletePermission = false;
  bool _hasAuditViewPermission = false;
  bool _hasAuditViewModelPermission = false;
  DataUiStatus _actionPermissionStatus = DataUiStatus.initial;

  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;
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
          PermissionFeature.salaryAdvanceManagement,
          PermissionAction.view,
        ),
        PermissionCheckRequest(
          PermissionFeature.salaryAdvanceManagement,
          PermissionAction.create,
        ),
        PermissionCheckRequest(
          PermissionFeature.salaryAdvanceManagement,
          PermissionAction.delete,
        ),
        PermissionCheckRequest(
          PermissionFeature.salaryAdvanceManagement,
          PermissionAction.auditView,
        ),
        PermissionCheckRequest(
          PermissionFeature.salaryAdvanceManagement,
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

  List<SalaryAdvanceCompanyModel> _companies = const [];
  int? _selectedCompanyId;

  List<SalaryAdvanceCompanyModel> get filterCompanies => _companies;
  int? get selectedCompanyId => _selectedCompanyId;

  SalaryAdvanceCompanyModel? get selectedCompany {
    final id = _selectedCompanyId;
    if (id == null) return null;
    for (final c in _companies) {
      if (c.id == id) return c;
    }
    return null;
  }

  Map<String, String> _status = const {};
  Map<String, String> get statusMap => _status;
  List<SalaryAdvanceStatusOption> get statusOptions =>
      salaryAdvanceStatusOptionsFromMap(_status);

  String statusLabel(String key) => _status[key] ?? key;

  // ── Filter: Employee / Pay Period (single-select, paginated, company-scoped) ─

  UtilsPaginatedList<SalaryAdvanceEmployeeOptionModel> _filterEmployeesPage =
      UtilsPaginatedList.initial();
  bool _filterEmployeesLoadingMore = false;
  String _filterEmployeeSearch = '';
  String? _selectedEmployeeId;

  List<SalaryAdvanceEmployeeOptionModel> get filterEmployees =>
      _filterEmployeesPage.results;
  bool get filterEmployeesHasMore => _filterEmployeesPage.hasMore;
  bool get filterEmployeesLoadingMore => _filterEmployeesLoadingMore;
  String? get selectedEmployeeId => _selectedEmployeeId;

  UtilsPaginatedList<SalaryAdvancePayPeriodModel> _filterPayPeriodsPage =
      UtilsPaginatedList.initial();
  bool _filterPayPeriodsLoadingMore = false;
  String _filterPayPeriodSearch = '';
  int? _selectedPayPeriodId;

  List<SalaryAdvancePayPeriodModel> get filterPayPeriods =>
      _filterPayPeriodsPage.results;
  bool get filterPayPeriodsHasMore => _filterPayPeriodsPage.hasMore;
  bool get filterPayPeriodsLoadingMore => _filterPayPeriodsLoadingMore;
  int? get selectedPayPeriodId => _selectedPayPeriodId;

  String? _selectedStatus;
  String? get selectedStatus => _selectedStatus;

  String? _selectedStartDate;
  String? _selectedEndDate;
  String? get selectedStartDate => _selectedStartDate;
  String? get selectedEndDate => _selectedEndDate;

  // ── Form: Employee / Pay Period (independent of each other, both scoped
  // to whichever company the create form has selected) ────────────────────

  UtilsPaginatedList<SalaryAdvanceEmployeeOptionModel> _formEmployeesPage =
      UtilsPaginatedList.initial();
  bool _formEmployeesLoading = false;
  bool _formEmployeesLoadingMore = false;
  String _formEmployeeSearch = '';

  UtilsPaginatedList<SalaryAdvancePayPeriodModel> _formPayPeriodsPage =
      UtilsPaginatedList.initial();
  bool _formPayPeriodsLoading = false;
  bool _formPayPeriodsLoadingMore = false;
  String _formPayPeriodSearch = '';

  List<SalaryAdvanceEmployeeOptionModel> get formEmployees =>
      _formEmployeesPage.results;
  bool get formEmployeesHasMore => _formEmployeesPage.hasMore;
  bool get formEmployeesLoading => _formEmployeesLoading;
  bool get formEmployeesLoadingMore => _formEmployeesLoadingMore;

  List<SalaryAdvancePayPeriodModel> get formPayPeriods =>
      _formPayPeriodsPage.results;
  bool get formPayPeriodsHasMore => _formPayPeriodsPage.hasMore;
  bool get formPayPeriodsLoading => _formPayPeriodsLoading;
  bool get formPayPeriodsLoadingMore => _formPayPeriodsLoadingMore;

  // ── List data ─────────────────────────────────────────────────────────────

  List<SalaryAdvanceListItemModel> _salaryAdvances = const [];
  List<SalaryAdvanceListItemModel> get salaryAdvances => _salaryAdvances;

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

  AuditHistoryByIdResponse<SalaryAdvanceHistoryByIdData>? _historyById;
  AuditHistoryByIdResponse<SalaryAdvanceHistoryByIdData>? get historyById =>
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
      final staticUtils = await _repository.fetchUtils(static_: true);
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
    await fetchSalaryAdvances();
  }

  Future<void> selectCompany(int? id) async {
    if (id == _selectedCompanyId) return;

    _selectedCompanyId = id;
    _selectedEmployeeId = null;
    _selectedPayPeriodId = null;
    _filterEmployeeSearch = '';
    _filterPayPeriodSearch = '';
    _filterEmployeesPage = UtilsPaginatedList.initial();
    _filterPayPeriodsPage = UtilsPaginatedList.initial();
    clearHistoryById();
    notifyListeners();

    if (id != null) {
      await _loadCompanyScopedData();
    } else {
      _salaryAdvances = const [];
      _listStatus = DataUiStatus.initial;
      notifyListeners();
    }
  }

  Future<void> resetFilters() async {
    _selectedEmployeeId = null;
    _selectedPayPeriodId = null;
    _selectedStatus = null;
    _selectedStartDate = null;
    _selectedEndDate = null;
    _filterEmployeeSearch = '';
    _filterPayPeriodSearch = '';
    _filterEmployeesPage = UtilsPaginatedList.initial();
    _filterPayPeriodsPage = UtilsPaginatedList.initial();
    _searchQuery = null;

    final firstCompany = _companies.firstOrNull;
    _selectedCompanyId = firstCompany?.id;
    notifyListeners();

    if (_selectedCompanyId != null) {
      await _loadCompanyScopedData();
    }
  }

  // ── Filter: Employee + Pay Period (batched, company-scoped) ─────────────

  Future<void> _fetchFilterOptions({bool reset = false}) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;

    if (reset) {
      _filterEmployeesPage = UtilsPaginatedList.initial();
      _filterPayPeriodsPage = UtilsPaginatedList.initial();
    }

    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        employee: true,
        employeeSearch: _filterEmployeeSearch.isEmpty
            ? null
            : _filterEmployeeSearch,
        payPeriod: true,
        payPeriodSearch: _filterPayPeriodSearch.isEmpty
            ? null
            : _filterPayPeriodSearch,
      );
      _filterEmployeesPage = result.employees ?? UtilsPaginatedList.initial();
      _filterPayPeriodsPage = result.payPeriods ?? UtilsPaginatedList.initial();
    } catch (_) {
      // Filter option loading failures are non-fatal; the fields just show fewer/no options.
    } finally {
      notifyListeners();
    }
  }

  Future<void> selectEmployee(String? id) async {
    if (id == _selectedEmployeeId) return;
    _selectedEmployeeId = id;
    notifyListeners();
    await fetchSalaryAdvances();
  }

  Future<void> searchFilterEmployees(String query) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    _filterEmployeeSearch = query;
    _filterEmployeesPage = UtilsPaginatedList.initial();
    notifyListeners();

    try {
      final result = await _repository.fetchUtils(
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
      final result = await _repository.fetchUtils(
        companyId: companyId,
        employee: true,
        employeeSearch: _filterEmployeeSearch.isEmpty
            ? null
            : _filterEmployeeSearch,
        employeePageParams: _filterEmployeesPage.nextPageQueryParams,
      );
      final page =
          result.employees ??
          UtilsPaginatedList<SalaryAdvanceEmployeeOptionModel>.initial();
      _filterEmployeesPage = _filterEmployeesPage.appendPage(page);
    } catch (_) {
    } finally {
      _filterEmployeesLoadingMore = false;
      notifyListeners();
    }
  }

  Future<void> selectPayPeriod(int? id) async {
    if (id == _selectedPayPeriodId) return;
    _selectedPayPeriodId = id;
    notifyListeners();
    await fetchSalaryAdvances();
  }

  Future<void> searchFilterPayPeriods(String query) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    _filterPayPeriodSearch = query;
    _filterPayPeriodsPage = UtilsPaginatedList.initial();
    notifyListeners();

    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        payPeriod: true,
        payPeriodSearch: query.isEmpty ? null : query,
      );
      _filterPayPeriodsPage = result.payPeriods ?? UtilsPaginatedList.initial();
    } catch (_) {
    } finally {
      notifyListeners();
    }
  }

  Future<void> loadMoreFilterPayPeriods() async {
    final companyId = _selectedCompanyId;
    if (companyId == null ||
        _filterPayPeriodsLoadingMore ||
        !_filterPayPeriodsPage.hasMore) {
      return;
    }

    _filterPayPeriodsLoadingMore = true;
    notifyListeners();

    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        payPeriod: true,
        payPeriodSearch: _filterPayPeriodSearch.isEmpty
            ? null
            : _filterPayPeriodSearch,
        payPeriodPageParams: _filterPayPeriodsPage.nextPageQueryParams,
      );
      final page =
          result.payPeriods ??
          UtilsPaginatedList<SalaryAdvancePayPeriodModel>.initial();
      _filterPayPeriodsPage = _filterPayPeriodsPage.appendPage(page);
    } catch (_) {
    } finally {
      _filterPayPeriodsLoadingMore = false;
      notifyListeners();
    }
  }

  Future<void> selectStatus(String? status) async {
    if (status == _selectedStatus) return;
    _selectedStatus = status;
    notifyListeners();
    await fetchSalaryAdvances();
  }

  Future<void> selectStartDate(String? date) async {
    if (date == _selectedStartDate) return;
    _selectedStartDate = date;
    notifyListeners();
    await fetchSalaryAdvances();
  }

  Future<void> selectEndDate(String? date) async {
    if (date == _selectedEndDate) return;
    _selectedEndDate = date;
    notifyListeners();
    await fetchSalaryAdvances();
  }

  // ── Form (create): Employee / Pay Period ─────────────────────────────────
  //
  // Neither depends on the other — they only share the same company scope —
  // so a single company selection batches both into one utils call, per the
  // §5 batching convention. State here is independent of the filter
  // drawer's own Employee/Pay Period lists/search: the form lets the user
  // pick a different company than the one currently filtered.

  Future<void> loadFormEntities({required int companyId}) async {
    _formEmployeeSearch = '';
    _formPayPeriodSearch = '';
    _formEmployeesPage = UtilsPaginatedList.initial();
    _formPayPeriodsPage = UtilsPaginatedList.initial();
    _formEmployeesLoading = true;
    _formPayPeriodsLoading = true;
    notifyListeners();

    try {
      final result = await _repository.fetchUtils(
        companyId: companyId,
        employee: true,
        payPeriod: true,
      );
      _formEmployeesPage = result.employees ?? UtilsPaginatedList.initial();
      _formPayPeriodsPage = result.payPeriods ?? UtilsPaginatedList.initial();
    } catch (_) {
      // Non-fatal: the dropdowns just show no options.
    } finally {
      _formEmployeesLoading = false;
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
      final result = await _repository.fetchUtils(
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
      final result = await _repository.fetchUtils(
        companyId: companyId,
        employee: true,
        employeeSearch: _formEmployeeSearch.isEmpty
            ? null
            : _formEmployeeSearch,
        employeePageParams: _formEmployeesPage.nextPageQueryParams,
      );
      final page =
          result.employees ??
          UtilsPaginatedList<SalaryAdvanceEmployeeOptionModel>.initial();
      _formEmployeesPage = _formEmployeesPage.appendPage(page);
    } catch (_) {
    } finally {
      _formEmployeesLoadingMore = false;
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
      final result = await _repository.fetchUtils(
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
      final result = await _repository.fetchUtils(
        companyId: companyId,
        payPeriod: true,
        payPeriodSearch: _formPayPeriodSearch.isEmpty
            ? null
            : _formPayPeriodSearch,
        payPeriodPageParams: _formPayPeriodsPage.nextPageQueryParams,
      );
      final page =
          result.payPeriods ??
          UtilsPaginatedList<SalaryAdvancePayPeriodModel>.initial();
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
    await fetchSalaryAdvances();
  }

  Future<void> clearSearch() async {
    _searchQuery = null;
    await fetchSalaryAdvances();
  }

  // ── Pagination ────────────────────────────────────────────────────────────

  Future<void> goToFirstPage() async {
    if (_currentPage == 1) return;
    await fetchSalaryAdvances(page: 1);
  }

  Future<void> goToPreviousPage() async {
    if (!canGoPrevious) return;
    await fetchSalaryAdvances(page: _currentPage! - 1);
  }

  Future<void> goToNextPage() async {
    if (!canGoNext) return;
    await fetchSalaryAdvances(page: _currentPage! + 1);
  }

  Future<void> goToLastPage() async {
    if (_currentPage == _totalPages) return;
    await fetchSalaryAdvances(page: _totalPages);
  }

  Future<void> jumpToPage(int page) async {
    if (_totalPages == null || page < 1 || page > _totalPages!) return;
    await fetchSalaryAdvances(page: page);
  }

  Future<void> changePageSize(int pageSize) async {
    if (_pageSize == pageSize) return;
    _pageSize = pageSize;
    notifyListeners();
    await fetchSalaryAdvances(page: 1);
  }

  // ── List CRUD ─────────────────────────────────────────────────────────────

  Future<void> fetchSalaryAdvances({int? page}) async {
    if (_listStatus == DataUiStatus.loading) return;
    _listStatus = DataUiStatus.loading;
    _listError = null;
    notifyListeners();

    try {
      final response = await _repository.fetchSalaryAdvances(
        companyId: _selectedCompanyId,
        employeeId: _selectedEmployeeId,
        status: _selectedStatus,
        payPeriodId: _selectedPayPeriodId,
        startDate: _selectedStartDate,
        endDate: _selectedEndDate,
        search: _searchQuery,
        page: page,
        pageSize: _pageSize,
      );
      _salaryAdvances = response.results;
      _currentPage = response.currentPage;
      _totalPages = response.totalPages;
      _listStatus = response.results.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _listStatus = DataUiStatus.error;
      _listError = e.message ?? 'Failed to load salary advances';
      notifyListeners();
    } catch (_) {
      _listStatus = DataUiStatus.error;
      _listError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<bool> createSalaryAdvance(Map<String, dynamic> data) async {
    bool success = false;
    try {
      await _repository.createSalaryAdvance(data);
      CustomToast.showToast(
        'Salary advance created successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to create salary advance',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    if (success) await fetchSalaryAdvances();
    return success;
  }

  Future<bool> deleteSalaryAdvance(int id) async {
    bool success = false;
    try {
      final message = await _repository.deleteSalaryAdvance(id);
      CustomToast.showToast(
        message ?? 'Salary advance deleted successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to delete salary advance',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    if (success) await fetchSalaryAdvances();
    return success;
  }

  // ── History ───────────────────────────────────────────────────────────────

  Future<void> fetchHistoryById({required int id, bool force = false}) async {
    if (!force && _historyByIdStatus == DataUiStatus.loading) return;

    _historyByIdStatus = DataUiStatus.loading;
    _historyByIdError = null;
    notifyListeners();

    try {
      final result = await _repository.fetchHistoryById(id);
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

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetDataAndState() {
    _utilsStatus = DataUiStatus.initial;
    _listStatus = DataUiStatus.initial;
    _historyByIdStatus = DataUiStatus.initial;
    _utilsError = null;
    _listError = null;
    _historyByIdError = null;

    _companies = const [];
    _selectedCompanyId = null;
    _status = const {};

    _filterEmployeesPage = UtilsPaginatedList.initial();
    _filterEmployeesLoadingMore = false;
    _filterEmployeeSearch = '';
    _selectedEmployeeId = null;

    _filterPayPeriodsPage = UtilsPaginatedList.initial();
    _filterPayPeriodsLoadingMore = false;
    _filterPayPeriodSearch = '';
    _selectedPayPeriodId = null;

    _selectedStatus = null;
    _selectedStartDate = null;
    _selectedEndDate = null;

    _formEmployeesPage = UtilsPaginatedList.initial();
    _formEmployeesLoading = false;
    _formEmployeesLoadingMore = false;
    _formEmployeeSearch = '';

    _formPayPeriodsPage = UtilsPaginatedList.initial();
    _formPayPeriodsLoading = false;
    _formPayPeriodsLoadingMore = false;
    _formPayPeriodSearch = '';

    _salaryAdvances = const [];
    _searchQuery = null;
    _currentPage = null;
    _totalPages = null;

    _historyById = null;

    _hasViewPermission = false;
    _hasCreatePermission = false;
    _hasDeletePermission = false;
    _hasAuditViewPermission = false;
    _hasAuditViewModelPermission = false;
    _actionPermissionStatus = DataUiStatus.initial;

    notifyListeners();
  }
}
