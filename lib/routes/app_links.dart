import 'app_routes.dart';
import 'feature_registry.dart';

/// Where a link the server sent leads inside the app.
sealed class AppLink {
  const AppLink();
}

/// A page of the app. A [detail] page is pushed over whatever is on screen, so
/// back returns to it; a list is a top-level destination, reached the way the
/// drawer reaches it.
class PageLink extends AppLink {
  final String route;
  final Object? arguments;
  final bool detail;

  const PageLink(this.route, {this.arguments, this.detail = true});

  @override
  bool operator ==(Object other) =>
      other is PageLink &&
      other.route == route &&
      other.arguments == arguments &&
      other.detail == detail;

  @override
  int get hashCode => Object.hash(route, arguments, detail);

  @override
  String toString() => 'PageLink($route, $arguments, detail: $detail)';
}

/// A file the server prepared and signed with a token of its own.
class DownloadLink extends AppLink {
  final Uri uri;

  const DownloadLink(this.uri);
}

/// Turns the links the HRM server puts in notifications and approval rows into
/// pages of the app.
///
/// The servers link a record by its **web** address, either whole
/// (`https://hrm.example.com/loan/my-loans/12?company=3`) or as a path
/// (`/loan/my-loans/12`, `salary/salary-advance-management/4?company_id=1`). The
/// address of the web site means nothing here, so only the path and the query
/// are read: the last segment names a record and the one before it the page.
/// Anything that is not a plain web link, or that the app has no page for,
/// resolves to null, never to a guess.
///
/// Which segment names which page is not decided here: every feature says so
/// in the feature catalog (`feature_catalog.dart`, [FeatureSpec.web] and
/// [FeatureSpec.record]) and this reads it through [FeatureRegistry].
class AppLinks {
  AppLinks._();

  /// A link longer than this is not one the server wrote.
  static const int _maxLength = 2048;

  /// The page a link leads to, or null. [apiHost] is the host the app's own
  /// API runs on: a prepared download is only followed from there.
  static AppLink? resolve(String? link, {String? apiHost}) {
    final uri = _parse(link);
    if (uri == null) return null;
    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (segments.isEmpty) return null;

    if (segments.contains('download-temp')) {
      final sameHost = apiHost != null && uri.host == apiHost;
      return uri.hasScheme && sameHost ? DownloadLink(uri) : null;
    }

    final query = uri.queryParameters;
    final companyId = int.tryParse(
      query['company_id'] ?? query['company'] ?? '',
    );

    final page = FeatureRegistry.byWebSegment[segments.last];

    // A list a link can open pre-filled (a form to open, not a record).
    final listArguments = page?.feature.listArguments;
    if (page != null && listArguments != null) {
      return PageLink(
        page.route,
        arguments: listArguments(query),
        detail: false,
      );
    }

    // A settlement sits under the page of whoever is to read it: the employee's
    // loans, or the repayments its approvers work from.
    if (segments.length >= 3 && segments[segments.length - 2] == 'settlements') {
      final id = int.tryParse(segments.last);
      final route = switch (segments[segments.length - 3]) {
        'my-loans' => AppRoutes.myLoanSettlementDetails,
        'loan-repayments' => AppRoutes.loanSettlementDetails,
        _ => null,
      };
      return id == null || route == null
          ? null
          : PageLink(route, arguments: id);
    }

    if (segments.length >= 2) {
      final record = _record(
        page: segments[segments.length - 2],
        rawId: segments.last,
        companyId: companyId,
      );
      if (record != null) return record;
    }
    return page == null ? null : PageLink(page.route, detail: false);
  }

  static Uri? _parse(String? link) {
    final raw = link?.trim();
    if (raw == null || raw.isEmpty || raw.length > _maxLength) return null;
    final uri = Uri.tryParse(raw);
    if (uri == null) return null;
    // Only a web link or a path: never `javascript:`, `intent:`, `file:`.
    if (uri.hasScheme && uri.scheme != 'http' && uri.scheme != 'https') {
      return null;
    }
    return uri;
  }

  static PageLink? _record({
    required String page,
    required String rawId,
    required int? companyId,
  }) {
    final record = FeatureRegistry.recordByWebSegment[page]?.link;
    if (record == null) return null;
    // ERP records are keyed by UUID.
    if (record.stringId) return PageLink(record.route, arguments: rawId);
    final id = int.tryParse(rawId);
    if (id == null) return null;
    return PageLink(
      record.route,
      arguments: record.args?.call(id, companyId) ?? id,
    );
  }
}
