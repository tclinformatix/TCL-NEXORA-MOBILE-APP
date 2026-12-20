import 'package:dio/dio.dart' show CancelToken;
import 'package:material_ui/material_ui.dart';

import '../../models/audit_history_models.dart';
import '../../models/offboarding/offboarding_common_models.dart';
import '../../models/offboarding/termination_models.dart';
import '../../repositories/offboardingRepositories/employee_termination_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import 'offboarding_history_mixin.dart';
import 'offboarding_messages.dart';
import 'offboarding_permissions_mixin.dart';
import '../../routes/navigation_restorable.dart';
import '../common/paged_list.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// State for the Employee Termination Management list screen: permissions, the
/// static utils (companies, types, reasons, initiators, statuses), the Company →
/// Employee / Notice Period Type filters (both scoped on the company) and the
/// Type / Reason / Initiated By / Status filters, search, the paginated list,
/// creating a termination and the audit history. Update / cancel / submit belong
/// to the details provider ([EmployeeTerminationDetailsProvider]).
class EmployeeTerminationsProvider extends SafeChangeNotifier
    with OffboardingPermissionsMixin, OffboardingHistoryMixin
    implements NavigationRestorable {
  final EmployeeTerminationRepository _repository;

  EmployeeTerminationsProvider({
    required EmployeeTerminationRepository repository,
  }) : _repository = repository;

  // ── Permissions ───────────────────────────────────────────────────────────

  @override
  String get permissionFeature =>
      PermissionFeature.employeeTerminationManagement;

  @override
  List<String> get permissionActions => const [
    PermissionAction.view,
    PermissionAction.create,
    PermissionAction.auditView,
    PermissionAction.auditViewModel,
  ];

  bool get hasViewPermission => hasPermission(PermissionAction.view);
  bool get hasCreatePermission => hasPermission(PermissionAction.create);
  bool get hasAuditViewPermission => hasPermission(PermissionAction.auditView);
  bool get hasAuditViewModelPermission =>
      hasPermission(PermissionAction.auditViewModel);

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) => checkPermissions(context: context, forceRefresh: forceRefresh);

  // ── Status ────────────────────────────────────────────────────────────────

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  DataUiStatus _createStatus = DataUiStatus.initial;

  String? _utilsError;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get listStatus => list.status;
  DataUiStatus get createStatus => _createStatus;
  String? get utilsError => _utilsError;
  String? get listError => list.error;

  // ── Utils + filters ───────────────────────────────────────────────────────

  List<OffboardingCompanyModel> _companies = const [];
  TerminationChoices _choices = TerminationChoices.empty;
  Map<String, String> _statuses = const {};

  int? _selectedCompanyId;
  String? _selectedEmployeeId;
  int? _selectedPolicyId;
  String? _selectedType;
  String? _selectedReason;
  String? _selectedInitiatedBy;
  String? _selectedStatus;
  String _searchQuery = '';

  final PagedOptionList<OffboardingEmployeeOption> _filterEmployees =
      PagedOptionList();
  final PagedOptionList<OffboardingNoticePolicyOption> _filterPolicies =
      PagedOptionList();

  List<OffboardingCompanyModel> get companies => _companies;

  /// Type / reason / initiated-by choices (the filters and the form).
  TerminationChoices get choices => _choices;

  /// Request status key → label; the built-in names until the utils answer.
  Map<String, String> get statuses =>
      _statuses.isEmpty ? offboardingDefaultStatuses : _statuses;

  int? get selectedCompanyId => _selectedCompanyId;
  String? get selectedEmployeeId => _selectedEmployeeId;
  int? get selectedPolicyId => _selectedPolicyId;
  String? get selectedType => _selectedType;
  String? get selectedReason => _selectedReason;
  String? get selectedInitiatedBy => _selectedInitiatedBy;
  String? get selectedStatus => _selectedStatus;
  String get searchQuery => _searchQuery;

  OffboardingCompanyModel? get selectedCompany {
    for (final company in companies) {
      if (company.id == _selectedCompanyId) return company;
    }
    return null;
  }

  List<OffboardingEmployeeOption> get filterEmployees => _filterEmployees.items;
  bool get filterEmployeesHasMore => _filterEmployees.hasMore;
  bool get filterEmployeesLoadingMore => _filterEmployees.isLoadingMore;

  List<OffboardingNoticePolicyOption> get filterPolicies =>
      _filterPolicies.items;
  bool get filterPoliciesHasMore => _filterPolicies.hasMore;
  bool get filterPoliciesLoadingMore => _filterPolicies.isLoadingMore;

  /// Whether a filter beyond the company narrows the list.
  bool get hasActiveFilters =>
      _selectedEmployeeId != null ||
      _selectedPolicyId != null ||
      _selectedType != null ||
      _selectedReason != null ||
      _selectedInitiatedBy != null ||
      _selectedStatus != null ||
      _searchQuery.isNotEmpty;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedEmployeeId != null ? 1 : 0) +
      (_selectedPolicyId != null ? 1 : 0) +
      (_selectedType != null ? 1 : 0) +
      (_selectedReason != null ? 1 : 0) +
      (_selectedInitiatedBy != null ? 1 : 0) +
      (_selectedStatus != null ? 1 : 0);

  // ── List ──────────────────────────────────────────────────────────────────

  late final list = PagedList<TerminationListItemModel>(
    fetch: _fetchPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load terminations',
  );
  List<TerminationListItemModel> get items => list.items;

  // ── Utils ─────────────────────────────────────────────────────────────────

  /// Loads the static utils, auto-selects the first company, then loads the
  /// company's employee / policy options and the first page of the list.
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
      final utils = await _repository.fetchStaticUtils();
      _companies = utils.companies;
      _choices = utils.choices;
      _statuses = utils.statuses;
      if (_selectedCompanyId == null && _companies.isNotEmpty) {
        _selectedCompanyId = _companies.first.id;
      }
      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (error) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = error.message ?? 'Failed to load termination filters';
      notifyListeners();
      return;
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = offboardingNetworkError;
      notifyListeners();
      return;
    }
    await Future.wait([_loadScopeFilterOptions(), fetchTerminations()]);
  }

  Future<void> _loadScopeFilterOptions() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    await Future.wait([
      _filterEmployees.search('', _employeeFetcher(companyId), notifyListeners),
      _filterPolicies.search('', _policyFetcher(companyId), notifyListeners),
    ]);
  }

  PagedOptionFetcher<OffboardingEmployeeOption> _employeeFetcher(
    int companyId,
  ) {
    return (search, pageParams) async {
      try {
        return await _repository.fetchEmployees(
          companyId: companyId,
          search: search,
          pageParams: pageParams,
        );
      } catch (_) {
        // Option loading is non-fatal: the dropdown just keeps what it has.
        return null;
      }
    };
  }

  PagedOptionFetcher<OffboardingNoticePolicyOption> _policyFetcher(
    int companyId,
  ) {
    return (search, pageParams) async {
      try {
        return await _repository.fetchPolicies(
          companyId: companyId,
          search: search,
          pageParams: pageParams,
        );
      } catch (_) {
        return null;
      }
    };
  }

  Future<void> selectCompany(int? id) async {
    if (id == _selectedCompanyId) return;
    _selectedCompanyId = id;
    _selectedEmployeeId = null;
    _selectedPolicyId = null;
    _filterEmployees.reset();
    _filterPolicies.reset();
    notifyListeners();
    await Future.wait([_loadScopeFilterOptions(), fetchTerminations()]);
  }

  Future<void> selectEmployee(String? id) =>
      _select(() => _selectedEmployeeId, (v) => _selectedEmployeeId = v, id);

  Future<void> selectPolicy(int? id) async {
    if (id == _selectedPolicyId) return;
    _selectedPolicyId = id;
    notifyListeners();
    await fetchTerminations();
  }

  Future<void> selectType(String? type) =>
      _select(() => _selectedType, (v) => _selectedType = v, type);

  Future<void> selectReason(String? reason) =>
      _select(() => _selectedReason, (v) => _selectedReason = v, reason);

  Future<void> selectInitiatedBy(String? initiatedBy) => _select(
    () => _selectedInitiatedBy,
    (v) => _selectedInitiatedBy = v,
    initiatedBy,
  );

  Future<void> selectStatus(String? status) =>
      _select(() => _selectedStatus, (v) => _selectedStatus = v, status);

  /// Sets one string filter and reloads from page one, unless it didn't change.
  Future<void> _select(
    String? Function() read,
    void Function(String?) write,
    String? value,
  ) async {
    if (value == read()) return;
    write(value);
    notifyListeners();
    await fetchTerminations();
  }

  Future<void> handleSearch(String query) async {
    final trimmed = query.trim();
    if (trimmed == _searchQuery) return;
    _searchQuery = trimmed;
    notifyListeners();
    await fetchTerminations();
  }

  Future<void> clearSearch() => handleSearch('');

  Future<void> searchFilterEmployees(String query) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    await _filterEmployees.search(
      query,
      _employeeFetcher(companyId),
      notifyListeners,
    );
  }

  Future<void> loadMoreFilterEmployees() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    await _filterEmployees.loadMore(
      _employeeFetcher(companyId),
      notifyListeners,
    );
  }

  Future<void> searchFilterPolicies(String query) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    await _filterPolicies.search(
      query,
      _policyFetcher(companyId),
      notifyListeners,
    );
  }

  Future<void> loadMoreFilterPolicies() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    await _filterPolicies.loadMore(_policyFetcher(companyId), notifyListeners);
  }

  /// Clears every filter and the search and returns to the first company.
  Future<void> resetFilters() async {
    _clearFilters();
    notifyListeners();
    await Future.wait([_loadScopeFilterOptions(), fetchTerminations()]);
  }

  void _clearFilters() {
    _selectedEmployeeId = null;
    _selectedPolicyId = null;
    _selectedType = null;
    _selectedReason = null;
    _selectedInitiatedBy = null;
    _selectedStatus = null;
    _searchQuery = '';
    _filterEmployees.reset();
    _filterPolicies.reset();
    _selectedCompanyId = _companies.isEmpty ? null : _companies.first.id;
  }

  // ── List fetch ────────────────────────────────────────────────────────────

  /// Reads the list from the start, with the filters in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetchTerminations({bool silent = false}) async {
    await list.refresh(silent: silent);
  }

  Future<PageResult<TerminationListItemModel>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    // The list is per company; an account with none has nothing to list.
    if (_selectedCompanyId == null) {
      return (
        items: const <TerminationListItemModel>[],
        count: 0,
        totalPages: 0,
      );
    }
    final result = await _repository.fetchTerminations(
      companyId: _selectedCompanyId!,
      employeeId: _selectedEmployeeId,
      type: _selectedType,
      reason: _selectedReason,
      initiatedBy: _selectedInitiatedBy,
      noticePeriodType: _selectedPolicyId,
      status: _selectedStatus,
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

  /// Reads the loaded rows again after the details screen changed a
  /// termination (the two providers share no state).
  Future<void> refreshAfterChange() => fetchTerminations(silent: true);

  // ── Create ────────────────────────────────────────────────────────────────

  /// Creates a Draft termination for `data.employeeId` and returns its id (null
  /// on failure), toasting the outcome and refreshing the list. The company never
  /// goes into the payload; a created termination is a Draft, submitted on the
  /// details page.
  Future<int?> createTermination(TerminationFormData data) async {
    _createStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      final created = await _repository.createTermination(data);
      _createStatus = DataUiStatus.loaded;
      CustomToast.showToast(
        'Termination created successfully',
        type: ToastType.success,
      );
      notifyListeners();
      await fetchTerminations();
      return created.id;
    } on ApiException catch (error) {
      _createStatus = DataUiStatus.error;
      CustomToast.showToast(
        error.message ?? 'Failed to create termination',
        type: ToastType.error,
      );
    } catch (_) {
      _createStatus = DataUiStatus.error;
      CustomToast.showToast(offboardingNetworkError, type: ToastType.error);
    }
    notifyListeners();
    return null;
  }

  // ── Audit history by id ───────────────────────────────────────────────────

  @override
  Future<AuditHistoryByIdResponse<OffboardingHistoryByIdData>>
  requestHistoryById(int id) => _repository.fetchHistoryById(id);

  // ── Back navigation ───────────────────────────────────────────────────────

  @override
  Map<String, Object?>? captureNavigationState() {
    return {
      'company': _selectedCompanyId,
      'employee': _selectedEmployeeId,
      'policy': _selectedPolicyId,
      'type': _selectedType,
      'reason': _selectedReason,
      'initiatedBy': _selectedInitiatedBy,
      'status': _selectedStatus,
      'search': _searchQuery,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as int?;
    _selectedEmployeeId = state['employee'] as String?;
    _selectedPolicyId = state['policy'] as int?;
    _selectedType = state['type'] as String?;
    _selectedReason = state['reason'] as String?;
    _selectedInitiatedBy = state['initiatedBy'] as String?;
    _selectedStatus = state['status'] as String?;
    _searchQuery = (state['search'] as String?) ?? '';
    notifyListeners();
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetDataAndState() {
    resetPermissions();
    resetHistory();

    _utilsStatus = DataUiStatus.initial;
    _createStatus = DataUiStatus.initial;
    _utilsError = null;

    _companies = const [];
    _choices = TerminationChoices.empty;
    _statuses = const {};
    _clearFilters();

    list.reset();
    notifyListeners();
  }
}
