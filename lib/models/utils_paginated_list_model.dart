/// Generic parser for the paginated-list shape returned by `utils`
/// endpoints across the app for large sub-lists (locations, departments,
/// managers, etc.): `{ count, next, results }`.
///
/// See `lib/screens/attendance/new_utils_and_filter_doc.txt` for the
/// backend convention this follows. The [next] field is a full URL to the
/// following page; rather than hardcoding a per-feature page query param
/// name (it differs per list, e.g. `locations_page`, `managers_page`), use
/// [nextPageQueryParams] to read the query params straight out of it and
/// pass them through to the next request unchanged.
class UtilsPaginatedList<T> {
  final int count;
  final String? next;
  final List<T> results;

  const UtilsPaginatedList({
    required this.count,
    required this.next,
    required this.results,
  });

  factory UtilsPaginatedList.initial() => UtilsPaginatedList<T>(count: 0, next: null, results: const []);

  bool get hasMore => next != null && next!.isNotEmpty;

  Map<String, dynamic>? get nextPageQueryParams {
    final url = next;
    if (url == null || url.isEmpty) return null;
    final uri = Uri.tryParse(url);
    if (uri == null || uri.queryParameters.isEmpty) return null;
    return uri.queryParameters;
  }

  factory UtilsPaginatedList.fromJson(dynamic json, T Function(Map<String, dynamic>) itemParser) {
    if (json is! Map<String, dynamic>) return UtilsPaginatedList<T>.initial();

    final rawList = (json['results'] ?? json['data']) as List<dynamic>? ?? const [];
    final countRaw = json['count'];

    return UtilsPaginatedList<T>(
      count: countRaw is int ? countRaw : int.tryParse(countRaw?.toString() ?? '') ?? rawList.length,
      next: json['next']?.toString(),
      results: rawList.whereType<Map<String, dynamic>>().map(itemParser).toList(growable: false),
    );
  }

  /// Returns a new list with [nextPage]'s results appended after this
  /// page's, keeping [nextPage]'s `count`/`next` (its pagination cursor).
  UtilsPaginatedList<T> appendPage(UtilsPaginatedList<T> nextPage) {
    return UtilsPaginatedList<T>(
      count: nextPage.count,
      next: nextPage.next,
      results: [...results, ...nextPage.results],
    );
  }
}
