import 'package:material_ui/material_ui.dart';

import '../../models/messFooding/mess_fooding_common_models.dart';
import '../../models/permission_models.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/pagination_utils.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import 'mess_fooding_history_mixin.dart';
import 'mess_fooding_messages.dart';
import 'mess_fooding_permissions_mixin.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// One page of a header's entries, as the repository answered it.
class MessFoodingEntryPage<T> {
  final List<T> items;
  final MessFoodingPageInfo page;

  const MessFoodingEntryPage({required this.items, required this.page});
}

/// What a header's two entry lists have in common — the disbursements and the
/// collections are the same shape of tab: a paginated list scoped to one header,
/// searched and narrowed by a date range inside its pay period, with create,
/// update, delete and the audit history of each row.
///
/// A subclass names its permission feature and wraps the repository calls; the
/// provider is app-wide, so the tab resets it and calls [attach] when it opens
/// to say which header it shows.
abstract class MessFoodingEntryProviderBase<T> extends SafeChangeNotifier
    with MessFoodingPermissionsMixin, MessFoodingHistoryMixin {
  /// The permission feature of the entries (`mess-fooding-disbursement` …).
  String get feature;

  /// Actions to check on top of the standard six.
  List<String> get extraPermissionActions => const [];

  /// What the entry is called in a toast (`disbursement`, `collection record`).
  String get entryName;

  @protected
  Future<MessFoodingEntryPage<T>> requestPage({
    required int companyId,
    required int headerId,
    String? startDate,
    String? endDate,
    String? search,
    int? page,
    required int pageSize,
  });

  @protected
  Future<void> requestCreate(Map<String, dynamic> data);

  @protected
  Future<void> requestUpdate(int id, Map<String, dynamic> data);

  @protected
  Future<void> requestDelete(int id);

  // ── Scope ─────────────────────────────────────────────────────────────────

  int? _companyId;
  int? _headerId;

  int? get companyId => _companyId;
  int? get headerId => _headerId;

  /// Says which header the tab shows. The tab calls [resetState] first (which
  /// forgets the previous header's list, filters and search) and then this.
  void attach({required int headerId, required int companyId}) {
    _headerId = headerId;
    _companyId = companyId;
  }

  // ── Permissions ───────────────────────────────────────────────────────────

  bool get hasViewPermission => hasPermission(feature, PermissionAction.view);
  bool get hasCreatePermission =>
      hasPermission(feature, PermissionAction.create);
  bool get hasUpdatePermission =>
      hasPermission(feature, PermissionAction.update);
  bool get hasDeletePermission =>
      hasPermission(feature, PermissionAction.delete);
  bool get hasAuditViewPermission =>
      hasPermission(feature, PermissionAction.auditView);
  bool get hasAuditViewModelPermission =>
      hasPermission(feature, PermissionAction.auditViewModel);

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) {
    return loadPermissions(
      context: context,
      requests: [
        ...messFoodingStandardRequests(feature),
        for (final action in extraPermissionActions)
          PermissionCheckRequest(feature, action),
      ],
      forceRefresh: forceRefresh,
    );
  }

  // ── List state ────────────────────────────────────────────────────────────

  DataUiStatus _listStatus = DataUiStatus.initial;
  String? _listError;
  List<T> _items = const [];
  int? _currentPage;
  int? _totalPages;
  int _pageSize = PaginationUtils.defaultPageSize;
  String? _searchQuery;
  String? _startDate;
  String? _endDate;

  /// Bumped per list request (and on reset): only the latest one may land.
  int _listToken = 0;

  DataUiStatus get listStatus => _listStatus;
  String? get listError => _listError;
  List<T> get items => _items;
  int? get currentPage => _currentPage;
  int? get totalPages => _totalPages;
  int get pageSize => _pageSize;
  String? get startDate => _startDate;
  String? get endDate => _endDate;

  bool get canGoPrevious => _currentPage != null && _currentPage! > 1;
  bool get canGoNext =>
      _currentPage != null &&
      _totalPages != null &&
      _currentPage! < _totalPages!;

  /// Whether the list is narrowed by a search or a date.
  bool get hasActiveFilters =>
      _searchQuery != null || _startDate != null || _endDate != null;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_startDate != null ? 1 : 0) + (_endDate != null ? 1 : 0);

  // ── Filters ───────────────────────────────────────────────────────────────

  Future<void> handleSearch(String query) async {
    final next = query.isEmpty ? null : query;
    if (next == _searchQuery) return;
    _searchQuery = next;
    await fetchItems(page: 1);
  }

  Future<void> clearSearch() => handleSearch('');

  /// `yyyy-MM-dd` or null. Both bounds sit inside the header's pay period; the
  /// backend filters with `date >= start` and `date <= end`.
  Future<void> selectStartDate(String? value) async {
    if (value == _startDate) return;
    _startDate = value;
    notifyListeners();
    await fetchItems(page: 1);
  }

  Future<void> selectEndDate(String? value) async {
    if (value == _endDate) return;
    _endDate = value;
    notifyListeners();
    await fetchItems(page: 1);
  }

  Future<void> resetFilters() async {
    _searchQuery = null;
    _startDate = null;
    _endDate = null;
    notifyListeners();
    await fetchItems(page: 1);
  }

  // ── Pagination ────────────────────────────────────────────────────────────

  Future<void> goToFirstPage() async {
    if (_currentPage == 1) return;
    await fetchItems(page: 1);
  }

  Future<void> goToPreviousPage() async {
    if (!canGoPrevious) return;
    await fetchItems(page: _currentPage! - 1);
  }

  Future<void> goToNextPage() async {
    if (!canGoNext) return;
    await fetchItems(page: _currentPage! + 1);
  }

  Future<void> goToLastPage() async {
    if (_currentPage == _totalPages) return;
    await fetchItems(page: _totalPages);
  }

  Future<void> jumpToPage(int page) async {
    if (_totalPages == null || page < 1 || page > (_totalPages ?? 1)) return;
    await fetchItems(page: page);
  }

  Future<void> changePageSize(int pageSize) async {
    if (_pageSize == pageSize) return;
    _pageSize = pageSize;
    notifyListeners();
    await fetchItems(page: 1);
  }

  // ── List ──────────────────────────────────────────────────────────────────

  Future<void> fetchItems({int? page}) async {
    final companyId = _companyId;
    final headerId = _headerId;
    if (companyId == null || headerId == null) return;

    final token = ++_listToken;
    _listStatus = DataUiStatus.loading;
    _listError = null;
    notifyListeners();

    try {
      final response = await requestPage(
        companyId: companyId,
        headerId: headerId,
        startDate: _startDate,
        endDate: _endDate,
        search: _searchQuery,
        page: page,
        pageSize: _pageSize,
      );
      if (token != _listToken) return;
      _items = response.items;
      _currentPage = response.page.currentPage;
      _totalPages = response.page.totalPages;
      _listStatus = response.items.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      if (token != _listToken) return;
      _listStatus = DataUiStatus.error;
      _listError = e.message ?? 'Failed to load the $entryName list';
      notifyListeners();
    } catch (_) {
      if (token != _listToken) return;
      _listStatus = DataUiStatus.error;
      _listError = messFoodingNetworkError;
      notifyListeners();
    }
  }

  // ── Create / update / delete ──────────────────────────────────────────────

  Future<bool> createItem(Map<String, dynamic> data) async {
    final success = await _mutate(
      () => requestCreate(data),
      successMessage: 'Mess fooding $entryName created successfully',
      failureMessage: 'Failed to create the $entryName',
    );
    // The newest entry sorts first.
    if (success) await fetchItems(page: 1);
    return success;
  }

  Future<bool> updateItem(int id, Map<String, dynamic> data) async {
    final success = await _mutate(
      () => requestUpdate(id, data),
      successMessage: 'Mess fooding $entryName updated successfully',
      failureMessage: 'Failed to update the $entryName',
    );
    if (success) await fetchItems(page: _currentPage);
    return success;
  }

  Future<bool> deleteItem(int id) async {
    final success = await _mutate(
      () => requestDelete(id),
      successMessage: 'Mess fooding $entryName deleted successfully',
      failureMessage: 'Failed to delete the $entryName',
    );
    if (success) {
      // Deleting a page's only row would leave the current page past the end
      // (the backend answers 404 for it): step back one page.
      final page = _currentPage ?? 1;
      final emptiesPage = _items.length == 1 && page > 1;
      await fetchItems(page: emptiesPage ? page - 1 : page);
    }
    return success;
  }

  Future<bool> _mutate(
    Future<void> Function() request, {
    required String successMessage,
    required String failureMessage,
  }) async {
    try {
      await request();
      CustomToast.showToast(successMessage, type: ToastType.success);
      return true;
    } on ApiException catch (e) {
      CustomToast.showToast(e.message ?? failureMessage, type: ToastType.error);
    } catch (_) {
      CustomToast.showToast(messFoodingNetworkError, type: ToastType.error);
    }
    return false;
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  @mustCallSuper
  void resetState() {
    _listToken++;
    resetPermissions();
    clearHistoryById();

    _companyId = null;
    _headerId = null;
    _listStatus = DataUiStatus.initial;
    _listError = null;
    _items = const [];
    _currentPage = null;
    _totalPages = null;
    _searchQuery = null;
    _startDate = null;
    _endDate = null;

    notifyListeners();
  }
}
