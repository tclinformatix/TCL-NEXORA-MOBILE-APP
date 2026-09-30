import 'package:flutter/foundation.dart';

import '../../models/utils_paginated_list_model.dart';

/// Fetches one page of a paginated utils list. [search] is the server-side
/// search text (null when empty) and [pageParams] the previous page's
/// `nextPageQueryParams` (null for the first page). Returns null on failure
/// so a failed search / "Load More" leaves what is already shown untouched.
typedef PagedOptionFetcher<T> =
    Future<UtilsPaginatedList<T>?> Function(
      String? search,
      Map<String, dynamic>? pageParams,
    );

/// State + behaviour for one paginated `utils` dropdown list: the loaded
/// pages, its server-side search text and a "Load More" flag.
///
/// Owned by a provider (which supplies its own `notifyListeners` as [notify])
/// so several such lists can live side by side without repeating the same
/// search / append / stale-response bookkeeping. A response that arrives after
/// the list was searched again or reset is discarded.
class PagedOptionList<T> {
  UtilsPaginatedList<T> _page = UtilsPaginatedList<T>.initial();
  String _searchText = '';
  bool _isLoadingMore = false;
  int _token = 0;

  List<T> get items => _page.results;
  bool get hasMore => _page.hasMore;
  bool get isLoadingMore => _isLoadingMore;
  String get searchText => _searchText;

  /// Replaces the list with an already fetched first page (e.g. one that was
  /// batched into a multi-flag utils call).
  void setPage(UtilsPaginatedList<T>? page) {
    _token++;
    _page = page ?? UtilsPaginatedList<T>.initial();
  }

  void reset() {
    _token++;
    _page = UtilsPaginatedList<T>.initial();
    _searchText = '';
    _isLoadingMore = false;
  }

  /// Server-side search: replaces the list with page one of [query]'s results.
  Future<void> search(
    String query,
    PagedOptionFetcher<T> fetch,
    VoidCallback notify,
  ) async {
    final trimmed = query.trim();
    final token = ++_token;
    _searchText = trimmed;
    final result = await fetch(trimmed.isEmpty ? null : trimmed, null);
    if (token != _token || result == null) return;
    _page = result;
    notify();
  }

  /// Appends the next page, if there is one.
  Future<void> loadMore(
    PagedOptionFetcher<T> fetch,
    VoidCallback notify,
  ) async {
    if (_isLoadingMore || !_page.hasMore) return;
    final token = _token;
    _isLoadingMore = true;
    notify();
    try {
      final result = await fetch(
        _searchText.isEmpty ? null : _searchText,
        _page.nextPageQueryParams,
      );
      if (token == _token && result != null) _page = _page.appendPage(result);
    } finally {
      _isLoadingMore = false;
      notify();
    }
  }
}
