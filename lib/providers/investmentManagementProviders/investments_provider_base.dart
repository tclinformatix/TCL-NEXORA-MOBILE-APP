import 'package:dio/dio.dart' show CancelToken;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/investmentManagement/investment_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/investmentManagementRepositories/investment_repository_base.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../common/paged_list.dart';
import '../permissions_provider.dart';
import '../../routes/navigation_restorable.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// State shared by the two investment list screens (My Investment Requests and
/// Employee Investment Management): permissions, the static utils (investment
/// types, statuses, companies), the Investment Type / Fiscal Year / Status
/// filters, search, the paginated list and the create call.
///
/// A subclass names the permission feature, may ask for extra permission actions
/// (read them with [hasPermission]), exposes its own `createInvestment` (built on
/// [runCreate]) and can scope the list further — the HR feature adds a Company
/// and an Employee — through [companyFilterId] / [employeeFilterId] and the
/// [onStaticUtilsLoaded] / [loadScopeFilterOptions] / [clearScopeFilters] hooks.
/// Update / cancel / submit belong to the details provider
/// ([InvestmentDetailsProviderBase]).
abstract class InvestmentsProviderBase extends SafeChangeNotifier
    implements NavigationRestorable {
  @protected
  final InvestmentRepositoryBase repository;
  final String permissionFeature;
  final List<String> _permissionActions;

  InvestmentsProviderBase({
    required this.repository,
    required this.permissionFeature,
    List<String> extraPermissionActions = const [],
  }) : _permissionActions = [
         PermissionAction.view,
         PermissionAction.create,
         ...extraPermissionActions,
       ];

  // ── Permissions ───────────────────────────────────────────────────────────

  final Map<String, bool> _permissions = {};
  DataUiStatus _permissionStatus = DataUiStatus.initial;

  DataUiStatus get permissionStatus => _permissionStatus;
  bool hasPermission(String action) => _permissions[action] ?? false;
  bool get hasViewPermission => hasPermission(PermissionAction.view);
  bool get hasCreatePermission => hasPermission(PermissionAction.create);

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();

    final permissionsProvider = context.read<PermissionsProvider>();
    final results = await permissionsProvider.bulkCheckPermissions(
      requests: [
        for (final action in _permissionActions)
          PermissionCheckRequest(permissionFeature, action),
      ],
      userId:
          permissionsProvider.loadedUserId ??
          context.read<AuthProvider>().currentUser!.username,
      forceRefresh: forceRefresh,
    );

    for (final result in results) {
      _permissions[result.action] = result.allowed;
    }
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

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

  List<InvestmentCompanyModel> _companies = const [];
  Map<String, String> _investmentTypes = const {};
  Map<String, String> _statuses = const {};
  String? _selectedInvestmentType;
  String? _selectedFiscalYear;
  String? _selectedStatus;
  String _searchQuery = '';

  List<InvestmentCompanyModel> get companies => _companies;

  /// Investment type key → label (the filter and the form).
  Map<String, String> get investmentTypes => _investmentTypes;

  /// Declaration status key → label.
  Map<String, String> get statuses => _statuses;
  String? get selectedInvestmentType => _selectedInvestmentType;
  String? get selectedFiscalYear => _selectedFiscalYear;
  String? get selectedStatus => _selectedStatus;
  String get searchQuery => _searchQuery;

  /// The years the Fiscal Year filter offers (three either side of this one).
  List<String> get fiscalYearOptions => investmentFiscalYearOptions();

  /// Whether a filter beyond the always-on scope narrows the list. A subclass
  /// with more filters extends it.
  bool get hasActiveFilters =>
      _selectedInvestmentType != null ||
      _selectedFiscalYear != null ||
      _selectedStatus != null ||
      _searchQuery.isNotEmpty;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedInvestmentType != null ? 1 : 0) +
      (_selectedFiscalYear != null ? 1 : 0) +
      (_selectedStatus != null ? 1 : 0);

  /// The company the list is scoped to, sent as `company_id`. Only the HR
  /// feature has one.
  @protected
  int? get companyFilterId => null;

  /// The employee the list is narrowed to, sent as `employee_id`. Only the HR
  /// feature has one.
  @protected
  String? get employeeFilterId => null;

  /// Called once the static utils have arrived and before the first list fetch:
  /// pick a default scope (the HR feature auto-selects the first company).
  @protected
  void onStaticUtilsLoaded() {}

  /// Called alongside the first list fetch (and after a reset): load the options
  /// of whatever scope filters the subclass has.
  @protected
  Future<void> loadScopeFilterOptions() async {}

  /// Called when the filters are reset: put the subclass's scope filters back to
  /// their defaults.
  @protected
  void clearScopeFilters() {}

  // ── List ──────────────────────────────────────────────────────────────────

  late final list = PagedList<InvestmentListItemModel>(
    fetch: _fetchPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load investment declarations',
  );
  List<InvestmentListItemModel> get items => list.items;

  // ── Utils ─────────────────────────────────────────────────────────────────

  /// Loads the static utils, lets the subclass pick its default scope, then loads
  /// the scope's options and the first page of the list. An account with no
  /// company still gets its list, just unscoped.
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
      final utils = await repository.fetchStaticUtils();
      _companies = utils.companies;
      _investmentTypes = utils.investmentTypes;
      _statuses = utils.declarationStatuses;
      onStaticUtilsLoaded();
      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (error) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = error.message ?? 'Failed to load investment filters';
      notifyListeners();
      return;
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
      return;
    }
    await Future.wait([loadScopeFilterOptions(), fetchInvestments()]);
  }

  Future<void> selectInvestmentType(String? type) async {
    if (type == _selectedInvestmentType) return;
    _selectedInvestmentType = type;
    notifyListeners();
    await fetchInvestments();
  }

  Future<void> selectFiscalYear(String? year) async {
    if (year == _selectedFiscalYear) return;
    _selectedFiscalYear = year;
    notifyListeners();
    await fetchInvestments();
  }

  Future<void> selectStatus(String? status) async {
    if (status == _selectedStatus) return;
    _selectedStatus = status;
    notifyListeners();
    await fetchInvestments();
  }

  Future<void> handleSearch(String query) async {
    final trimmed = query.trim();
    if (trimmed == _searchQuery) return;
    _searchQuery = trimmed;
    notifyListeners();
    await fetchInvestments();
  }

  Future<void> clearSearch() => handleSearch('');

  /// Clears every filter and the search, and puts the subclass's scope back to
  /// its default (the HR feature returns to the first company).
  Future<void> resetFilters() async {
    _selectedInvestmentType = null;
    _selectedFiscalYear = null;
    _selectedStatus = null;
    _searchQuery = '';
    clearScopeFilters();
    notifyListeners();
    await Future.wait([loadScopeFilterOptions(), fetchInvestments()]);
  }

  // ── List fetch + pagination ───────────────────────────────────────────────

  /// Reads the list from the start, with the filters in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetchInvestments({bool silent = false}) async {
    await list.refresh(silent: silent);
  }

  Future<PageResult<InvestmentListItemModel>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final result = await repository.fetchInvestments(
      companyId: companyFilterId,
      employeeId: employeeFilterId,
      investmentType: _selectedInvestmentType,
      fiscalYear: _selectedFiscalYear,
      status: _selectedStatus,
      search: _searchQuery,
      page: page,
      pageSize: pageSize,
      cancelToken: cancel,
    );
    return (
      items: result.results,
      count: result.count,
      totalPages: result.totalPages,
    );
  }

  /// Reads the loaded rows again after the details screen changed a declaration
  /// (the two providers share no state).
  Future<void> refreshAfterChange() => fetchInvestments(silent: true);

  // ── Create ────────────────────────────────────────────────────────────────

  /// Runs a subclass's create call: toasts the outcome, refreshes the list on
  /// success and returns the new declaration's id (null on failure) so the screen
  /// can open it — a created declaration is a Draft, submitted on the details
  /// page.
  @protected
  Future<int?> runCreate(
    Future<InvestmentDetailModel> Function() create,
  ) async {
    _createStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      final created = await create();
      _createStatus = DataUiStatus.loaded;
      CustomToast.showToast(
        'Investment declaration created successfully',
        type: ToastType.success,
      );
      notifyListeners();
      await fetchInvestments();
      return created.id;
    } on ApiException catch (error) {
      _createStatus = DataUiStatus.error;
      CustomToast.showToast(
        error.message ?? 'Failed to create investment declaration',
        type: ToastType.error,
      );
    } catch (_) {
      _createStatus = DataUiStatus.error;
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    notifyListeners();
    return null;
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  // ── Back navigation ───────────────────────────────────────────────────────

  @override
  Map<String, Object?>? captureNavigationState() {
    return {
      'investmentType': _selectedInvestmentType,
      'fiscalYear': _selectedFiscalYear,
      'status': _selectedStatus,
      'search': _searchQuery,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedInvestmentType = state['investmentType'] as String?;
    _selectedFiscalYear = state['fiscalYear'] as String?;
    _selectedStatus = state['status'] as String?;
    _searchQuery = (state['search'] as String?) ?? '';
    notifyListeners();
  }

  /// Clears every field. A subclass resets its own state first, then calls this
  /// so listeners are notified once.
  void resetDataAndState() {
    _permissions.clear();
    _permissionStatus = DataUiStatus.initial;

    _utilsStatus = DataUiStatus.initial;
    _createStatus = DataUiStatus.initial;
    _utilsError = null;

    _companies = const [];
    _investmentTypes = const {};
    _statuses = const {};
    _selectedInvestmentType = null;
    _selectedFiscalYear = null;
    _selectedStatus = null;
    _searchQuery = '';
    clearScopeFilters();

    list.reset();
    notifyListeners();
  }
}
