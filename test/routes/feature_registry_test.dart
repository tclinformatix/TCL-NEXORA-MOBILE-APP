import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/routes/app_links.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/routes/feature_registry.dart';

/// The feature catalog (`feature_catalog.dart`) is the one list of the app's
/// features; the drawer, the route table, web links, the permission list and
/// the page finder all read it. These tests are what makes "add one entry" safe:
/// a slip in an entry shows up here rather than as a dead link or a drawer item
/// that opens "not found".

/// Features the drawer lists that have no screen yet; the drawer opens "not
/// found" for them and the page finder leaves them out. Remove an entry when
/// its screen is built (a test below says when).
const _notBuilt = {
  // Payroll records are reached through Payroll Run's records hub.
  'payroll/payroll-record-management',
  'loan/loan-repayments',
};

/// Routes some entry names that have no screen: the web has the page, the app
/// does not.
const _routesWithoutScreen = {
  AppRoutes.assetSubCategorySignatory,
  AppRoutes.assetRequests,
};

String _name(PlacedFeature f) => '${f.group.key}/${f.feature.slug}';

Iterable<PlacedFeature> get _listed =>
    FeatureRegistry.all.where((f) => f.group.listed && f.feature.listed);

void main() {
  test(
    'every listed feature opens a screen, except those known to be missing',
    () {
      final unrouted = {
        for (final f in _listed)
          if (AppRoutes.isUnknownRoute(f.route)) _name(f),
      };

      expect(
        unrouted.difference(_notBuilt),
        isEmpty,
        reason:
            'listed in the catalog but opens no registered screen: give the '
            'entry a `screen`, or add it to _notBuilt with the reason',
      );
    },
  );

  test(
    'a feature that has since got a screen is taken off the missing list',
    () {
      final stillMissing = {
        for (final f in _listed)
          if (AppRoutes.isUnknownRoute(f.route)) _name(f),
      };

      expect(
        _notBuilt.difference(stillMissing),
        isEmpty,
        reason: 'these now open a screen: remove them from _notBuilt',
      );
    },
  );

  test('no two listed features open the same screen', () {
    final byRoute = <String, List<String>>{};
    for (final f in _listed) {
      if (AppRoutes.isUnknownRoute(f.route)) continue;
      byRoute.putIfAbsent(f.route, () => []).add(_name(f));
    }

    expect({
      for (final e in byRoute.entries)
        if (e.value.length > 1) e.key: e.value,
    }, isEmpty);
  });

  test('a group key, and a slug within a group, appear once', () {
    final groups = FeatureRegistry.groups.map((g) => g.key).toList();
    expect(groups.toSet().length, groups.length);
    for (final group in FeatureRegistry.groups) {
      final slugs = group.features.map((f) => f.slug).toList();
      expect(slugs.toSet().length, slugs.length, reason: group.key);
    }
  });

  test('a screen is declared by one entry, and a route is not built twice', () {
    final routes = [
      for (final f in FeatureRegistry.all)
        if (f.feature.screen != null) f.route,
    ];
    expect(routes.toSet().length, routes.length);
  });

  test('every route an entry or record names is a registered screen', () {
    final missing = {
      for (final f in FeatureRegistry.all)
        if (AppRoutes.isUnknownRoute(f.route)) f.route,
      for (final f in FeatureRegistry.all)
        if (f.feature.record case final record?)
          if (AppRoutes.isUnknownRoute(record.route)) record.route,
    };

    expect(
      missing.difference({
        ..._routesWithoutScreen,
        // Listed but not built (see _notBuilt): the "not found" path.
        for (final name in _notBuilt)
          AppRoutes.resolveRoute(name.split('/').first, name.split('/').last),
      }),
      isEmpty,
    );
  });

  test('a web segment names one page, and one record', () {
    expect(FeatureRegistry.duplicateWebSegments, isEmpty);
    expect(FeatureRegistry.duplicateRecordSegments, isEmpty);
  });

  test('every web segment of a feature opens that feature from a link', () {
    for (final f in FeatureRegistry.all) {
      for (final segment in FeatureRegistry.webSegmentsOf(f)) {
        expect(
          AppLinks.resolve('/${f.group.key}/$segment'),
          PageLink(f.route, detail: false),
          reason: '${_name(f)} via $segment',
        );
      }
    }
  });

  test('every record a feature names opens its details from a link', () {
    for (final entry in FeatureRegistry.recordByWebSegment.entries) {
      final record = entry.value.link;
      final link = AppLinks.resolve(
        '/${entry.value.feature.group.key}/${entry.key}/7',
      );

      expect(link, isA<PageLink>(), reason: entry.key);
      link as PageLink;
      expect(link.route, record.route, reason: entry.key);
      expect(link.detail, isTrue, reason: entry.key);
    }
  });

  test(
    'a listed, built feature is reachable by a link with no extra words',
    () {
      for (final f in _listed) {
        if (f.feature.screen == null) continue;
        expect(
          FeatureRegistry.webSegmentsOf(f),
          isNotEmpty,
          reason: '${_name(f)} cannot be opened by a link',
        );
      }
    },
  );

  test(
    'a page the drawer does not list is not reachable by a link unless it says so',
    () {
      for (final f in FeatureRegistry.all) {
        if (f.group.listed && f.feature.listed) continue;
        if (f.feature.web != null) continue;
        expect(FeatureRegistry.webSegmentsOf(f), isEmpty, reason: _name(f));
      }
    },
  );

  test('the drawer lists each section in one block, System last', () {
    final listed = FeatureRegistry.listedGroups;
    final sections = listed.map((g) => g.section.index).toList();

    expect(sections, [...sections]..sort());
    expect(DrawerSection.values.last, DrawerSection.system);
    expect(listed.last.key, 'permissions');
    // The priorities the permission tree is sorted by follow the same order.
    expect(
      listed.map((g) => FeatureRegistry.groupPriority(g.key)),
      List.generate(listed.length, (i) => i + 1),
    );
    expect(
      FeatureRegistry.groupPriority('requisition-management'),
      lessThan(FeatureRegistry.groupPriority('permissions')),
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
