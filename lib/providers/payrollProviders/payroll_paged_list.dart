import 'package:flutter/foundation.dart';

import '../../models/payroll/payroll_disbursement_models.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/pagination_utils.dart';

/// One page of rows from a paginated list endpoint, as the fetcher hands it back.
typedef PayrollPagedResult<T> = ({List<T> items, PayrollPageInfo page});

/// Fetches page [page] of [pageSize] rows narrowed to [search].
typedef PayrollPageFetcher<T> =
    Future<PayrollPagedResult<T>> Function(
      int page,
      int pageSize,
      String search,
    );

/// State + behaviour for one server-paginated list: its rows, status, search
/// text and page position. A provider holds one per list (the disbursement
/// page has five) and supplies its own `notifyListeners`, so five lists do not
/// repeat the same loading / paging / stale-response bookkeeping.
///
/// A response that lands after the list was reloaded (a new search, another
/// page, a reset) is discarded, so a slow answer never overwrites a newer one.
class PayrollPagedList<T> {
  DataUiStatus status = DataUiStatus.initial;
  String? error;
  List<T> items = const [];
  int currentPage = 1;
  int totalPages = 1;
  int count = 0;
  int pageSize = PaginationUtils.defaultPageSize;
  String search = '';
  int _token = 0;

  bool get isLoading => status == DataUiStatus.loading;
  bool get canGoPrevious => currentPage > 1;
  bool get canGoNext => currentPage < totalPages;

  void reset() {
    _token++;
    status = DataUiStatus.initial;
    error = null;
    items = const [];
    currentPage = 1;
    totalPages = 1;
    count = 0;
    search = '';
  }

  /// Loads [page] (default: the current one). [silent] keeps the rows on screen
  /// while it reloads (pull-to-refresh, a refresh after an action).
  Future<void> load(
    PayrollPageFetcher<T> fetch,
    VoidCallback notify, {
    int? page,
    bool silent = false,
    String failure = 'Failed to load the list',
  }) async {
    final token = ++_token;
    final target = page ?? currentPage;
    if (!silent || items.isEmpty) {
      status = DataUiStatus.loading;
      notify();
    }
    error = null;

    try {
      final result = await fetch(target, pageSize, search);
      if (token != _token) return;
      items = result.items;
      count = result.page.count;
      totalPages = result.page.totalPages;
      currentPage = result.page.currentPage;
      status = items.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (token != _token) return;
      status = DataUiStatus.error;
      error = e.message ?? failure;
    } catch (_) {
      if (token != _token) return;
      status = DataUiStatus.error;
      error = 'Network error. Please check your connection and try again.';
    }
    notify();
  }

  Future<void> goTo(
    int page,
    PayrollPageFetcher<T> fetch,
    VoidCallback notify,
  ) {
    if (page < 1 || page > totalPages || page == currentPage) {
      return Future.value();
    }
    return load(fetch, notify, page: page);
  }

  Future<void> changePageSize(
    int value,
    PayrollPageFetcher<T> fetch,
    VoidCallback notify,
  ) {
    pageSize = value;
    return load(fetch, notify, page: 1);
  }
}
