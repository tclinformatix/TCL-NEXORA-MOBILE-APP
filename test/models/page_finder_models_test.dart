import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/feature_models.dart';
import 'package:nexora/models/pageFinder/page_finder_models.dart';
import 'package:nexora/routes/app_routes.dart';

SecondaryFeatureModel _feature(
  String name,
  String label, {
  bool allowed = true,
}) => SecondaryFeatureModel(
  id: 1,
  priority: 1,
  name: name,
  hasPermission: allowed,
  label: label,
);

PrimaryFeatureModel _group(
  String key,
  String label,
  List<SecondaryFeatureModel> children, {
  bool allowed = true,
}) => PrimaryFeatureModel(
  key: key,
  priority: 1,
  icon: Icons.folder,
  id: 1,
  label: label,
  hasPermission: allowed,
  children: children,
);

PageFinderIndex _index() => PageFinderIndex.fromFeatures([
  _group('payroll', 'Payroll', [
    _feature('payroll-settings', 'Payroll Settings'),
    _feature('payroll-run-management', 'Payroll Run Management'),
    _feature('bank-advice', 'Bank Advice'),
    _feature('tax-management', 'Tax Management', allowed: false),
  ]),
  _group('leave-management', 'Leave Management', [
    _feature('my-leave-requests', 'My Leave Requests'),
    _feature('leave-policy', 'Leave Policies'),
  ]),
  _group('loan', 'Loan', [_feature('my-loans', 'My Loans')]),
]);

List<String> _labels(List<FinderPage> pages) => [
  for (final p in pages) p.label,
];

void main() {
  group('what is indexed', () {
    test('a permitted feature is indexed under the route the drawer opens', () {
      final page = _index().pageFor(AppRoutes.bankAdvice)!;

      expect(page.label, 'Bank Advice');
      expect(page.module, 'Payroll');
      expect(page.slug, 'bank-advice');
    });

    test('a feature the user may not see is left out', () {
      expect(_index().pageFor(AppRoutes.taxManagement), isNull);
    });

    test('nothing under a group the user may not see is indexed', () {
      final index = PageFinderIndex.fromFeatures([
        _group('payroll', 'Payroll', [
          _feature('bank-advice', 'Bank Advice'),
        ], allowed: false),
      ]);

      expect(index.pageFor(AppRoutes.bankAdvice), isNull);
    });

    test('a feature the app has no screen for is left out', () {
      final index = PageFinderIndex.fromFeatures([
        _group('payroll', 'Payroll', [
          _feature('no-such-feature', 'Not Built Yet'),
          _feature('bank-advice', 'Bank Advice'),
        ]),
      ]);

      expect(_labels(index.pages.take(1).toList()), ['Bank Advice']);
      expect(index.pages.any((p) => p.label == 'Not Built Yet'), isFalse);
    });

    test('two features opening one screen are one page, the first wins', () {
      final index = PageFinderIndex.fromFeatures([
        _group('permissions', 'Permissions', [
          _feature('role-management', 'Role Management'),
          _feature('role-permissions', 'Role Permissions'),
        ]),
      ]);

      final roles = index.pages.where(
        (p) => p.route == AppRoutes.roleManagement,
      );
      expect(_labels(roles.toList()), ['Role Management']);
    });

    test('the account pages are always there, after the features', () {
      final index = _index();

      for (final route in [
        AppRoutes.myProfile,
        AppRoutes.changePassword,
        AppRoutes.notifications,
        AppRoutes.settings,
      ]) {
        expect(index.pageFor(route), isNotNull, reason: route);
      }
      expect(index.pages.first.label, 'Payroll Settings');
      expect(index.pages.last.module, 'Account');
    });

    test('nothing but the account pages without features', () {
      final index = PageFinderIndex.fromFeatures(const []);

      expect(index.pages.every((p) => p.module == 'Account'), isTrue);
    });
  });

  group('search', () {
    final index = _index();

    test('an empty query finds nothing', () {
      expect(index.search(''), isEmpty);
      expect(index.search('   '), isEmpty);
    });

    test('is not case sensitive and trims', () {
      expect(_labels(index.search('  BANK ADVICE ')), ['Bank Advice']);
    });

    test(
      'an exact label beats a label starting with it, which beats one containing it',
      () {
        final ranked = PageFinderIndex([
          FinderPage(
            route: '/c',
            label: 'Old Loans',
            module: 'Loan',
            icon: Icons.abc,
          ),
          FinderPage(
            route: '/b',
            label: 'Loans Overview',
            module: 'Loan',
            icon: Icons.abc,
          ),
          FinderPage(
            route: '/a',
            label: 'Loans',
            module: 'Loan',
            icon: Icons.abc,
          ),
        ]);

        expect(_labels(ranked.search('loans')), [
          'Loans',
          'Loans Overview',
          'Old Loans',
        ]);
      },
    );

    test('every word has to match, in any order', () {
      expect(_labels(index.search('settings payroll')), ['Payroll Settings']);
      expect(index.search('payroll zebra'), isEmpty);
    });

    test('a page is found by its group as well as its label', () {
      // "Bank Advice" does not say "payroll"; its group does.
      expect(
        index.search('payroll').map((p) => p.label),
        contains('Bank Advice'),
      );
    });

    test('a page is found by its feature name written as words', () {
      expect(
        index.search('run management').map((p) => p.label),
        contains('Payroll Run Management'),
      );
    });

    test('a label match ranks above a group-only match', () {
      final labels = _labels(index.search('payroll'));

      expect(
        labels.indexOf('Payroll Settings'),
        lessThan(labels.indexOf('Bank Advice')),
      );
    });

    test('stops at the limit', () {
      expect(index.search('leave', limit: 1), hasLength(1));
    });

    test(
      'equal matches go to the page used more lately, else drawer order',
      () {
        final now = DateTime(2026, 12, 6, 12);
        final tied = PageFinderIndex([
          FinderPage(
            route: '/first',
            label: 'Report A',
            module: 'Reports',
            icon: Icons.abc,
          ),
          FinderPage(
            route: '/second',
            label: 'Report B',
            module: 'Reports',
            icon: Icons.abc,
          ),
        ]);

        expect(_labels(tied.search('report', now: now)), [
          'Report A',
          'Report B',
        ]);
        expect(
          _labels(
            tied.search(
              'report',
              now: now,
              visits: {'/second': PageVisit(count: 3, lastVisited: now)},
            ),
          ),
          ['Report B', 'Report A'],
        );
      },
    );
  });

  group('PageVisit', () {
    final now = DateTime(2026, 12, 6, 12);
    PageVisit visit(int count, Duration ago) =>
        PageVisit(count: count, lastVisited: now.subtract(ago));

    test('weights visits by how recent the last one was', () {
      expect(visit(2, const Duration(hours: 1)).frecency(now), 6);
      expect(visit(2, const Duration(hours: 48)).frecency(now), 4);
      expect(visit(2, const Duration(days: 5)).frecency(now), 3);
      expect(visit(2, const Duration(days: 14)).frecency(now), 2);
      expect(visit(2, const Duration(days: 60)).frecency(now), 1);
    });

    test('a page used daily recently outranks one used often long ago', () {
      expect(
        visit(4, const Duration(hours: 2)).frecency(now),
        greaterThan(visit(10, const Duration(days: 90)).frecency(now)),
      );
    });

    test('survives a round trip through JSON', () {
      final original = visit(5, const Duration(days: 2));
      final back = PageVisit.fromJson(original.toJson())!;

      expect(back.count, 5);
      expect(back.lastVisited, original.lastVisited);
    });

    test('reads nothing from a record that is not one', () {
      expect(PageVisit.fromJson(null), isNull);
      expect(PageVisit.fromJson('x'), isNull);
      expect(PageVisit.fromJson({'count': 0, 'last': 1}), isNull);
      expect(PageVisit.fromJson({'count': 'a', 'last': 1}), isNull);
      expect(PageVisit.fromJson({'count': 1}), isNull);
    });
  });
}
