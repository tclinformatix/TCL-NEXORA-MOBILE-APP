import 'package:material_ui/material_ui.dart';

import '../../models/audit_history_models.dart';
import '../../models/messFooding/mess_fooding_common_models.dart';
import '../../models/permission_models.dart';
import '../../models/messFooding/mess_fooding_header_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/messFoodingRepositories/mess_fooding_header_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/pagination_utils.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import '../selection_mode_mixin.dart';
import 'mess_fooding_history_mixin.dart';
import 'mess_fooding_messages.dart';
import 'mess_fooding_permissions_mixin.dart';
import '../../routes/navigation_restorable.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// Mess Fooding Management's list: the headers (one per mess fooding and pay
/// period) of a company, filtered by mess fooding, pay period and status, with
/// create, the audit history and a multi-select for bulk submit / finalize. A
/// header opens a details page.
class MessFoodingHeaderProvider extends SafeChangeNotifier
    with
        MessFoodingPermissionsMixin,
        MessFoodingHistoryMixin,
        SelectionModeMixin<int>
    implements NavigationRestorable {
  final MessFoodingHeaderRepository _repository;

  MessFoodingHeaderProvider({required MessFoodingHeaderRepository repository})
    : _repository = repository;

  // ── Permissions ───────────────────────────────────────────────────────────

  static const String _feature = PermissionFeature.messFoodingManagement;

  bool get hasViewPermission => hasPermission(_feature, PermissionAction.view);
  bool get hasCreatePermission =>
      hasPermission(_feature, PermissionAction.create);
  bool get hasAuditViewPermission =>
      hasPermission(_feature, PermissionAction.auditView);
  bool get hasAuditViewModelPermission =>
      hasPermission(_feature, PermissionAction.auditViewModel);
  bool get hasSubmitPermission =>
      hasPermission(_feature, PermissionAction.submit);
  bool get hasFinalizePermission =>
      hasPermission(_feature, PermissionAction.finalize);

  bool get hasExportPermission =>
      hasPermission(_feature, PermissionAction.export);

  /// Either move opens the multi-select (each button then needs its own).
  bool get hasBulkActionPermission =>
      hasSubmitPermission || hasFinalizePermission;

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) {
    return loadPermissions(
      context: context,
      requests: [
        ...messFoodingStandardRequests(_feature),
        PermissionCheckRequest(_feature, PermissionAction.submit),
        PermissionCheckRequest(_feature, PermissionAction.finalize),
        PermissionCheckRequest(_feature, PermissionAction.export),
      ],
      forceRefresh: forceRefresh,
    );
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

  // ── Filters ───────────────────────────────────────────────────────────────

  List<MessFoodingCompanyModel> _companies = const [];
  List<MessFoodingStatusOption> _statuses = defaultMessFoodingStatuses;
  int? _selectedCompanyId;
  int? _selectedMessFoodingId;
  int? _selectedPayPeriodId;
  String? _selectedStatus;
  String? _searchQuery;

  final PagedOptionList<MessFoodingOption> _filterMessFoodings =
      PagedOptionList<MessFoodingOption>();
  final PagedOptionList<MessFoodingPayPeriodModel> _filterPayPeriods =
      PagedOptionList<MessFoodingPayPeriodModel>();

  List<MessFoodingCompanyModel> get filterCompanies => _companies;
  List<MessFoodingStatusOption> get statusOptions => _statuses;
  int? get selectedCompanyId => _selectedCompanyId;
  int? get selectedMessFoodingId => _selectedMessFoodingId;
  int? get selectedPayPeriodId => _selectedPayPeriodId;
  String? get selectedStatus => _selectedStatus;

  MessFoodingCompanyModel? get selectedCompany {
    final id = _selectedCompanyId;
    if (id == null) return null;
    for (final c in _companies) {
      if (c.id == id) return c;
    }
    return null;
  }

  List<MessFoodingOption> get filterMessFoodings => _filterMessFoodings.items;
  bool get filterMessFoodingsHasMore => _filterMessFoodings.hasMore;
  bool get filterMessFoodingsLoadingMore => _filterMessFoodings.isLoadingMore;

  List<MessFoodingPayPeriodModel> get filterPayPeriods =>
      _filterPayPeriods.items;
  bool get filterPayPeriodsHasMore => _filterPayPeriods.hasMore;
  bool get filterPayPeriodsLoadingMore => _filterPayPeriods.isLoadingMore;

  /// Whether the list is narrowed by anything but the company.
  bool get hasActiveFilters =>
      _selectedMessFoodingId != null ||
      _selectedPayPeriodId != null ||
      _selectedStatus != null ||
      _searchQuery != null;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedMessFoodingId != null ? 1 : 0) +
      (_selectedPayPeriodId != null ? 1 : 0) +
      (_selectedStatus != null ? 1 : 0);

  // ── List data ─────────────────────────────────────────────────────────────

  List<MessFoodingHeaderModel> _headers = const [];
  int? _currentPage;
  int? _totalPages;
  int _pageSize = PaginationUtils.defaultPageSize;

  /// Bumped per list request (and on reset): only the latest one may land.
  int _listToken = 0;

  List<MessFoodingHeaderModel> get headers => _headers;
  int? get currentPage => _currentPage;
  int? get totalPages => _totalPages;
  int get pageSize => _pageSize;

  bool get canGoPrevious => _currentPage != null && _currentPage! > 1;
  bool get canGoNext =>
      _currentPage != null &&
      _totalPages != null &&
      _currentPage! < _totalPages!;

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
      final utils = await _repository.fetchStaticUtils();
      _companies = utils.companies;
      if (utils.statuses.isNotEmpty) _statuses = utils.statuses;

      if (_companies.isNotEmpty &&
          !_companies.any((c) => c.id == _selectedCompanyId)) {
        _selectedCompanyId = _companies.first.id;
      }

      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();

      if (_selectedCompanyId != null) {
        await Future.wait([_loadScopedFilters(), fetchHeaders()]);
      }
    } on ApiException catch (e) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load companies';
      notifyListeners();
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = messFoodingNetworkError;
      notifyListeners();
    }
  }

  Future<void> selectCompany(int? id) async {
    if (id == _selectedCompanyId) return;

    _selectedCompanyId = id;
    // Both lists are company-scoped, so their picks do not survive a change.
    _selectedMessFoodingId = null;
    _selectedPayPeriodId = null;
    _filterMessFoodings.reset();
    _filterPayPeriods.reset();
    clearHistoryById();
    resetSelectionMode();
    notifyListeners();

    if (id != null) {
      await Future.wait([_loadScopedFilters(), fetchHeaders()]);
    } else {
      _listToken++;
      _headers = const [];
      _listStatus = DataUiStatus.initial;
      notifyListeners();
    }
  }

  Future<void> selectMessFooding(int? id) async {
    if (id == _selectedMessFoodingId) return;
    _selectedMessFoodingId = id;
    notifyListeners();
    await fetchHeaders();
  }

  Future<void> selectPayPeriod(int? id) async {
    if (id == _selectedPayPeriodId) return;
    _selectedPayPeriodId = id;
    // The ticks belonged to the period that was; selection is offered again
    // once another is picked.
    resetSelectionMode();
    notifyListeners();
    await fetchHeaders();
  }

  Future<void> selectStatus(String? value) async {
    if (value == _selectedStatus) return;
    _selectedStatus = value;
    notifyListeners();
    await fetchHeaders();
  }

  /// Clears every filter and the search, back to the first company.
  Future<void> resetFilters() async {
    _selectedMessFoodingId = null;
    _selectedPayPeriodId = null;
    _selectedStatus = null;
    _searchQuery = null;
    _selectedCompanyId = _companies.firstOrNull?.id;
    _filterMessFoodings.reset();
    _filterPayPeriods.reset();
    clearHistoryById();
    resetSelectionMode();
    notifyListeners();

    if (_selectedCompanyId != null) {
      await Future.wait([_loadScopedFilters(), fetchHeaders()]);
    }
  }

  // ── Scoped filter lists (paged, server-searched) ──────────────────────────

  /// Both company-scoped lists in one utils call.
  Future<void> _loadScopedFilters() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    try {
      final response = await _repository.fetchScopedOptions(
        companyId: companyId,
        messFooding: true,
        payPeriods: true,
      );
      if (companyId != _selectedCompanyId) return;
      _filterMessFoodings.setPage(response.messFoodings);
      _filterPayPeriods.setPage(response.payPeriods);
    } catch (_) {
      // The filters just stay empty; the list itself is unaffected.
    }
    notifyListeners();
  }

  Future<UtilsPaginatedList<MessFoodingOption>?> _fetchMessFoodings(
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return null;
    try {
      final response = await _repository.fetchScopedOptions(
        companyId: companyId,
        messFooding: true,
        messFoodingSearch: search,
        pageParams: pageParams,
      );
      return response.messFoodings ??
          UtilsPaginatedList<MessFoodingOption>.initial();
    } catch (_) {
      return null;
    }
  }

  Future<UtilsPaginatedList<MessFoodingPayPeriodModel>?> _fetchPayPeriods(
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return null;
    try {
      final response = await _repository.fetchScopedOptions(
        companyId: companyId,
        payPeriods: true,
        payPeriodSearch: search,
        pageParams: pageParams,
      );
      return response.payPeriods ??
          UtilsPaginatedList<MessFoodingPayPeriodModel>.initial();
    } catch (_) {
      return null;
    }
  }

  Future<void> searchFilterMessFoodings(String query) =>
      _filterMessFoodings.search(query, _fetchMessFoodings, notifyListeners);
  Future<void> loadMoreFilterMessFoodings() =>
      _filterMessFoodings.loadMore(_fetchMessFoodings, notifyListeners);

  Future<void> searchFilterPayPeriods(String query) =>
      _filterPayPeriods.search(query, _fetchPayPeriods, notifyListeners);
  Future<void> loadMoreFilterPayPeriods() =>
      _filterPayPeriods.loadMore(_fetchPayPeriods, notifyListeners);

  // ── Search ────────────────────────────────────────────────────────────────

  Future<void> handleSearch(String query) async {
    final next = query.isEmpty ? null : query;
    if (next == _searchQuery) return;
    _searchQuery = next;
    await fetchHeaders();
  }

  Future<void> clearSearch() => handleSearch('');

  // ── Pagination ────────────────────────────────────────────────────────────

  Future<void> goToFirstPage() async {
    if (_currentPage == 1) return;
    await fetchHeaders(page: 1);
  }

  Future<void> goToPreviousPage() async {
    if (!canGoPrevious) return;
    await fetchHeaders(page: _currentPage! - 1);
  }

  Future<void> goToNextPage() async {
    if (!canGoNext) return;
    await fetchHeaders(page: _currentPage! + 1);
  }

  Future<void> goToLastPage() async {
    if (_currentPage == _totalPages) return;
    await fetchHeaders(page: _totalPages);
  }

  Future<void> jumpToPage(int page) async {
    if (_totalPages == null || page < 1 || page > (_totalPages ?? 1)) return;
    await fetchHeaders(page: page);
  }

  Future<void> changePageSize(int pageSize) async {
    if (_pageSize == pageSize) return;
    _pageSize = pageSize;
    notifyListeners();
    await fetchHeaders(page: 1);
  }

  // ── List ──────────────────────────────────────────────────────────────────

  Future<void> fetchHeaders({int? page}) async {
    final restoredPage = _takeRestoredPage();
    if (page == null && restoredPage != null && restoredPage != 1) {
      await fetchHeaders(page: restoredPage);
      // The data may have shrunk since the page was left.
      if (_listStatus == DataUiStatus.error) await fetchHeaders(page: 1);
      return;
    }
    final companyId = _selectedCompanyId;
    if (companyId == null) return;

    final token = ++_listToken;
    _listStatus = DataUiStatus.loading;
    _listError = null;
    notifyListeners();

    try {
      final response = await _repository.fetchHeaders(
        companyId: companyId,
        messFoodingId: _selectedMessFoodingId,
        payPeriodId: _selectedPayPeriodId,
        status: _selectedStatus,
        search: _searchQuery,
        page: page,
        pageSize: _pageSize,
      );
      if (token != _listToken) return;
      _headers = response.results;
      _currentPage = response.page.currentPage;
      _totalPages = response.page.totalPages;
      _listStatus = response.results.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
      _pruneSelection();
      notifyListeners();
    } on ApiException catch (e) {
      if (token != _listToken) return;
      _listStatus = DataUiStatus.error;
      _listError = e.message ?? 'Failed to load mess fooding headers';
      notifyListeners();
    } catch (_) {
      if (token != _listToken) return;
      _listStatus = DataUiStatus.error;
      _listError = messFoodingNetworkError;
      notifyListeners();
    }
  }

  /// Reloads the page on screen. The details page calls this after a change,
  /// since the two providers share no state; [afterDelete] steps back one page
  /// when the deleted header was the only row on a later page (the backend
  /// answers 404 for a page past the end).
  Future<void> refreshList({bool afterDelete = false}) async {
    if (_selectedCompanyId == null) return;
    final page = _currentPage ?? 1;
    final emptiesPage = afterDelete && _headers.length == 1 && page > 1;
    await fetchHeaders(page: emptiesPage ? page - 1 : page);
  }

  // ── Selection mode (bulk submit / finalize) ───────────────────────────────
  //
  // The state itself is SelectionModeMixin<int>'s. As on the web, selection is
  // offered once a pay period is filtered, so "select all" means the headers
  // of that period; a row is selectable when the user can move it on - a draft
  // they may submit or a submitted header they may finalize. It is per page.

  static const String _needsPayPeriod =
      'Filter by a pay period to select its headers';
  static const String _notSelectable =
      'Only draft headers can be submitted and submitted headers finalized';

  /// Whether the multi-select can be entered at all: a pay period is filtered
  /// and the user holds one of the two permissions.
  bool get canSelect => hasBulkActionPermission && _selectedPayPeriodId != null;

  /// Whether [header] is eligible for a bulk move - passed to
  /// `SelectableListItem.isSelectable`.
  bool isItemSelectable(MessFoodingHeaderModel header) =>
      (hasSubmitPermission && header.canSubmit) ||
      (hasFinalizePermission && header.canFinalize);

  /// The loaded page's selectable ids - what "Select All" selects.
  List<int> get selectableIds => _headers
      .where(isItemSelectable)
      .map((header) => header.id)
      .toList(growable: false);

  /// The app-bar menu's entry. Explains itself when it cannot start.
  void startMultiSelect() {
    if (!hasBulkActionPermission) return;
    if (_selectedPayPeriodId == null) {
      CustomToast.showToast(_needsPayPeriod, type: ToastType.warning);
      return;
    }
    enterSelectionMode();
  }

  /// The long press on a card. Silent without the permission (nothing on screen
  /// invites it), but explains a missing pay period or an ineligible row.
  void startSelectionMode(MessFoodingHeaderModel header) {
    if (!hasBulkActionPermission) return;
    if (_selectedPayPeriodId == null) {
      CustomToast.showToast(_needsPayPeriod, type: ToastType.warning);
      return;
    }
    if (!isItemSelectable(header)) {
      CustomToast.showToast(_notSelectable, type: ToastType.warning);
      return;
    }
    enterSelectionMode(header.id);
  }

  void toggleItemSelection(MessFoodingHeaderModel header) {
    if (!isItemSelectable(header)) {
      CustomToast.showToast(_notSelectable, type: ToastType.warning);
      return;
    }
    toggleSelection(header.id);
  }

  void toggleSelectAll() {
    if (selectedCount >= selectableIds.length) {
      deselectAll();
    } else {
      selectAll(selectableIds);
    }
  }

  /// Every list load drops ticks whose row left the screen.
  void _pruneSelection() {
    if (!isSelectionMode) return;
    final onPage = selectableIds.toSet();
    final keep = selectedIds.where(onPage.contains).toList();
    if (keep.length != selectedCount) selectAll(keep);
  }

  /// The selected headers a bulk submit applies to - a ticked row is one the
  /// user can move on, but only a draft can be submitted.
  List<MessFoodingHeaderModel> get submitRows => [
    for (final header in _headers)
      if (selectedIds.contains(header.id) &&
          hasSubmitPermission &&
          header.canSubmit)
        header,
  ];

  List<MessFoodingHeaderModel> get finalizeRows => [
    for (final header in _headers)
      if (selectedIds.contains(header.id) &&
          hasFinalizePermission &&
          header.canFinalize)
        header,
  ];

  bool _bulkRunning = false;

  /// True while a bulk call is in flight, so its buttons cannot be pressed twice.
  bool get isBulkRunning => _bulkRunning;

  /// Runs [action] on [headers] in one request. The backend moves each header on
  /// its own and reports them, so a result can hold failures; it comes back
  /// whole (null only when the call itself failed, which keeps the selection so
  /// it can be retried). A result leaves selection mode and reloads the page,
  /// since each header that moved changed status.
  Future<MessFoodingBulkActionResult?> performBulkAction({
    required MessFoodingBulkAction action,
    required List<MessFoodingHeaderModel> headers,
  }) async {
    final companyId = _selectedCompanyId;
    if (companyId == null || headers.isEmpty || _bulkRunning) return null;

    _bulkRunning = true;
    notifyListeners();
    MessFoodingBulkActionResult? result;
    try {
      result = await _repository.bulkAction(
        action: action,
        companyId: companyId,
        ids: [for (final header in headers) header.id],
      );
      final message = result.message.isNotEmpty
          ? result.message
          : '${result.successCount} header(s) ${action.pastTense}';
      CustomToast.showToast(
        message,
        type: result.hasFailures ? ToastType.warning : ToastType.success,
      );
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to ${action.verb} the selected headers',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(messFoodingNetworkError, type: ToastType.error);
    }
    _bulkRunning = false;
    if (result != null) {
      exitSelectionMode();
      await fetchHeaders(page: _currentPage);
    } else {
      notifyListeners();
    }
    return result;
  }

  // ── Pay period summary PDF ────────────────────────────────────────────────

  /// As many headers as one export may name.
  static const int _exportLimit = 500;

  /// Offered once a pay period is filtered: the report is of one period.
  bool get canExportSummary =>
      hasExportPermission && _selectedPayPeriodId != null;

  /// Every header of the filtered pay period, whatever the other filters.
  Future<List<MessFoodingHeaderModel>> fetchPeriodHeaders(
    int companyId,
    int payPeriodId,
  ) async {
    final response = await _repository.fetchHeaders(
      companyId: companyId,
      payPeriodId: payPeriodId,
      page: 1,
      pageSize: _exportLimit,
    );
    return response.results;
  }

  /// Downloads the summary; toasts the outcome.
  Future<bool> exportSummaryPdf({
    required int companyId,
    required int payPeriodId,
    List<int>? headerIds,
  }) async {
    try {
      final result = await _repository.exportSummaryPdf(
        companyId: companyId,
        payPeriodId: payPeriodId,
        headerIds: headerIds,
      );
      CustomToast.showToast(
        'Downloaded: ${result.fileName}',
        type: ToastType.success,
      );
      return true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to export summary PDF.',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(messFoodingNetworkError, type: ToastType.error);
    }
    return false;
  }

  // ── Create ────────────────────────────────────────────────────────────────

  /// Creates a header and answers it (null on failure), so the screen can open
  /// it — the next step is entering its disbursements and collections.
  Future<MessFoodingHeaderDetailModel?> createHeader(
    Map<String, dynamic> data,
  ) async {
    MessFoodingHeaderDetailModel? created;
    try {
      created = await _repository.createHeader(data);
      CustomToast.showToast(
        'Mess fooding header created successfully',
        type: ToastType.success,
      );
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to create mess fooding header',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(messFoodingNetworkError, type: ToastType.error);
    }
    // The newest header sorts first.
    if (created != null) await fetchHeaders(page: 1);
    return created;
  }

  // ── History ───────────────────────────────────────────────────────────────

  @override
  Future<AuditHistoryByIdResponse<MessFoodingHistoryByIdData>>
  requestHistoryById(int id) => _repository.fetchHistoryById(id);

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
      'messFooding': _selectedMessFoodingId,
      'payPeriod': _selectedPayPeriodId,
      'status': _selectedStatus,
      'search': _searchQuery,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as int?;
    _selectedMessFoodingId = state['messFooding'] as int?;
    _selectedPayPeriodId = state['payPeriod'] as int?;
    _selectedStatus = state['status'] as String?;
    _searchQuery = state['search'] as String?;
    _restoredPage = state['page'] as int?;
    notifyListeners();
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetDataAndState() {
    _restoredPage = null;
    _listToken++;
    resetPermissions();
    clearHistoryById();
    resetSelectionMode();
    _bulkRunning = false;

    _utilsStatus = DataUiStatus.initial;
    _listStatus = DataUiStatus.initial;
    _utilsError = null;
    _listError = null;

    _companies = const [];
    _statuses = defaultMessFoodingStatuses;
    _selectedCompanyId = null;
    _selectedMessFoodingId = null;
    _selectedPayPeriodId = null;
    _selectedStatus = null;
    _searchQuery = null;
    _filterMessFoodings.reset();
    _filterPayPeriods.reset();

    _headers = const [];
    _currentPage = null;
    _totalPages = null;

    notifyListeners();
  }
}
