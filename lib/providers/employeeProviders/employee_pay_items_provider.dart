import 'package:dio/dio.dart' show CancelToken;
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
import '../common/paged_list.dart';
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
    with EmployeePermissionsMixin, EmployeeHistoryMixin
    implements NavigationRestorable {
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

  String? _utilsError;

  DataUiStatus get utilsStatus => _utilsStatus;

  /// The company-scoped type list of the filter drawer. A failure leaves that
  /// dropdown empty; it never blocks the list.
  DataUiStatus get optionsStatus => _optionsStatus;
  DataUiStatus get listStatus => list.status;
  String? get utilsError => _utilsError;
  String? get listError => list.error;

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
      (_selectedTypeId != null ? 1 : 0) + (_selectedStatus != null ? 1 : 0);

  // ── List data ─────────────────────────────────────────────────────────────

  late final list = PagedList<EmployeePayItem>(
    fetch: _fetchPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load employee ${_noun}s',
  );

  List<EmployeePayItem> get items => list.items;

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
      await Future.wait([fetchItems(), _loadScopedOptions()]);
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
      await Future.wait([fetchItems(), _loadScopedOptions()]);
    } else {
      list.reset();
      notifyListeners();
    }
  }

  Future<void> selectType(int? id) async {
    if (id == _selectedTypeId) return;
    _selectedTypeId = id;
    notifyListeners();
    await fetchItems();
  }

  Future<void> selectStatus(bool? value) async {
    if (value == _selectedStatus) return;
    _selectedStatus = value;
    notifyListeners();
    await fetchItems();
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
      await Future.wait([fetchItems(), _loadScopedOptions()]);
    } else if (companyChanged) {
      list.reset();
      notifyListeners();
    }
  }

  // ── Search ────────────────────────────────────────────────────────────────

  Future<void> handleSearch(String query) async {
    final trimmed = query.trim();
    if (trimmed == _searchQuery) return;
    _searchQuery = trimmed;
    notifyListeners();
    await fetchItems();
  }

  Future<void> clearSearch() => handleSearch('');

  // ── List ──────────────────────────────────────────────────────────────────

  /// Reads the list from the start, with the filters in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetchItems({bool silent = false}) async {
    if (_selectedCompanyId == null) return;
    await list.refresh(silent: silent);
  }

  Future<PageResult<EmployeePayItem>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final result = await repository.fetchItems(
      companyId: _selectedCompanyId!,
      typeId: _selectedTypeId,
      isActive: _selectedStatus,
      search: _searchQuery,
      page: page,
      pageSize: pageSize,
      cancelToken: cancel,
    );
    return (
      items: result.results,
      count: result.page.count,
      totalPages: result.page.totalPages,
    );
  }

  /// Reads the loaded rows again and keeps the place on screen, after a change
  /// made here or on the details page.
  Future<void> refreshList() => fetchItems(silent: true);

  // ── Create ────────────────────────────────────────────────────────────────

  /// The list is newest first, so after a create it is read again from the
  /// top to show it. True when created; a refusal (an inactive type, an amount over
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
    if (success) await fetchItems();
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
    if (success) await fetchItems();
    return success;
  }

  // ── History ───────────────────────────────────────────────────────────────

  @override
  Future<AuditHistoryByIdResponse<EmployeeHistoryByIdData>> requestHistoryById(
    String id,
  ) => repository.fetchHistoryById(id);

  // ── Back navigation ───────────────────────────────────────────────────────

  @override
  Map<String, Object?>? captureNavigationState() {
    return {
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
    notifyListeners();
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetDataAndState() {
    resetPermissions();
    resetHistory();

    _utilsStatus = DataUiStatus.initial;
    _utilsError = null;

    _companies = const [];
    _selectedCompanyId = null;
    _selectedTypeId = null;
    _selectedStatus = null;
    _searchQuery = '';
    _resetScopedOptions();

    list.reset();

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
