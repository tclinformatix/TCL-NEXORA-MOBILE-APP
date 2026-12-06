import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/feature_models.dart';
import 'package:nexora/routes/app_routes.dart';

/// The drawer's feature list (`featurePriorities`), the route a feature opens
/// (`AppRoutes.resolveRoute`) and the table of screens (`AppRoutes.routes`)
/// are three lists of the same pages, kept by hand. The page finder reads them
/// rather than adding a fourth, so the only thing that can go wrong is them
/// drifting apart: a feature listed with no route, or two features pointing at
/// one screen by a copy-paste slip. These tests make that visible.

/// Every `(group, feature)` the drawer can show, as `group/feature`.
Iterable<MapEntry<String, String>> _features() sync* {
  for (final group in featurePriorities.entries) {
    final children = group.value['children'] as Map<String, dynamic>?;
    for (final name in (children ?? const {}).keys) {
      yield MapEntry(group.key, name);
    }
  }
}

String _routeOf(MapEntry<String, String> feature) =>
    AppRoutes.resolveRoute(feature.key, feature.value);

/// Features listed in `featurePriorities` that have no screen yet; the drawer
/// opens "not found" for them and the page finder leaves them out. Remove an
/// entry here when its screen is built (the test below says when).
const _notBuilt = {
  // Payroll records are reached through Payroll Run's records hub.
  'payroll/payroll-record-management',
  'loan/loan-repayments',
};

void main() {
  test(
    'every listed feature opens a screen, except those known to be missing',
    () {
      final unrouted = {
        for (final f in _features())
          if (AppRoutes.isUnknownRoute(_routeOf(f))) '${f.key}/${f.value}',
      };

      expect(
        unrouted.difference(_notBuilt),
        isEmpty,
        reason:
            'listed in featurePriorities but resolveRoute gives no registered '
            'route: add a resolveRoute case and a routes entry, or add it to '
            '_notBuilt with the reason',
      );
    },
  );

  test(
    'a feature that has since got a screen is taken off the missing list',
    () {
      final stillMissing = {
        for (final f in _features())
          if (AppRoutes.isUnknownRoute(_routeOf(f))) '${f.key}/${f.value}',
      };

      expect(
        _notBuilt.difference(stillMissing),
        isEmpty,
        reason: 'these now open a screen: remove them from _notBuilt',
      );
    },
  );

  test('no two features open the same screen', () {
    final byRoute = <String, List<String>>{};
    for (final f in _features()) {
      final route = _routeOf(f);
      if (AppRoutes.isUnknownRoute(route)) continue;
      byRoute.putIfAbsent(route, () => []).add('${f.key}/${f.value}');
    }

    expect(
      {
        for (final e in byRoute.entries)
          if (e.value.length > 1) e.key: e.value,
      },
      isEmpty,
      reason: 'two drawer entries leading to one screen is usually a slip',
    );
  });

  test('the account pages the finder adds are registered screens', () {
    for (final route in [
      AppRoutes.myProfile,
      AppRoutes.changePassword,
      AppRoutes.notifications,
      AppRoutes.settings,
    ]) {
      expect(AppRoutes.isUnknownRoute(route), isFalse, reason: route);
    }
  });
}
