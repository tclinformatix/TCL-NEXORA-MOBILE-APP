import 'dart:async';

import '../../repositories/assetManagementRepositories/asset_api_repository.dart';
import '../../routes/navigation_restorable.dart';
import '../../utils/common_primitives.dart';
import '../common/paged_list.dart';
import 'asset_pickers.dart';
import 'asset_setup_provider.dart';

/// A company's paged list with search and filters. The filters are keyed by the
/// API's query parameters.
abstract class AssetPagedListProvider<T> extends AssetCompanyProvider
    implements NavigationRestorable {
  AssetPagedListProvider(super.repository);

  /// The filter drawer's dropdowns.
  AssetOptionSource get options;

  /// What the list says it failed to load.
  String get listFailure;

  Future<AssetPage<T>> fetchPage({
    required String companyId,
    required Map<String, String> filters,
    String? search,
    required int page,
    required int pageSize,
    required CancelToken cancel,
  });

  /// What identifies [row], so a row that moved to another page is not shown
  /// twice.
  Object idOf(T row);

  /// Called with each page that arrives, for what it carries besides rows.
  void onPageLoaded(AssetPage<T> page) {}

  /// Loads the first page of every dropdown for [companyId] and the filters
  /// now set.
  Future<void> loadOptions();

  /// Filters that depend on [key] are dropped here, and their choices reloaded.
  void onFilterChanged(
    String key,
    String? value,
    Map<String, String> filters,
  ) {}

  @override
  Future<void> loadCompanyOptions() async {
    options.companyId = companyId;
    // Only the filter drawer needs them, so the list does not wait.
    unawaited(loadOptions());
  }

  @override
  void dispose() {
    list.reset();
    options.dispose();
    super.dispose();
  }

  // ── Filters ───────────────────────────────────────────────────────────────

  final Map<String, String> _filters = {};
  String? searchQuery;

  String? filter(String key) => _filters[key];
  Map<String, String> get filters => Map.unmodifiable(_filters);
  int get activeFilterCount => _filters.length;
  bool get hasActiveFilters => _filters.isNotEmpty || searchQuery != null;

  Future<void> setFilter(String key, String? value) {
    if (value == null) {
      _filters.remove(key);
    } else {
      _filters[key] = value;
    }
    onFilterChanged(key, value, _filters);
    return fetch();
  }

  Future<void> selectCompany(String? id) async {
    if (id == null || id == companyId) return;
    companyId = id;
    _filters.clear();
    options.companyId = id;
    unawaited(loadOptions());
    await fetch();
  }

  Future<void> search(String query) async {
    final next = query.trim().isEmpty ? null : query.trim();
    if (next == searchQuery) return;
    searchQuery = next;
    await fetch();
  }

  Future<void> resetFilters() {
    _filters.clear();
    searchQuery = null;
    unawaited(loadOptions());
    return fetch();
  }

  // ── List ──────────────────────────────────────────────────────────────────

  late final list = PagedList<T>(
    fetch: _fetchPage,
    idOf: idOf,
    notify: notifyListeners,
    failure: listFailure,
  );

  DataUiStatus get listStatus => list.status;
  String? get listError => list.error;
  List<T> get rows => list.items;

  /// Reads the list from the start, with the filters in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetch({bool silent = false}) async {
    if (companyId == null) return;
    await list.refresh(silent: silent);
  }

  Future<PageResult<T>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final result = await fetchPage(
      companyId: companyId!,
      filters: Map.of(_filters),
      search: searchQuery,
      page: page,
      pageSize: pageSize,
      cancel: cancel,
    );
    onPageLoaded(result);
    return (
      items: result.results,
      count: result.count,
      totalPages: result.totalPages,
    );
  }

  // ── Back navigation ───────────────────────────────────────────────────────

  @override
  Map<String, Object?>? captureNavigationState() => {
    'company': companyId,
    'filters': Map<String, String>.of(_filters),
    'search': searchQuery,
  };

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    companyId = state['company'] as String?;
    _filters
      ..clear()
      ..addAll(state['filters'] as Map<String, String>? ?? const {});
    searchQuery = state['search'] as String?;
  }
}
