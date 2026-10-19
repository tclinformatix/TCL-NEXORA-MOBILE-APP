import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/salary/salary_allowance_type_models.dart';
import 'package:nexora/models/salary/salary_type_common_models.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/providers/salaryProviders/salary_allowance_type_details_provider.dart';
import 'package:nexora/providers/salaryProviders/salary_allowance_type_provider.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/salary/modals/salary_allowance_type_modals.dart';
import 'package:nexora/screens/salary/salary_allowance_type_details_screen.dart';
import 'package:nexora/screens/salary/salary_allowance_types_screen.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;
import '../helpers/salary_type_fixtures.dart';

Widget _app({
  required FakeSalaryAllowanceTypeRepository repo,
  Set<String> denied = const {},
  required Widget home,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
      ChangeNotifierProvider<PermissionsProvider>.value(
        value: FakePermissionsProvider(denied: denied),
      ),
      ChangeNotifierProvider(
        create: (_) => SalaryAllowanceTypeProvider(repository: repo),
      ),
      ChangeNotifierProvider(
        create: (_) => SalaryAllowanceTypeDetailsProvider(repository: repo),
      ),
    ],
    child: ToastificationWrapper(
      child: MaterialApp(navigatorKey: AppRoutes.navigatorKey, home: home),
    ),
  );
}

Future<FakeSalaryAllowanceTypeRepository> _openList(
  WidgetTester tester, {
  FakeSalaryAllowanceTypeRepository? repository,
  Set<String> denied = const {},
}) async {
  tester.view.physicalSize = const Size(420, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final repo = repository ?? FakeSalaryAllowanceTypeRepository();
  await tester.pumpWidget(
    _app(repo: repo, denied: denied, home: const SalaryAllowanceTypesScreen()),
  );
  await tester.pumpAndSettle();
  return repo;
}

/// The details page is pushed over a blank page so that its back button and
/// the pop after a delete have somewhere to go.
Future<FakeSalaryAllowanceTypeRepository> _openDetails(
  WidgetTester tester, {
  FakeSalaryAllowanceTypeRepository? repository,
  Set<String> denied = const {},
  int id = 5,
}) async {
  tester.view.physicalSize = const Size(420, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final repo = repository ?? FakeSalaryAllowanceTypeRepository();
  await tester.pumpWidget(
    _app(repo: repo, denied: denied, home: const SizedBox()),
  );
  AppRoutes.navigatorKey.currentState!.push(
    MaterialPageRoute<void>(
      builder: (_) => SalaryAllowanceTypeDetailsScreen(allowanceTypeId: id),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

/// The toast manager is global: let any toast a test raised expire.
Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

/// The text field of the [CustomTextFormField] with this label.
Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is CustomTextFormField && w.label == label,
  ),
  matching: find.byType(TextField),
);

final _menuButtons = find.byWidgetPredicate((w) => w is PopupMenuButton);

Finder _submitButton() => find.descendant(
  of: find.byType(SalaryAllowanceTypeFormModal),
  matching: find.bySubtype<ElevatedButton>(),
);

/// Opens [SalaryAllowanceTypeFormModal] from a button and records what it pops.
Future<List<Map<String, dynamic>?>> _openForm(
  WidgetTester tester, {
  SalaryAllowanceTypeDetailModel? initial,
}) async {
  tester.view.physicalSize = const Size(420, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final results = <Map<String, dynamic>?>[];
  await tester.pumpWidget(
    ToastificationWrapper(
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  results.add(
                    await showModalBottomSheet<Map<String, dynamic>>(
                      context: context,
                      useSafeArea: true,
                      isScrollControlled: true,
                      requestFocus: false,
                      builder: (_) => SalaryAllowanceTypeFormModal(
                        companies: const [
                          SalaryTypeCompanyModel(id: 7, name: 'Tanvir'),
                        ],
                        calculationTypes: defaultAllowanceCalculationTypes,
                        defaultCompanyId: 7,
                        initial: initial,
                      ),
                    ),
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return results;
}

void main() {
  group('list', () {
    testWidgets('shows the company\'s types as cards', (tester) async {
      await _openList(tester);

      expect(find.text('Salary Allowance Types'), findsOneWidget);
      expect(find.text('Tanvir Constructions'), findsOneWidget);
      expect(find.text('Medical'), findsOneWidget);
      expect(find.text('Mobile'), findsOneWidget);
      expect(find.text('House Rent'), findsOneWidget);
      expect(find.text('ALLOWANCE-MED'), findsOneWidget);
      // A percentage type reads as a rate, a fixed one as taka.
      expect(find.textContaining('10%', findRichText: true), findsOneWidget);
      expect(
        find.textContaining('৳1,500.00', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('Non-Taxable'), findsOneWidget);
      expect(find.text('Mandatory'), findsOneWidget);
      expect(find.text('Inactive'), findsOneWidget);
    });

    testWidgets('asks for the first company\'s list with no filters', (
      tester,
    ) async {
      final repo = await _openList(tester);

      final query = repo.listQueries.single;
      expect(query['company_id'], 7);
      expect(query['is_active'], isNull);
      expect(query['search'], isNull);
      expect(query['page_size'], 20);
    });

    testWidgets('says so when there are none', (tester) async {
      await _openList(
        tester,
        repository: FakeSalaryAllowanceTypeRepository(types: []),
      );

      expect(find.text('No Salary Allowance Types Found'), findsOneWidget);
      expect(find.text('Create Salary Allowance Type'), findsWidgets);
    });

    testWidgets('without view permission nothing is asked for', (tester) async {
      final repo = await _openList(tester, denied: const {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(find.text('Medical'), findsNothing);
      expect(repo.listQueries, isEmpty);
    });

    testWidgets('the card menu only offers the record\'s history', (
      tester,
    ) async {
      await _openList(tester);

      await tester.tap(_menuButtons.first);
      await tester.pumpAndSettle();

      expect(find.text('View History'), findsOneWidget);
      expect(find.text('Edit'), findsNothing);
      expect(find.text('Delete'), findsNothing);
    });

    testWidgets('has no menu without the audit permission', (tester) async {
      await _openList(tester, denied: const {'audit-view'});

      expect(_menuButtons, findsNothing);
      expect(find.text('Medical'), findsOneWidget);
    });

    testWidgets('opens the record\'s history for the tapped card', (
      tester,
    ) async {
      final repo = await _openList(tester);

      await tester.tap(_menuButtons.first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('View History'));
      await tester.pumpAndSettle();

      expect(repo.historyRequests, [3]);
      expect(find.text('Salary Allowance Type History'), findsOneWidget);
    });

    testWidgets('create sends the typed type for the filtered company', (
      tester,
    ) async {
      // Only create is permitted among the FAB's actions, so it is a plain FAB.
      final repo = await _openList(tester, denied: const {'audit-view-model'});

      await tester.tap(find.byTooltip('Create Salary Allowance Type'));
      await tester.pumpAndSettle();
      expect(find.byType(SalaryAllowanceTypeFormModal), findsOneWidget);

      await tester.enterText(_field('Allowance Name'), '  Transport  ');
      await tester.enterText(_field('Default Amount (৳)'), '2500');
      await tester.enterText(_field('Description'), 'Commute');
      await tester.tap(_submitButton());
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.created.single, {
        'company': 7,
        'allowance_name': 'Transport',
        'calculation_type': 'FIXED',
        'default_amount': '2500.00',
        'is_taxable': true,
        'is_mandatory': false,
        'is_active': true,
        'description': 'Commute',
      });
      expect(find.byType(SalaryAllowanceTypeFormModal), findsNothing);
      await _settleToasts(tester);
    });
  });

  group('form', () {
    testWidgets('a blank name is refused and nothing is popped', (
      tester,
    ) async {
      final results = await _openForm(tester);

      await tester.enterText(_field('Default Amount (৳)'), '100');
      await tester.tap(_submitButton());
      await tester.pump();

      expect(results, isEmpty);
      expect(find.byType(SalaryAllowanceTypeFormModal), findsOneWidget);
      await _settleToasts(tester);
    });

    testWidgets('a missing amount is refused', (tester) async {
      final results = await _openForm(tester);

      await tester.enterText(_field('Allowance Name'), 'Transport');
      await tester.tap(_submitButton());
      await tester.pump();

      expect(results, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('edit seeds the record, shows no company and omits it', (
      tester,
    ) async {
      final results = await _openForm(
        tester,
        initial: SalaryAllowanceTypeDetailModel.fromJson(
          allowanceTypeDetailJson(id: 5),
        ),
      );

      expect(find.text('Edit Salary Allowance Type'), findsOneWidget);
      expect(find.text('House Rent'), findsOneWidget);
      // The record is a percentage one, so the amount reads as a rate.
      expect(find.text('40.00'), findsOneWidget);
      expect(_field('Percentage of Base Salary (%)'), findsOneWidget);

      await tester.tap(_submitButton());
      await tester.pumpAndSettle();

      expect(results.single, {
        'allowance_name': 'House Rent',
        'calculation_type': 'PERCENTAGE',
        'default_amount': '40.00',
        'is_taxable': true,
        'is_mandatory': false,
        'is_active': true,
        'description': 'Housing support.',
      });
    });

    testWidgets('a percentage of 0 or 100 is refused, in between is sent', (
      tester,
    ) async {
      final results = await _openForm(
        tester,
        initial: SalaryAllowanceTypeDetailModel.fromJson(
          allowanceTypeDetailJson(id: 5),
        ),
      );
      final amount = _field('Percentage of Base Salary (%)');

      await tester.enterText(amount, '100');
      await tester.tap(_submitButton());
      await tester.pump();
      expect(results, isEmpty);
      await _settleToasts(tester);

      await tester.enterText(amount, '0');
      await tester.tap(_submitButton());
      await tester.pump();
      expect(results, isEmpty);
      await _settleToasts(tester);

      await tester.enterText(amount, '12.5');
      await tester.tap(_submitButton());
      await tester.pumpAndSettle();
      expect(results.single?['default_amount'], '12.50');
    });
  });

  group('details', () {
    testWidgets('shows the record\'s specifications and information', (
      tester,
    ) async {
      final repo = await _openDetails(tester);

      expect(repo.detailRequests, [5]);
      expect(find.text('Salary Allowance Type Details'), findsOneWidget);
      expect(find.text('House Rent'), findsWidgets);
      expect(find.text('ALLOWANCE-HR'), findsWidgets);
      expect(find.text('Allowance Specifications'), findsOneWidget);
      expect(find.text('Percentage of Base Salary'), findsOneWidget);
      expect(find.text('40%'), findsOneWidget);
      expect(find.text('Subject to Tax'), findsOneWidget);
      expect(find.text('Tanvir Constructions (TCL)'), findsOneWidget);
      expect(find.text('Oct 01, 2026  09:30 AM'), findsOneWidget);
      expect(find.text('Housing support.'), findsOneWidget);
    });

    testWidgets('a record with no description says so', (tester) async {
      final repo = FakeSalaryAllowanceTypeRepository()
        ..detail = SalaryAllowanceTypeDetailModel.fromJson(
          allowanceTypeDetailJson(id: 5, description: ''),
        );
      await _openDetails(tester, repository: repo);

      expect(find.text('No description provided.'), findsOneWidget);
    });

    testWidgets('a failed load shows the backend\'s message', (tester) async {
      final repo = FakeSalaryAllowanceTypeRepository()
        ..detailsError = apiError('Not found', statusCode: 404);
      await _openDetails(tester, repository: repo);

      expect(find.text('Not found'), findsOneWidget);
      expect(find.byType(FloatingActionButton), findsNothing);
    });

    testWidgets('without view permission the record is not requested', (
      tester,
    ) async {
      final repo = await _openDetails(tester, denied: const {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(repo.detailRequests, isEmpty);
    });

    testWidgets('offers edit, delete and history when all are permitted', (
      tester,
    ) async {
      await _openDetails(tester);

      await tester.tap(find.byType(FloatingActionButton).first);
      await tester.pumpAndSettle();

      expect(find.byTooltip('Edit Salary Allowance Type'), findsOneWidget);
      expect(find.byTooltip('Delete Salary Allowance Type'), findsOneWidget);
      expect(find.byTooltip('Audit History'), findsOneWidget);
    });

    testWidgets('has no actions when none is permitted', (tester) async {
      await _openDetails(
        tester,
        denied: const {'update', 'delete', 'audit-view'},
      );

      expect(find.text('Allowance Specifications'), findsOneWidget);
      expect(find.byType(FloatingActionButton), findsNothing);
    });

    testWidgets('edit sends the changed fields and reloads the record', (
      tester,
    ) async {
      final repo = await _openDetails(
        tester,
        denied: const {'delete', 'audit-view'},
      );

      await tester.tap(find.byTooltip('Edit Salary Allowance Type'));
      await tester.pumpAndSettle();
      await tester.enterText(_field('Allowance Name'), 'Rent');
      await tester.tap(_submitButton());
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.updated.single.id, 5);
      expect(repo.updated.single.data['allowance_name'], 'Rent');
      expect(repo.updated.single.data.containsKey('company'), isFalse);
      expect(repo.detailRequests, [5, 5]);
      await _settleToasts(tester);
    });

    testWidgets('delete asks first, then deletes and leaves the page', (
      tester,
    ) async {
      final repo = await _openDetails(
        tester,
        denied: const {'update', 'audit-view'},
      );

      await tester.tap(find.byTooltip('Delete Salary Allowance Type'));
      await tester.pumpAndSettle();
      expect(find.text('Delete Salary Allowance Type'), findsOneWidget);
      expect(repo.deleted, isEmpty);

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete'),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.deleted, [5]);
      expect(find.byType(SalaryAllowanceTypeDetailsScreen), findsNothing);
      await _settleToasts(tester);
    });

    testWidgets('a refused delete keeps the page', (tester) async {
      final repo = await _openDetails(
        tester,
        denied: const {'update', 'audit-view'},
      );
      repo.mutationError = apiError('Allowance type is in use.');

      await tester.tap(find.byTooltip('Delete Salary Allowance Type'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete'),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.deleted, isEmpty);
      expect(find.byType(SalaryAllowanceTypeDetailsScreen), findsOneWidget);
      await _settleToasts(tester);
    });

    testWidgets('history is fetched for this record', (tester) async {
      final repo = await _openDetails(
        tester,
        denied: const {'update', 'delete'},
      );

      await tester.tap(find.byTooltip('Audit History'));
      await tester.pumpAndSettle();

      expect(repo.historyRequests, [5]);
      expect(find.text('Salary Allowance Type History'), findsOneWidget);
    });
  });
}
