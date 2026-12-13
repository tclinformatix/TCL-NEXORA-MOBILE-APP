import 'package:flutter/foundation.dart';

import '../../utils/pagination_utils.dart';

/// The page bookkeeping of a main paginated list: the current page, the page
/// count, the page size and the first / previous / next / last / jump / page-size
/// navigation the `PaginationNavigationWidget` calls. The provider names how a
/// page is fetched in [loadPage] and records what the answer said with
/// [setPageInfo].
mixin OffboardingPaginationMixin on ChangeNotifier {
  int? _currentPage;
  int? _totalPages;
  int _pageSize = PaginationUtils.defaultPageSize;

  int? get currentPage => _currentPage;
  int? get totalPages => _totalPages;
  int get pageSize => _pageSize;
  bool get canGoPrevious => _currentPage != null && _currentPage! > 1;
  bool get canGoNext =>
      _currentPage != null &&
      _totalPages != null &&
      _currentPage! < _totalPages!;

  /// Fetches [page] (null = the first) with the provider's current filters.
  @protected
  Future<void> loadPage({int? page});

  @protected
  void setPageInfo({required int currentPage, required int totalPages}) {
    _currentPage = currentPage;
    _totalPages = totalPages;
  }

  @protected
  void resetPagination() {
    _currentPage = null;
    _totalPages = null;
  }

  /// Re-reads the page the user is on, after a change made elsewhere.
  Future<void> refreshCurrentPage() => loadPage(page: _currentPage);

  Future<void> goToFirstPage() => loadPage(page: 1);

  Future<void> goToPreviousPage() async {
    if (canGoPrevious) await loadPage(page: _currentPage! - 1);
  }

  Future<void> goToNextPage() async {
    if (canGoNext) await loadPage(page: _currentPage! + 1);
  }

  Future<void> goToLastPage() async {
    if (_totalPages != null) await loadPage(page: _totalPages);
  }

  Future<void> jumpToPage(int page) async {
    if (_totalPages == null || page < 1 || page > (_totalPages ?? 1)) return;
    await loadPage(page: page);
  }

  Future<void> changePageSize(int pageSize) async {
    if (_pageSize == pageSize) return;
    _pageSize = pageSize;
    notifyListeners();
    await loadPage(page: 1);
  }
}
