import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter/foundation.dart';

import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';

/// One page of rows, as a [PageFetcher] hands it back. [count] is how many rows
/// the server has in all.
typedef PageResult<T> = ({List<T> items, int count, int totalPages});

/// Reads page [page] of [pageSize] rows with the filters in force. Pass [cancel]
/// to the request, so an answer nobody waits for any more is not downloaded.
typedef PageFetcher<T> =
    Future<PageResult<T>> Function(int page, int pageSize, CancelToken cancel);

/// A list that grows as the user scrolls: its rows, its status and the reading
/// of the next page. A provider holds one per list and passes its own
/// `notifyListeners`; the screen shows it with `InfiniteScroll` and
/// `PagedListFooter`.
///
/// ```dart
/// late final list = PagedList<Employee>(
///   fetch: (page, pageSize, cancel) => …,
///   idOf: (employee) => employee.id,
///   notify: notifyListeners,
///   failure: 'Failed to load employees',
/// );
/// list.refresh();               // first page, for new filters or a new search
/// list.refresh(silent: true);   // the same rows again, kept on screen meanwhile
/// list.loadMore();              // next page; safe to call on every scroll
/// list.reset();                 // the page closed, or another account
/// ```
class PagedList<T> {
  PagedList({
    required PageFetcher<T> fetch,
    required Object Function(T item) idOf,
    required VoidCallback notify,
    this.failure = 'Failed to load the list',
    this.pageSize = defaultPageSize,
  }) : _fetch = fetch,
       _idOf = idOf,
       _notify = notify;

  static const int defaultPageSize = 30;

  /// The most rows the servers give in one answer.
  static const int _maxPageSize = 2000;

  static const _networkError =
      'Network error. Please check your connection and try again.';

  final PageFetcher<T> _fetch;
  final Object Function(T item) _idOf;
  final VoidCallback _notify;

  /// What to say when the server refuses without giving a reason.
  final String failure;
  final int pageSize;

  DataUiStatus _status = DataUiStatus.initial;
  String? _error;
  List<T> _items = const [];
  int _count = 0;
  int _pages = 0;
  bool _hasMore = false;
  bool _isLoadingMore = false;
  String? _moreError;
  CancelToken? _cancel;
  bool _isSaving = false;

  /// The status of the first page. Reading further pages leaves it at `loaded`.
  DataUiStatus get status => _status;
  String? get error => _error;

  List<T> get items => _items;

  /// How many rows the server has, loaded here or not.
  int get count => _count;
  bool get hasMore => _hasMore;
  bool get isLoadingMore => _isLoadingMore;

  /// Why the last [loadMore] failed. It is not tried again until [retryMore].
  String? get moreError => _moreError;

  /// Everything a page draws of the list, to compare: a page that rebuilds only
  /// for the fields it selects must select this too, or new rows stay unseen.
  Object get shown => (
    _status,
    _error,
    _items,
    _hasMore,
    _isLoadingMore,
    _moreError,
    _isSaving,
  );

  /// True while the provider adds, changes or deletes a row. The list stays on
  /// screen meanwhile, under the thin progress line of `InfiniteScroll`.
  bool get isSaving => _isSaving;
  set isSaving(bool value) {
    _isSaving = value;
    _notify();
  }

  /// Reads the list from the start. [silent] reads again every row already
  /// loaded and swaps them in when they arrive, so the place on screen is kept.
  Future<void> refresh({bool silent = false}) async {
    final keep = silent && _items.isNotEmpty;
    final pages = keep ? _pages.clamp(1, _maxPageSize ~/ pageSize) : 1;
    final cancel = _restart();
    if (!keep) {
      _status = DataUiStatus.loading;
      _items = const [];
      _pages = 0;
      _hasMore = false;
    }
    _error = null;
    _notify();

    try {
      final result = await _fetch(1, pageSize * pages, cancel);
      if (cancel.isCancelled) return;
      _items = List.unmodifiable(result.items);
      _count = result.count;
      _hasMore = result.totalPages > 1 && result.items.isNotEmpty;
      // Some endpoints cap what one answer holds: go on after the last full page
      // that came, not after the ones asked for.
      _pages = _hasMore ? (_items.length ~/ pageSize).clamp(1, pages) : pages;
      _status = _items.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
    } catch (error) {
      if (cancel.isCancelled) return;
      _status = DataUiStatus.error;
      _error = _reason(error);
    }
    _notify();
  }

  /// Reads the next page. Does nothing while a read is under way, at the end of
  /// the list, or after a failure (see [retryMore]).
  Future<void> loadMore() async {
    final cancel = _cancel;
    if (cancel == null ||
        _status != DataUiStatus.loaded ||
        !_hasMore ||
        _isLoadingMore ||
        _moreError != null) {
      return;
    }
    _isLoadingMore = true;
    _notify();

    try {
      final result = await _fetch(_pages + 1, pageSize, cancel);
      if (cancel.isCancelled) return;
      // A row added or removed on the server since shifts the pages, so one can
      // come twice.
      final known = {for (final item in _items) _idOf(item)};
      _items = List.unmodifiable([
        ..._items,
        for (final item in result.items)
          if (known.add(_idOf(item))) item,
      ]);
      _count = result.count;
      _pages++;
      _hasMore = _pages < result.totalPages && result.items.isNotEmpty;
    } catch (error) {
      if (cancel.isCancelled) return;
      _moreError = _reason(error);
    }
    _isLoadingMore = false;
    _notify();
  }

  Future<void> retryMore() {
    _moreError = null;
    return loadMore();
  }

  /// Forgets the rows and stops whatever is being read. Does not notify.
  void reset() {
    _restart();
    _cancel = null;
    _isSaving = false;
    _status = DataUiStatus.initial;
    _error = null;
    _items = const [];
    _count = 0;
    _pages = 0;
    _hasMore = false;
  }

  CancelToken _restart() {
    _cancel?.cancel();
    _isLoadingMore = false;
    _moreError = null;
    return _cancel = CancelToken();
  }

  String _reason(Object error) =>
      error is ApiException ? error.message ?? failure : _networkError;
}
