import 'package:material_ui/material_ui.dart';

import '../../models/audit_history_models.dart';
import '../../models/messFooding/mess_fooding_common_models.dart';
import '../../models/messFooding/mess_fooding_header_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/messFoodingRepositories/mess_fooding_header_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/pagination_utils.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import 'mess_fooding_history_mixin.dart';
import 'mess_fooding_messages.dart';
import 'mess_fooding_permissions_mixin.dart';

/// Mess Fooding Management's list: the headers (one per mess fooding and pay
/// period) of a company, filtered by mess fooding, pay period and status, with
/// create and the audit history. A header opens a details page.
class MessFoodingHeaderProvider extends ChangeNotifier
    with MessFoodingPermissionsMixin, MessFoodingHistoryMixin {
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

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) {
    return loadPermissions(
      context: context,
      requests: messFoodingStandardRequests(_feature),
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
    if (_totalPages == null || page < 1 || page > _totalPages!) return;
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

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetDataAndState() {
    _listToken++;
    resetPermissions();
    clearHistoryById();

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
