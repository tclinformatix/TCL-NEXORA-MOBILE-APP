import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/payroll/pay_period_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/payrollRepositories/pay_period_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/pagination_utils.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../selection_mode_mixin.dart';
import '../../routes/navigation_restorable.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The Pay Periods list: a company's periods, newest first, filtered by status
/// and searched by name, with create / edit / delete / history, "generate
/// periods" and a selection mode for a bulk status update.
///
/// The selection set is [SelectionModeMixin]'s. Every period can be picked (the
/// server decides which status changes it will accept), but the selection is
/// per page: a period that is no longer on screen cannot be reviewed in the
/// confirmation, so it must not stay selected.
class PayPeriodProvider extends SafeChangeNotifier
    with SelectionModeMixin<int>
    implements NavigationRestorable {
  final PayPeriodRepository _repository;

  PayPeriodProvider({required PayPeriodRepository repository})
    : _repository = repository;

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  // ── Permissions ───────────────────────────────────────────────────────────

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;
  bool _hasUpdatePermission = false;
  bool _hasDeletePermission = false;
  bool _hasAuditViewPermission = false;
  bool _hasAuditViewModelPermission = false;

  /// `loading` until the (forced) permission check has answered, so the screen
  /// shows a spinner instead of flashing the no-permission view.
  DataUiStatus get permissionStatus => _permissionStatus;
  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;
  bool get hasUpdatePermission => _hasUpdatePermission;
  bool get hasDeletePermission => _hasDeletePermission;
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
        for (final action in const [
          PermissionAction.view,
          PermissionAction.create,
          PermissionAction.update,
          PermissionAction.delete,
          PermissionAction.auditView,
          PermissionAction.auditViewModel,
        ])
          PermissionCheckRequest(PermissionFeature.payPeriod, action),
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
    _permissionStatus = DataUiStatus.loaded;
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

  // ── Filters ───────────────────────────────────────────────────────────────

  List<PayPeriodCompany> _companies = const [];
  List<PayPeriodStatusOption> _statusOptions = PayPeriodStatusOption.defaults;
  int? _selectedCompanyId;
  String? _selectedStatus;
  String? _searchQuery;

  List<PayPeriodCompany> get filterCompanies => _companies;
  List<PayPeriodStatusOption> get statusOptions => _statusOptions;
  int? get selectedCompanyId => _selectedCompanyId;
  String? get selectedStatus => _selectedStatus;

  PayPeriodCompany? get selectedCompany {
    final id = _selectedCompanyId;
    if (id == null) return null;
    for (final c in _companies) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// Whether the list is narrowed by anything but the company.
  bool get hasActiveFilters => _selectedStatus != null || _searchQuery != null;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount => (_selectedStatus != null ? 1 : 0);

  // ── List data ─────────────────────────────────────────────────────────────

  List<PayPeriodModel> _payPeriods = const [];
  int? _currentPage;
  int? _totalPages;
  int _pageSize = PaginationUtils.defaultPageSize;

  /// Bumped per list request (and on reset): only the latest one may land, so a
  /// slow answer to an earlier filter can never overwrite a newer one.
  int _listToken = 0;

  List<PayPeriodModel> get payPeriods => _payPeriods;
  int? get currentPage => _currentPage;
  int? get totalPages => _totalPages;
  int get pageSize => _pageSize;

  bool get canGoPrevious => _currentPage != null && _currentPage! > 1;
  bool get canGoNext =>
      _currentPage != null &&
      _totalPages != null &&
      _currentPage! < _totalPages!;

  // ── History ───────────────────────────────────────────────────────────────

  AuditHistoryByIdResponse<PayPeriodHistoryByIdData>? _historyById;
  int? _lastHistoryByIdId;

  AuditHistoryByIdResponse<PayPeriodHistoryByIdData>? get historyById =>
      _historyById;

  // ── Quick view (the "View" sheet) ─────────────────────────────────────────

  DataUiStatus _detailStatus = DataUiStatus.initial;
  String? _detailError;
  PayPeriodDetail? _detail;
  int _detailToken = 0;

  DataUiStatus get detailStatus => _detailStatus;
  String? get detailError => _detailError;
  PayPeriodDetail? get detail => _detail;

  /// Loads one period's full serializer — the payroll dates the list leaves
  /// out. A late answer for a sheet that was closed (or reopened on another
  /// period) is dropped.
  Future<void> fetchDetail(int id) async {
    final token = ++_detailToken;
    _detail = null;
    _detailStatus = DataUiStatus.loading;
    _detailError = null;
    notifyListeners();

    try {
      final result = await _repository.fetchDetails(id);
      if (token != _detailToken) return;
      _detail = result;
      _detailStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      if (token != _detailToken) return;
      _detailStatus = DataUiStatus.error;
      _detailError = e.message ?? 'Failed to load the pay period';
      notifyListeners();
    } catch (_) {
      if (token != _detailToken) return;
      _detailStatus = DataUiStatus.error;
      _detailError = _networkError;
      notifyListeners();
    }
  }

  void clearDetail() {
    _detailToken++;
    _detail = null;
    _detailStatus = DataUiStatus.initial;
    _detailError = null;
  }

  // ── Selection mode (bulk status update) ───────────────────────────────────

  /// Bulk status update is an `update`; without it there is no selection mode.
  bool get canBulkUpdate => _hasUpdatePermission;

  /// The loaded page's ids: what "Select All" selects and what the checkbox's
  /// "all selected" state is measured against.
  List<int> get selectableIds =>
      _payPeriods.map((p) => p.id).toList(growable: false);

  List<PayPeriodModel> get selectedPeriods => _payPeriods
      .where((p) => selectedIds.contains(p.id))
      .toList(growable: false);

  /// Long-press entry point. Silent without the permission (a long-press has no
  /// visible affordance to explain it).
  void startSelectionMode(PayPeriodModel period) {
    if (!canBulkUpdate) return;
    enterSelectionMode(period.id);
  }

  /// The menu entry's route into selection mode, with nothing preselected.
  /// Returns false (after saying why) when there is nothing on the page to pick.
  bool startBulkSelection() {
    if (!canBulkUpdate) return false;
    if (_payPeriods.isEmpty) {
      CustomToast.showToast(
        'No pay periods on this page to update',
        type: ToastType.warning,
      );
      return false;
    }
    enterSelectionMode();
    return true;
  }

  void toggleItemSelection(PayPeriodModel period) => toggleSelection(period.id);

  void toggleSelectAll() {
    if (selectedCount >= selectableIds.length) {
      deselectAll();
    } else {
      selectAll(selectableIds);
    }
  }

  void _pruneSelection() {
    if (!isSelectionMode) return;
    final onPage = selectableIds.toSet();
    final keep = selectedIds.where(onPage.contains).toList();
    if (keep.length != selectedCount) selectAll(keep);
  }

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
      final utils = await _repository.fetchUtils();
      _companies = utils.companies;
      _statusOptions = utils.statuses;

      if (_companies.isNotEmpty &&
          !_companies.any((c) => c.id == _selectedCompanyId)) {
        _selectedCompanyId = _companies.first.id;
      }

      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();

      if (_selectedCompanyId != null) {
        await fetchPayPeriods();
      }
    } on ApiException catch (e) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load companies';
      notifyListeners();
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = _networkError;
      notifyListeners();
    }
  }

  Future<void> selectCompany(int? id) async {
    if (id == _selectedCompanyId) return;

    _selectedCompanyId = id;
    resetSelectionMode();
    clearHistoryById();
    notifyListeners();

    if (id != null) {
      await fetchPayPeriods();
    } else {
      _listToken++;
      _payPeriods = const [];
      _listStatus = DataUiStatus.initial;
      notifyListeners();
    }
  }

  Future<void> selectStatus(String? value) async {
    if (value == _selectedStatus) return;
    _selectedStatus = value;
    notifyListeners();
    await fetchPayPeriods();
  }

  /// Clears every filter and the search, back to the first company.
  Future<void> resetFilters() async {
    _selectedStatus = null;
    _searchQuery = null;
    _selectedCompanyId = _companies.firstOrNull?.id;
    resetSelectionMode();
    clearHistoryById();
    notifyListeners();

    if (_selectedCompanyId != null) {
      await fetchPayPeriods();
    }
  }

  // ── Search ────────────────────────────────────────────────────────────────

  Future<void> handleSearch(String query) async {
    final next = query.isEmpty ? null : query;
    if (next == _searchQuery) return;
    _searchQuery = next;
    await fetchPayPeriods();
  }

  Future<void> clearSearch() => handleSearch('');

  // ── Pagination ────────────────────────────────────────────────────────────

  Future<void> goToFirstPage() async {
    if (_currentPage == 1) return;
    await fetchPayPeriods(page: 1);
  }

  Future<void> goToPreviousPage() async {
    if (!canGoPrevious) return;
    await fetchPayPeriods(page: _currentPage! - 1);
  }

  Future<void> goToNextPage() async {
    if (!canGoNext) return;
    await fetchPayPeriods(page: _currentPage! + 1);
  }

  Future<void> goToLastPage() async {
    if (_currentPage == _totalPages) return;
    await fetchPayPeriods(page: _totalPages);
  }

  Future<void> jumpToPage(int page) async {
    if (_totalPages == null || page < 1 || page > (_totalPages ?? 1)) return;
    await fetchPayPeriods(page: page);
  }

  Future<void> changePageSize(int pageSize) async {
    if (_pageSize == pageSize) return;
    _pageSize = pageSize;
    notifyListeners();
    await fetchPayPeriods(page: 1);
  }

  // ── List ──────────────────────────────────────────────────────────────────

  Future<void> fetchPayPeriods({int? page}) async {
    final restoredPage = _takeRestoredPage();
    if (page == null && restoredPage != null && restoredPage != 1) {
      await fetchPayPeriods(page: restoredPage);
      // The data may have shrunk since the page was left.
      if (_listStatus == DataUiStatus.error) await fetchPayPeriods(page: 1);
      return;
    }
    final companyId = _selectedCompanyId;
    if (companyId == null) return;

    final token = ++_listToken;
    _listStatus = DataUiStatus.loading;
    _listError = null;
    notifyListeners();

    try {
      final response = await _repository.fetchPayPeriods(
        companyId: companyId,
        status: _selectedStatus,
        search: _searchQuery,
        page: page,
        pageSize: _pageSize,
      );
      if (token != _listToken) return;
      _payPeriods = response.results;
      _currentPage = response.currentPage;
      _totalPages = response.totalPages;
      _listStatus = response.results.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
      _pruneSelection();
      notifyListeners();
    } on ApiException catch (e) {
      if (token != _listToken) return;
      _listStatus = DataUiStatus.error;
      _listError = e.message ?? 'Failed to load pay periods';
      notifyListeners();
    } catch (_) {
      if (token != _listToken) return;
      _listStatus = DataUiStatus.error;
      _listError = _networkError;
      notifyListeners();
    }
  }

  /// Reloads the page the list is on after the details page changed (or
  /// removed) a period.
  Future<void> refreshList() => fetchPayPeriods(page: _currentPage);

  // ── Create / update / delete ──────────────────────────────────────────────

  Future<bool> createPayPeriod(Map<String, dynamic> data) async {
    bool success = false;
    try {
      await _repository.createPayPeriod(data);
      CustomToast.showToast(
        'Pay period created successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to create pay period',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    // The list is ordered by newest, so the new period is on the first page.
    if (success) await fetchPayPeriods(page: 1);
    return success;
  }

  Future<bool> updatePayPeriod(int id, Map<String, dynamic> data) async {
    bool success = false;
    try {
      await _repository.updatePayPeriod(id, data);
      CustomToast.showToast(
        'Pay period updated successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to update pay period',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    if (success) await fetchPayPeriods(page: _currentPage);
    return success;
  }

  Future<bool> deletePayPeriod(int id) async {
    bool success = false;
    try {
      await _repository.deletePayPeriod(id);
      CustomToast.showToast(
        'Pay period deleted successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to delete pay period',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    if (success) {
      // Deleting a page's only row would leave the current page past the end
      // (the backend answers 404 for it): step back one page.
      final page = _currentPage ?? 1;
      final emptiesPage = _payPeriods.length == 1 && page > 1;
      await fetchPayPeriods(page: emptiesPage ? page - 1 : page);
    }
    return success;
  }

  // ── Generate ──────────────────────────────────────────────────────────────

  /// Generates [count] consecutive periods for the selected company from
  /// [startDate] (`yyyy-MM-dd`). The length of each follows the company's
  /// payroll frequency, and a period that would overlap an existing one is
  /// skipped by the server — so none created is a warning, not an error.
  Future<bool> generatePeriods({
    required String startDate,
    required int count,
  }) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return false;

    PayPeriodGenerateResult? result;
    try {
      result = await _repository.generatePeriods({
        'company_id': companyId,
        'start_date': startDate,
        'periods_count': count,
      });
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to generate pay periods',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    if (result == null) return false;

    if (result.createdCount == 0) {
      CustomToast.showToast(
        'No pay periods were generated: the dates already overlap existing '
        'periods',
        type: ToastType.warning,
      );
    } else {
      CustomToast.showToast(
        'Generated ${result.createdCount} pay '
        'period${result.createdCount == 1 ? '' : 's'}',
        type: ToastType.success,
      );
    }
    await fetchPayPeriods(page: 1);
    return true;
  }

  // ── Bulk status update ────────────────────────────────────────────────────

  /// Sets [status] on the selected periods. The server applies it in one
  /// transaction, so a refusal changes nothing: the selection is kept for a
  /// retry. On success selection mode ends and the page reloads.
  Future<bool> bulkUpdateStatus(String status) async {
    final ids = selectedIds.toList(growable: false);
    if (ids.isEmpty) return false;

    PayPeriodBulkStatusResult? result;
    try {
      result = await _repository.bulkStatusUpdate(
        periodIds: ids,
        status: status,
      );
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to update the selected pay periods',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    if (result == null) return false;

    CustomToast.showToast(
      'Updated ${result.updatedCount} pay '
      'period${result.updatedCount == 1 ? '' : 's'}',
      type: ToastType.success,
    );
    exitSelectionMode();
    await refreshList();
    return true;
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
      _historyByIdError = _networkError;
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
      'status': _selectedStatus,
      'search': _searchQuery,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as int?;
    _selectedStatus = state['status'] as String?;
    _searchQuery = state['search'] as String?;
    _restoredPage = state['page'] as int?;
    notifyListeners();
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetDataAndState() {
    _restoredPage = null;
    _listToken++;

    _permissionStatus = DataUiStatus.initial;
    _utilsStatus = DataUiStatus.initial;
    _listStatus = DataUiStatus.initial;
    _historyByIdStatus = DataUiStatus.initial;
    _utilsError = null;
    _listError = null;
    _historyByIdError = null;

    _companies = const [];
    _statusOptions = PayPeriodStatusOption.defaults;
    _selectedCompanyId = null;
    _selectedStatus = null;
    _searchQuery = null;

    _payPeriods = const [];
    _currentPage = null;
    _totalPages = null;

    _historyById = null;
    _lastHistoryByIdId = null;
    clearDetail();

    resetSelectionMode();

    _hasViewPermission = false;
    _hasCreatePermission = false;
    _hasUpdatePermission = false;
    _hasDeletePermission = false;
    _hasAuditViewPermission = false;
    _hasAuditViewModelPermission = false;

    notifyListeners();
  }
}
