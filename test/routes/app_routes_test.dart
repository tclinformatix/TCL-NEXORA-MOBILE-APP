import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/feature_models.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/not_found_screen.dart';

/// Menu entries whose page the app does not have yet: they open the not-found
/// page, which names them. Shrink this list as pages are built.
const _notBuiltYet = {
  AppRoutes.assetSubCategorySignatory,
  AppRoutes.assetRequests,
};

void main() {
  group('every menu entry', () {
    final entries = <(String, String)>[
      for (final group in featurePriorities.entries)
        if (group.value['children'] is Map)
          for (final feature in (group.value['children'] as Map).keys)
            (group.key, feature as String),
    ];

    test(
      'the menu is not empty',
      () => expect(entries.length, greaterThan(80)),
    );

    test('opens one of the app\'s pages, or the not-found page by design', () {
      final unknown = <String>[];
      for (final (group, feature) in entries) {
        final route = AppRoutes.resolveRoute(group, feature);
        if (AppRoutes.isUnknownRoute(route) && !_notBuiltYet.contains(route)) {
          unknown.add('$group/$feature → $route');
        }
      }
      expect(
        unknown,
        isEmpty,
        reason: 'menu entries with no page and not listed as not built yet',
      );
    });

    test('pages listed as not built yet really are missing', () {
      for (final route in _notBuiltYet) {
        expect(
          AppRoutes.isUnknownRoute(route),
          isTrue,
          reason: '$route now exists: take it off the list',
        );
      }
    });
  });

  group('resolveRoute', () {
    test('backend feature keys that differ from the page name', () {
      expect(
        AppRoutes.resolveRoute('employees', 'employee-allowances'),
        AppRoutes.employeeBenefits,
      );
      expect(
        AppRoutes.resolveRoute('employees', 'employee'),
        AppRoutes.employeesEmployeeList,
      );
      expect(
        AppRoutes.resolveRoute('permissions', 'role-permissions'),
        AppRoutes.roleManagement,
      );
      expect(
        AppRoutes.resolveRoute('attendance', 'attendance-regularization'),
        AppRoutes.attendanceEmployeeRegularization,
      );
    });

    test('an unknown feature falls back in every group', () {
      for (final group in featurePriorities.keys) {
        expect(AppRoutes.resolveRoute(group, 'new-thing'), '$group/new-thing');
      }
    });

    test('names the menu does not list still open their page', () {
      for (final (group, feature) in [
        ('dashboards', 'approval-report'),
        ('employees', 'employee-report'),
        ('payroll', 'payroll-report'),
        ('payroll', 'bank-advice'),
        ('accounting', 'voucher-details'),
        ('attendance', 'employee-regularization'),
        ('asset-management', 'asset-fuel-log'),
        ('project-management', 'budget-items'),
        ('requisition-management', 'approved-requisitions'),
      ]) {
        expect(
          AppRoutes.isUnknownRoute(AppRoutes.resolveRoute(group, feature)),
          isFalse,
          reason: '$group/$feature',
        );
      }
    });

    test('an unknown feature falls back to group/feature', () {
      expect(AppRoutes.resolveRoute('loan', 'new-thing'), 'loan/new-thing');
      expect(AppRoutes.resolveRoute('nope', 'x'), 'nope/x');
      expect(AppRoutes.featureRoute(groupKey: 'g'), 'g/');
    });
  });

  group('onGenerateRoute', () {
    test('known and empty names are left to the route table', () {
      expect(
        AppRoutes.onGenerateRoute(const RouteSettings(name: AppRoutes.login)),
        isNull,
      );
      expect(AppRoutes.onGenerateRoute(const RouteSettings(name: '')), isNull);
      expect(AppRoutes.onGenerateRoute(const RouteSettings()), isNull);
    });

    NotFoundScreen notFound(RouteSettings settings) {
      final route = AppRoutes.onGenerateRoute(settings) as MaterialPageRoute;
      expect(route.settings, same(settings));
      return route.builder(_FakeContext()) as NotFoundScreen;
    }

    test('an unknown page is the not-found page, titled from its name', () {
      final screen = notFound(
        const RouteSettings(name: '/loan/loan-settings/fancy-new-page'),
      );
      expect(screen.currentRoute, '/loan/loan-settings/fancy-new-page');
      expect(screen.title, 'Fancy New Page');
    });

    test('a short unknown name gets a generic title', () {
      expect(notFound(const RouteSettings(name: '/x')).title, 'Feature');
    });

    test('a title passed in wins', () {
      final screen = notFound(
        const RouteSettings(
          name: '/a/b/c',
          arguments: {'title': 'Asset Requests'},
        ),
      );
      expect(screen.title, 'Asset Requests');
    });
  });

  test(
    'signed-in pages are wrapped to rebuild on permission changes, sign-in pages are not',
    () {
      final routes = AppRoutes.routes;
      expect(
        routes.keys,
        containsAll([AppRoutes.splash, AppRoutes.login, AppRoutes.settings]),
      );
      expect(
        routes[AppRoutes.login]!(_FakeContext()).runtimeType.toString(),
        'LoginScreen',
      );
      expect(
        routes[AppRoutes.settings]!(_FakeContext()).runtimeType.toString(),
        'PermissionReload',
      );
      expect(AppRoutes.isUnknownRoute(AppRoutes.notFound), isTrue);
    },
  );
}

class _FakeContext extends Fake implements BuildContext {}
