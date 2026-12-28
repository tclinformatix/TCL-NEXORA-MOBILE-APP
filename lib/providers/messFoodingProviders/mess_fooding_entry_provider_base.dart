import 'package:dio/dio.dart' show CancelToken;
import 'package:material_ui/material_ui.dart';

import '../../models/permission_models.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../common/paged_list.dart';
import 'mess_fooding_history_mixin.dart';
import 'mess_fooding_messages.dart';
import 'mess_fooding_permissions_mixin.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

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
  Future<PageResult<T>> requestPage({
    required int companyId,
    required int headerId,
    String? startDate,
    String? endDate,
    String? search,
    required int page,
    required int pageSize,
    required CancelToken cancelToken,
  });

  /// The row's own id: the list uses it to drop a row that arrives twice.
  @protected
  int idOf(T item);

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

  late final list = PagedList<T>(
    fetch: _fetchPage,
    idOf: idOf,
    notify: notifyListeners,
    failure: 'Failed to load the $entryName list',
  );
  String? _searchQuery;
  String? _startDate;
  String? _endDate;

  DataUiStatus get listStatus => list.status;
  String? get listError => list.error;
  List<T> get items => list.items;
  String? get startDate => _startDate;
  String? get endDate => _endDate;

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
    await fetchItems();
  }

  Future<void> clearSearch() => handleSearch('');

  /// `yyyy-MM-dd` or null. Both bounds sit inside the header's pay period; the
  /// backend filters with `date >= start` and `date <= end`.
  Future<void> selectStartDate(String? value) async {
    if (value == _startDate) return;
    _startDate = value;
    notifyListeners();
    await fetchItems();
  }

  Future<void> selectEndDate(String? value) async {
    if (value == _endDate) return;
    _endDate = value;
    notifyListeners();
    await fetchItems();
  }

  Future<void> resetFilters() async {
    _searchQuery = null;
    _startDate = null;
    _endDate = null;
    notifyListeners();
    await fetchItems();
  }

  // ── List ──────────────────────────────────────────────────────────────────

  /// Reads the list from the start, with the filters in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetchItems({bool silent = false}) async {
    if (_companyId == null || _headerId == null) return;
    await list.refresh(silent: silent);
  }

  Future<PageResult<T>> _fetchPage(int page, int pageSize, CancelToken cancel) {
    return requestPage(
      companyId: _companyId!,
      headerId: _headerId!,
      startDate: _startDate,
      endDate: _endDate,
      search: _searchQuery,
      page: page,
      pageSize: pageSize,
      cancelToken: cancel,
    );
  }

  // ── Create / update / delete ──────────────────────────────────────────────

  Future<bool> createItem(Map<String, dynamic> data) async {
    final success = await _mutate(
      () => requestCreate(data),
      successMessage: 'Mess fooding $entryName created successfully',
      failureMessage: 'Failed to create the $entryName',
    );
    // The newest entry sorts first.
    if (success) await fetchItems();
    return success;
  }

  Future<bool> updateItem(int id, Map<String, dynamic> data) async {
    final success = await _mutate(
      () => requestUpdate(id, data),
      successMessage: 'Mess fooding $entryName updated successfully',
      failureMessage: 'Failed to update the $entryName',
    );
    if (success) await fetchItems(silent: true);
    return success;
  }

  Future<bool> deleteItem(int id) async {
    final success = await _mutate(
      () => requestDelete(id),
      successMessage: 'Mess fooding $entryName deleted successfully',
      failureMessage: 'Failed to delete the $entryName',
    );
    if (success) await fetchItems(silent: true);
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
    resetPermissions();
    clearHistoryById();

    _companyId = null;
    _headerId = null;
    list.reset();
    _searchQuery = null;
    _startDate = null;
    _endDate = null;

    notifyListeners();
  }
}
