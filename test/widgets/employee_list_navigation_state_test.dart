import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/employee/employee_common_models.dart';
import 'package:nexora/models/employee/employee_list_models.dart';
import 'package:nexora/providers/employeeProviders/employees_provider.dart';
import 'package:nexora/routes/app_navigation.dart';
import 'package:nexora/routes/navigation_history.dart';
import 'package:nexora/screens/employees/employee_list_screen.dart';
import 'package:provider/provider.dart';

import '../helpers/employee_app.dart';
import '../helpers/employee_fixtures.dart';

/// The employee list is the first feature to get its filters back when back
/// navigation returns to it. `home` has the route name `/`, so the history is
/// seeded with it and a stub stands in for "another drawer destination".
const _list = '/';
const _other = '/other';

EmployeesProvider _provider(WidgetTester tester) =>
    tester.element(find.byType(EmployeeListScreen)).read<EmployeesProvider>();

Future<EmployeeFakes> _open(WidgetTester tester, {EmployeeFakes? fakes}) async {
  AppNavigation.routeTableOverride = {
    _list: (_) => const EmployeeListScreen(),
    _other: (_) => const Scaffold(body: Text('Elsewhere')),
  };
  AppNavigation.history = NavigationHistory(maxEntries: 50)
    ..reset([const HistoryEntry(_list)]);
  addTearDown(() {
    AppNavigation.routeTableOverride = null;
    AppNavigation.history = NavigationHistory(maxEntries: 50);
  });
  return openEmployees(tester, const EmployeeListScreen(), fakes: fakes);
}

Future<void> _leaveAndComeBack(WidgetTester tester) async {
  AppNavigation.switchTo(_other);
  await tester.pumpAndSettle();
  expect(find.text('Elsewhere'), findsOneWidget);
  expect(AppNavigation.goBack(), isTrue);
  await tester.pumpAndSettle();
  expect(find.byType(EmployeeListScreen), findsOneWidget);
}

void main() {
  testWidgets('back returns to the list with its filters, search and page', (
    tester,
  ) async {
    final fakes = await _open(tester);
    final before = _provider(tester);
    await before.selectCompany(8);
    await before.selectStatus(null);
    await before.selectLocation(1);
    await before.handleSearch('amina');
    await tester.pumpAndSettle();

    await _leaveAndComeBack(tester);

    final provider = _provider(tester);
    expect(provider.selectedCompanyId, 8);
    expect(provider.selectedStatus, isNull, reason: 'All statuses is a choice');
    expect(provider.selectedLocationId, 1);
    expect(provider.searchQuery, 'amina');
    final query = fakes.employees.listQueries.last;
    expect(query['company_id'], 8);
    expect(query['status'], isNull);
    expect(query['location_id'], 1);
    expect(query['search'], 'amina');
    // The search box shows what the list is filtered by.
    expect(find.widgetWithText(TextField, 'amina'), findsOneWidget);
  });

  testWidgets('a visit that is not a back starts fresh', (tester) async {
    final fakes = await _open(tester);
    await _provider(tester).selectCompany(8);
    await _provider(tester).handleSearch('amina');
    await tester.pumpAndSettle();

    AppNavigation.switchTo(_other);
    await tester.pumpAndSettle();
    AppNavigation.switchTo(_list);
    await tester.pumpAndSettle();

    final provider = _provider(tester);
    expect(provider.selectedCompanyId, 7);
    expect(provider.selectedStatus, 'Active');
    expect(provider.searchQuery, isEmpty);
    expect(fakes.employees.listQueries.last['company_id'], 7);
  });

  testWidgets('a company the account lost falls back to the default', (
    tester,
  ) async {
    final fakes = await _open(tester);
    await _provider(tester).selectCompany(8);
    await _provider(tester).selectLocation(1);
    await tester.pumpAndSettle();

    fakes.employees.utils = const EmployeeListUtils(
      companies: [EmployeeCompanyOption(id: 7, name: 'Acme Ltd')],
      statuses: employeeDefaultStatuses,
    );
    await _leaveAndComeBack(tester);

    final provider = _provider(tester);
    expect(provider.selectedCompanyId, 7);
    expect(provider.selectedLocationId, isNull);
    final query = fakes.employees.listQueries.last;
    expect(query['company_id'], 7);
    expect(query['location_id'], isNull);
    expect(query['page'], 1);
  });

  test(
    'a restored page that no longer exists falls back to page one',
    () async {
      final repo = FakeEmployeeRepository();
      final provider = EmployeesProvider(repository: repo);
      provider.resetDataAndState();
      provider.restoreNavigationState({
        'company': 7,
        'location': null,
        'department': null,
        'designation': null,
        'status': 'Active',
        'search': '',
        'page': 3,
      });
      // The page-3 request is refused (the data shrank), the retry succeeds.
      repo.nextListError = employeeError('Invalid page.');

      await provider.fetchUtils();

      expect([for (final q in repo.listQueries) q['page']], [3, 1]);
      expect(provider.listError, isNull);
      expect(provider.items, isNotEmpty);
    },
  );

  test(
    'capture is empty until a company is chosen, then holds the choices',
    () async {
      final provider = EmployeesProvider(repository: FakeEmployeeRepository());
      expect(provider.captureNavigationState(), isNull);

      await provider.fetchUtils();
      await provider.selectStatus(null);
      await provider.handleSearch(' amina ');

      expect(provider.captureNavigationState(), {
        'company': 7,
        'location': null,
        'department': null,
        'designation': null,
        'status': null,
        'search': 'amina',
        'page': 1,
      });
    },
  );
}
