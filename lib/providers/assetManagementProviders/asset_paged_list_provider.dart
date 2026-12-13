import 'dart:async';

import '../../repositories/assetManagementRepositories/asset_api_repository.dart';
import '../../routes/navigation_restorable.dart';
import '../../utils/common_primitives.dart';
import '../../utils/pagination_utils.dart';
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
  });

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
    return fetch(page: 1);
  }

  Future<void> selectCompany(String? id) async {
    if (id == null || id == companyId) return;
    companyId = id;
    _filters.clear();
    options.companyId = id;
    unawaited(loadOptions());
    await fetch(page: 1);
  }

  Future<void> search(String query) async {
    final next = query.trim().isEmpty ? null : query.trim();
    if (next == searchQuery) return;
    searchQuery = next;
    await fetch(page: 1);
  }

  Future<void> resetFilters() {
    _filters.clear();
    searchQuery = null;
    unawaited(loadOptions());
    return fetch(page: 1);
  }

  // ── List ──────────────────────────────────────────────────────────────────

  DataUiStatus listStatus = DataUiStatus.initial;
  String? listError;
  List<T> rows = const [];
  int currentPage = 1;
  int totalPages = 1;
  int pageSize = PaginationUtils.defaultPageSize;
  int? _restoredPage;

  /// Only the latest list request may land.
  int _token = 0;

  bool get canGoPrevious => currentPage > 1;
  bool get canGoNext => currentPage < totalPages;

  Future<void> jumpToPage(int page) async {
    if (page < 1 || page > totalPages) return;
    await fetch(page: page);
  }

  Future<void> changePageSize(int size) async {
    if (size == pageSize) return;
    pageSize = size;
    await fetch(page: 1);
  }

  Future<void> fetch({int? page}) async {
    final company = companyId;
    if (company == null) return;
    final restored = _restoredPage;
    _restoredPage = null;
    final wanted = page ?? restored ?? currentPage;
    final token = ++_token;
    listStatus = DataUiStatus.loading;
    listError = null;
    notifyListeners();

    try {
      final result = await fetchPage(
        companyId: company,
        filters: Map.of(_filters),
        search: searchQuery,
        page: wanted,
        pageSize: pageSize,
      );
      if (token != _token) return;
      onPageLoaded(result);
      rows = result.results;
      currentPage = result.currentPage;
      totalPages = result.totalPages < 1 ? 1 : result.totalPages;
      listStatus = rows.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
    } catch (e) {
      if (token != _token) return;
      // The page asked for may no longer exist.
      if (wanted > 1) return fetch(page: 1);
      listStatus = DataUiStatus.error;
      listError = assetErrorText(e, listFailure);
    }
    notifyListeners();
  }

  // ── Back navigation ───────────────────────────────────────────────────────

  @override
  Map<String, Object?>? captureNavigationState() => {
    'company': companyId,
    'filters': Map<String, String>.of(_filters),
    'search': searchQuery,
    'page': currentPage,
  };

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    companyId = state['company'] as String?;
    _filters
      ..clear()
      ..addAll(state['filters'] as Map<String, String>? ?? const {});
    searchQuery = state['search'] as String?;
    _restoredPage = state['page'] as int?;
  }
}
