import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/feature_models.dart';
import 'package:nexora/routes/app_routes.dart';

/// A page the finder can open: a top-level destination, named the way the
/// drawer names it.
class FinderPage {
  FinderPage({
    required this.route,
    required this.label,
    required this.module,
    required this.icon,
    this.slug,
  });

  /// What `AppNavigation.switchTo` opens. Also the page's identity everywhere
  /// (visits are stored by it), so renaming a label never loses anyone's
  /// history.
  final String route;
  final String label;

  /// The drawer group the page sits under ("Payroll", "Leave Management").
  final String module;
  final IconData icon;

  /// The backend's feature name, when the page came from the feature list.
  final String? slug;

  /// Lower-case text a query is matched against: the label, the group and the
  /// slug as words, so "bank advice" also finds `bank-advice` and "payroll
  /// settings" finds Payroll Settings by its group.
  late final String haystack = [
    label,
    module,
    if (slug != null) slug!.replaceAll(RegExp(r'[-_/]'), ' '),
  ].join(' ').toLowerCase();

  @override
  String toString() => 'FinderPage($route)';
}

/// How often and how lately a page was opened.
class PageVisit {
  const PageVisit({required this.count, required this.lastVisited});

  final int count;
  final DateTime lastVisited;

  PageVisit another(DateTime at) =>
      PageVisit(count: count + 1, lastVisited: at);

  /// Visits weighted by how recent the last one was, so a page used daily last
  /// week outranks one opened ten times months ago. The steps are the web's.
  double frecency(DateTime now) {
    final hours = now.difference(lastVisited).inMinutes / 60;
    final boost = hours <= 24
        ? 3.0
        : hours <= 72
        ? 2.0
        : hours <= 168
        ? 1.5
        : hours > 720
        ? 0.5
        : 1.0;
    return count * boost;
  }

  Map<String, Object?> toJson() => {
    'count': count,
    'last': lastVisited.millisecondsSinceEpoch,
  };

  static PageVisit? fromJson(Object? json) {
    if (json is! Map) return null;
    final count = json['count'];
    final last = json['last'];
    if (count is! int || count < 1 || last is! int) return null;
    return PageVisit(
      count: count,
      lastVisited: DateTime.fromMillisecondsSinceEpoch(last),
    );
  }
}

/// The pages the signed-in user can open, and the search over them.
///
/// Built from the same feature list and `AppRoutes.resolveRoute` the drawer
/// uses, so it has no list of its own to keep in step: a page the drawer shows
/// and the app has a screen for is searchable, any other is not. (A feature
/// the server lists but the app has no screen for opens "not found" from the
/// drawer; here it is left out, as searching for a page that cannot open helps
/// nobody.)
class PageFinderIndex {
  PageFinderIndex(this.pages) : _byRoute = {for (final p in pages) p.route: p};

  static final empty = PageFinderIndex(const []);

  /// In drawer order.
  final List<FinderPage> pages;
  final Map<String, FinderPage> _byRoute;

  FinderPage? pageFor(String route) => _byRoute[route];

  /// Pages that are not features, so no permission guards them: the account
  /// menu and the things the drawer's icon row opens.
  static final List<FinderPage> _accountPages = [
    FinderPage(
      route: AppRoutes.myProfile,
      label: 'My Profile',
      module: 'Account',
      icon: Icons.person_outline_rounded,
    ),
    FinderPage(
      route: AppRoutes.changePassword,
      label: 'Change Password',
      module: 'Account',
      icon: Icons.password_rounded,
    ),
    FinderPage(
      route: AppRoutes.notifications,
      label: 'Notifications',
      module: 'Account',
      icon: Icons.notifications_outlined,
    ),
    FinderPage(
      route: AppRoutes.settings,
      label: 'Settings',
      module: 'Account',
      icon: Icons.settings_outlined,
    ),
  ];

  factory PageFinderIndex.fromFeatures(List<PrimaryFeatureModel> features) {
    final pages = <FinderPage>[];
    final seen = <String>{};

    for (final primary in features) {
      if (primary.hasPermission != true) continue;
      final groupKey = primary.key ?? '';
      for (final child in primary.children ?? const <SecondaryFeatureModel>[]) {
        if (child.hasPermission != true) continue;
        final name = child.name ?? '';
        final route = AppRoutes.resolveRoute(groupKey, name);
        // Two features can open one screen (role-management and
        // role-permissions); the first in drawer order stands for it.
        if (AppRoutes.isUnknownRoute(route) || !seen.add(route)) continue;
        pages.add(
          FinderPage(
            route: route,
            label: child.label ?? name,
            module: primary.label ?? groupKey,
            icon: primary.icon,
            slug: name,
          ),
        );
      }
    }
    for (final page in _accountPages) {
      if (seen.add(page.route)) pages.add(page);
    }
    return PageFinderIndex(pages);
  }

  /// The pages matching [query], best first, at most [limit].
  ///
  /// Every word of the query has to appear somewhere in a page's label, group
  /// or feature name. The whole query matching the label scores highest
  /// (exact, then prefix, then anywhere), then each word adds, more for one in
  /// the label. Ties go to the page used more lately, then to drawer order.
  List<FinderPage> search(
    String query, {
    Map<String, PageVisit> visits = const {},
    DateTime? now,
    int limit = 20,
  }) {
    final text = query.trim().toLowerCase();
    if (text.isEmpty) return const [];
    final words = text.split(RegExp(r'\s+'));
    final at = now ?? DateTime.now();

    final scored = <({FinderPage page, int score, double used, int order})>[];
    for (var i = 0; i < pages.length; i++) {
      final page = pages[i];
      final label = page.label.toLowerCase();
      final haystack = page.haystack;

      var score = 0;
      if (label == text) {
        score += 100;
      } else if (label.startsWith(text)) {
        score += 60;
      } else if (label.contains(text)) {
        score += 40;
      }
      var all = true;
      for (final word in words) {
        if (!haystack.contains(word)) {
          all = false;
          break;
        }
        score += 15;
        if (label.contains(word)) score += 10;
        if (page.module.toLowerCase().contains(word)) score += 5;
      }
      if (!all) continue;
      scored.add((
        page: page,
        score: score,
        used: visits[page.route]?.frecency(at) ?? 0,
        order: i,
      ));
    }

    scored.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      final byUse = b.used.compareTo(a.used);
      return byUse != 0 ? byUse : a.order.compareTo(b.order);
    });
    return [for (final s in scored.take(limit)) s.page];
  }
}
