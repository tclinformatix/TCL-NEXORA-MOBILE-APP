import 'package:material_ui/material_ui.dart';

import '../../models/audit_history_models.dart';
import '../../models/employee/employee_bulk_models.dart';
import '../../models/employee/employee_common_models.dart';
import '../../models/employee/employee_pay_item_models.dart';
import '../../models/permission_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/employeeRepositories/employee_pay_item_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import 'employee_provider_mixins.dart';
import '../../routes/navigation_restorable.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The permission actions a pay-item list asks for besides the usual four: the
/// umbrella `bulk_upload` and one per format.
const List<String> employeePayItemBulkActions = [
  PermissionAction.bulkUploadSnakeCase,
  PermissionAction.bulkUploadExcel,
  PermissionAction.bulkUploadCsv,
  PermissionAction.bulkUploadJson,
];

/// The state of a pay-item list screen: Employee Benefits and Employee
/// Deductions, which are the same list over a different feature key and
/// repository ([EmployeeBenefitsProvider] / [EmployeeDeductionsProvider] only
/// name those).
///
/// Edit and delete live on the details page; the list offers assign (one, or
/// several at once), bulk upload, the two audit trails and the filters: company
/// → type (scoped on the company) and the status, plus a search.
class EmployeePayItemsProvider extends SafeChangeNotifier
    with
        EmployeePermissionsMixin,
        EmployeePaginationMixin,
        EmployeeHistoryMixin implements NavigationRestorable {
  final EmployeePayItemRepository repository;

  /// The permission feature key (`employee-allowances` / `employee-deductions`):
  /// not the `employee` one the shared mixin's [hasPermission] reads.
  final String feature;

  EmployeePayItemsProvider({required this.repository, required this.feature});

  EmployeePayItemKind get kind => repository.kind;
  String get _noun => kind.isDeduction ? 'deduction' : 'benefit';

  // ── Permissions ───────────────────────────────────────────────────────────

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in const [
      PermissionAction.view,
      PermissionAction.create,
      PermissionAction.auditView,
      PermissionAction.auditViewModel,
      ...employeePayItemBulkActions,
    ])
      PermissionCheckRequest(feature, action),
  ];

  @override
  bool hasPermission(String action) => isGranted(feature, action);

  bool get hasViewPermission => hasPermission(PermissionAction.view);
  bool get hasCreatePermission => hasPermission(PermissionAction.create);
  bool get hasAuditViewPermission => hasPermission(PermissionAction.auditView);
  bool get hasAuditViewModelPermission =>
      hasPermission(PermissionAction.auditViewModel);

  /// The umbrella `bulk_upload` still grants every format on the backend, so it
  /// unlocks them all here too.
  bool hasBulkUploadFormat(EmployeeBulkFormat format) =>
      hasPermission(PermissionAction.bulkUploadSnakeCase) ||
      hasPermission(format.permissionAction);

  /// The formats the user may upload in.
  List<EmployeeBulkFormat> get bulkFormats => [
    for (final format in EmployeeBulkFormat.values)
      if (hasBulkUploadFormat(format)) format,
  ];

  bool get hasBulkUploadPermission => bulkFormats.isNotEmpty;

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) => checkPermissions(context: context, forceRefresh: forceRefresh);

  // ── Status ────────────────────────────────────────────────────────────────

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  DataUiStatus _optionsStatus = DataUiStatus.initial;
  DataUiStatus _listStatus = DataUiStatus.initial;

  String? _utilsError;
  String? _listError;

  DataUiStatus get utilsStatus => _utilsStatus;

  /// The company-scoped type list of the filter drawer. A failure leaves that
  /// dropdown empty; it never blocks the list.
  DataUiStatus get optionsStatus => _optionsStatus;
  DataUiStatus get listStatus => _listStatus;
  String? get utilsError => _utilsError;
  String? get listError => _listError;

  // ── Filters ───────────────────────────────────────────────────────────────

  List<EmployeeCompanyOption> _companies = const [];
  int? _selectedCompanyId;
  int? _selectedTypeId;
  bool? _selectedStatus;
  String _searchQuery = '';

  final PagedOptionList<EmployeePayItemTypeOption> _types = PagedOptionList();

  List<EmployeeCompanyOption> get companies => _companies;
  int? get selectedCompanyId => _selectedCompanyId;
  int? get selectedTypeId => _selectedTypeId;

  /// `true` = active records, `false` = inactive, `null` = every status.
  bool? get selectedStatus => _selectedStatus;
  String get searchQuery => _searchQuery;

  EmployeeCompanyOption? get selectedCompany {
    for (final company in _companies) {
      if (company.id == _selectedCompanyId) return company;
    }
    return null;
  }

  List<EmployeePayItemTypeOption> get typeOptions => _types.items;
  bool get typesHasMore => _types.hasMore;
  bool get typesLoadingMore => _types.isLoadingMore;

  /// Whether the list is narrowed by anything but the company.
  bool get hasActiveFilters =>
      _selectedTypeId != null ||
      _selectedStatus != null ||
      _searchQuery.isNotEmpty;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedTypeId != null ? 1 : 0) +
      (_selectedStatus != null ? 1 : 0);

  // ── List data ─────────────────────────────────────────────────────────────

  List<EmployeePayItem> _items = const [];
  int _listSerial = 0;

  List<EmployeePayItem> get items => _items;

  // ── Utils / company selection ─────────────────────────────────────────────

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
      final utils = await repository.fetchUtils();
      _companies = utils.companies;
      if (_companies.isNotEmpty &&
          !_companies.any((c) => c.id == _selectedCompanyId)) {
        _selectedCompanyId = _companies.first.id;
      }
      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load filters';
      notifyListeners();
      return;
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = employeeNetworkError;
      notifyListeners();
      return;
    }

    // The list is what the user is waiting for; the drawer's list loads
    // alongside it.
    if (_selectedCompanyId != null) {
      await Future.wait([fetchItems(page: 1), _loadScopedOptions()]);
    }
  }

  Future<void> _loadScopedOptions() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;

    _optionsStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      final response = await repository.fetchScopedOptions(
        companyId: companyId,
        types: true,
      );
      // A company switched in the meantime has already reset this list.
      if (companyId != _selectedCompanyId) return;
      _types.setPage(response.types);
      _optionsStatus = DataUiStatus.loaded;
    } catch (_) {
      if (companyId != _selectedCompanyId) return;
      _optionsStatus = DataUiStatus.error;
    }
    notifyListeners();
  }

  void _resetScopedOptions() {
    _types.reset();
    _optionsStatus = DataUiStatus.initial;
  }

  Future<UtilsPaginatedList<EmployeePayItemTypeOption>?> _fetchTypes(
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return null;
    try {
      final response = await repository.fetchScopedOptions(
        companyId: companyId,
        types: true,
        typeSearch: search,
        pageParams: pageParams,
      );
      return response.types ??
          UtilsPaginatedList<EmployeePayItemTypeOption>.initial();
    } catch (_) {
      return null;
    }
  }

  Future<void> searchTypes(String query) =>
      _types.search(query, _fetchTypes, notifyListeners);
  Future<void> loadMoreTypes() => _types.loadMore(_fetchTypes, notifyListeners);

  Future<void> selectCompany(int? id) async {
    if (id == _selectedCompanyId) return;

    _selectedCompanyId = id;
    // The type belongs to the company; the status doesn't.
    _selectedTypeId = null;
    _resetScopedOptions();
    resetHistory();
    notifyListeners();

    if (id != null) {
      await Future.wait([fetchItems(page: 1), _loadScopedOptions()]);
    } else {
      _listSerial++;
      _items = const [];
      _listStatus = DataUiStatus.initial;
      notifyListeners();
    }
  }

  Future<void> selectType(int? id) async {
    if (id == _selectedTypeId) return;
    _selectedTypeId = id;
    notifyListeners();
    await fetchItems(page: 1);
  }

  Future<void> selectStatus(bool? value) async {
    if (value == _selectedStatus) return;
    _selectedStatus = value;
    notifyListeners();
    await fetchItems(page: 1);
  }

  /// Clears every filter and the search, back to the first company.
  Future<void> resetFilters() async {
    _selectedTypeId = null;
    _selectedStatus = null;
    _searchQuery = '';
    final firstCompany = _companies.firstOrNull?.id;
    final companyChanged = firstCompany != _selectedCompanyId;
    _selectedCompanyId = firstCompany;
    // The company's own type list was searched by the user; start it over.
    _resetScopedOptions();
    resetHistory();
    notifyListeners();

    if (_selectedCompanyId != null) {
      await Future.wait([fetchItems(page: 1), _loadScopedOptions()]);
    } else if (companyChanged) {
      _listSerial++;
      _items = const [];
      _listStatus = DataUiStatus.initial;
      notifyListeners();
    }
  }

  // ── Search ────────────────────────────────────────────────────────────────

  Future<void> handleSearch(String query) async {
    final trimmed = query.trim();
    if (trimmed == _searchQuery) return;
    _searchQuery = trimmed;
    notifyListeners();
    await fetchItems(page: 1);
  }

  Future<void> clearSearch() => handleSearch('');

  // ── List ──────────────────────────────────────────────────────────────────

  @override
  Future<void> loadPage({int? page}) => fetchItems(page: page);

  Future<void> fetchItems({int? page}) async {
    final restoredPage = _takeRestoredPage();
    if (page == null && restoredPage != null && restoredPage != 1) {
      await fetchItems(page: restoredPage);
      // The data may have shrunk since the page was left.
      if (_listStatus == DataUiStatus.error) await fetchItems(page: 1);
      return;
    }
    final companyId = _selectedCompanyId;
    if (companyId == null) return;

    final serial = ++_listSerial;
    _listStatus = DataUiStatus.loading;
    _listError = null;
    notifyListeners();

    try {
      final result = await repository.fetchItems(
        companyId: companyId,
        typeId: _selectedTypeId,
        isActive: _selectedStatus,
        search: _searchQuery,
        page: page,
        pageSize: pageSize,
      );
      if (serial != _listSerial) return;
      _items = result.results;
      setPageInfo(
        currentPage: result.page.currentPage,
        totalPages: result.page.totalPages,
      );
      _listStatus = result.results.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (serial != _listSerial) return;
      _listStatus = DataUiStatus.error;
      _listError = e.message ?? 'Failed to load employee ${_noun}s';
    } catch (_) {
      if (serial != _listSerial) return;
      _listStatus = DataUiStatus.error;
      _listError = employeeNetworkError;
    }
    notifyListeners();
  }

  /// Reloads the page the list is on after the details page changed a record,
  /// or after a bulk upload imported rows. After a delete, a page that held only
  /// that row steps back one page (the backend answers 404 for a page past the
  /// end).
  Future<void> refreshList({bool afterDelete = false}) {
    final page = currentPage ?? 1;
    final emptiesPage = afterDelete && _items.length == 1 && page > 1;
    return fetchItems(page: emptiesPage ? page - 1 : page);
  }

  // ── Create ────────────────────────────────────────────────────────────────

  /// The list is newest first, so after a create it goes back to its first page
  /// to show it. True when created; a refusal (an inactive type, an amount over
  /// the cap…) is toasted with the backend's words.
  Future<bool> createItem(Map<String, dynamic> data) async {
    bool success = false;
    try {
      await repository.create(data);
      CustomToast.showToast(
        'Employee $_noun created successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to create the employee $_noun',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(employeeNetworkError, type: ToastType.error);
    }
    if (success) await fetchItems(page: 1);
    return success;
  }

  /// Assigns several records in one call. All or nothing: a refusal names the
  /// row and nothing is created. True when created.
  Future<bool> bulkCreate(List<Map<String, dynamic>> items) async {
    bool success = false;
    try {
      final count = await repository.bulkCreate(items);
      CustomToast.showToast(
        'Successfully created $count employee $_noun${count == 1 ? '' : 's'}',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to assign the ${_noun}s',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(employeeNetworkError, type: ToastType.error);
    }
    if (success) await fetchItems(page: 1);
    return success;
  }

  // ── History ───────────────────────────────────────────────────────────────

  @override
  Future<AuditHistoryByIdResponse<EmployeeHistoryByIdData>> requestHistoryById(
    String id,
  ) => repository.fetchHistoryById(id);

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
      'page': currentPage ?? _restoredPage,
      'company': _selectedCompanyId,
      'type': _selectedTypeId,
      'status': _selectedStatus,
      'search': _searchQuery,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as int?;
    _selectedTypeId = state['type'] as int?;
    _selectedStatus = state['status'] as bool?;
    _searchQuery = (state['search'] as String?) ?? '';
    _restoredPage = state['page'] as int?;
    notifyListeners();
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetDataAndState() {
    _restoredPage = null;
    _listSerial++;
    resetPermissions();
    resetHistory();

    _utilsStatus = DataUiStatus.initial;
    _listStatus = DataUiStatus.initial;
    _utilsError = null;
    _listError = null;

    _companies = const [];
    _selectedCompanyId = null;
    _selectedTypeId = null;
    _selectedStatus = null;
    _searchQuery = '';
    _resetScopedOptions();

    _items = const [];
    resetPagination();

    notifyListeners();
  }
}

/// Employee Benefits' list state. Its own type so both lists can be registered
/// app-wide.
class EmployeeBenefitsProvider extends EmployeePayItemsProvider {
  EmployeeBenefitsProvider({required EmployeeBenefitRepository repository})
    : super(
        repository: repository,
        feature: PermissionFeature.employeeAllowances,
      );
}

/// Employee Deductions' list state.
class EmployeeDeductionsProvider extends EmployeePayItemsProvider {
  EmployeeDeductionsProvider({required EmployeeDeductionRepository repository})
    : super(
        repository: repository,
        feature: PermissionFeature.employeeDeductions,
      );
}
