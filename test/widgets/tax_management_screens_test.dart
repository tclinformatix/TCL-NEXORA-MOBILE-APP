import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/payroll/manual_tax_models.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/payrollProviders/manual_tax_provider.dart';
import 'package:nexora/providers/payrollProviders/tax_bracket_provider.dart';
import 'package:nexora/providers/payrollProviders/tax_management_provider.dart';
import 'package:nexora/providers/payrollProviders/tax_summary_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/payroll/manual_tax_screen.dart';
import 'package:nexora/screens/payroll/modals/manual_tax_modals.dart';
import 'package:nexora/screens/payroll/modals/tax_bracket_modals.dart';
import 'package:nexora/screens/payroll/modals/tax_summary_modals.dart';
import 'package:nexora/screens/payroll/tax_brackets_screen.dart';
import 'package:nexora/screens/payroll/tax_management_screen.dart';
import 'package:nexora/screens/payroll/tax_summary_screen.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:toastification/toastification.dart';

import '../helpers/bank_advice_fixtures.dart' show FeatureGatedPermissions;
import '../helpers/my_advance_fixtures.dart' show FakeAuthProvider;
import '../helpers/tax_management_fixtures.dart';

Future<void> _pump(
  WidgetTester tester, {
  required Widget home,
  required List<SingleChildWidget> providers,
  Set<String> denied = const {},
  Set<String> deniedFeatures = const {},
  Map<String, WidgetBuilder> routes = const {},
}) async {
  tester.view.physicalSize = const Size(420, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
        ChangeNotifierProvider<PermissionsProvider>.value(
          value: FeatureGatedPermissions(
            denied: denied,
            deniedFeatures: deniedFeatures,
          ),
        ),
        ...providers,
      ],
      child: ToastificationWrapper(
        child: MaterialApp(
          navigatorKey: AppRoutes.navigatorKey,
          routes: routes,
          home: home,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// The toast manager is global: let any toast a test raised expire.
Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

/// A toast cannot be asserted after `pumpAndSettle` (its progress bar animates
/// until it closes), so step through its entrance by hand.
Future<void> _showToast(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// The text field of the [CustomTextFormField] with this label.
Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is CustomTextFormField && w.label == label,
  ),
  matching: find.byType(TextField),
);

final _menuButtons = find.byWidgetPredicate((w) => w is PopupMenuButton);

/// Opens the menu of the card that contains [text] and picks [entry].
Future<void> _pickFromMenu(
  WidgetTester tester, {
  required Type card,
  required String text,
  required String entry,
}) async {
  final cardFinder = find.ancestor(
    of: find.text(text),
    matching: find.byType(card),
  );
  await tester.tap(find.descendant(of: cardFinder, matching: _menuButtons));
  await tester.pumpAndSettle();
  await tester.tap(find.text(entry));
  await tester.pumpAndSettle();
}

Finder _submitIn(Type form) => find.descendant(
  of: find.byType(form),
  matching: find.bySubtype<ElevatedButton>(),
);

void main() {
  // ── Hub ────────────────────────────────────────────────────────────────────

  group('Tax Management hub', () {
    Future<void> openHub(
      WidgetTester tester, {
      Set<String> deniedFeatures = const {},
    }) => _pump(
      tester,
      home: const TaxManagementScreen(),
      deniedFeatures: deniedFeatures,
      providers: [
        ChangeNotifierProvider(create: (_) => TaxManagementProvider()),
      ],
      routes: {
        AppRoutes.taxSummary: (_) => const Scaffold(body: Text('summary page')),
        AppRoutes.taxBrackets: (_) =>
            const Scaffold(body: Text('brackets page')),
        AppRoutes.manualTax: (_) => const Scaffold(body: Text('manual page')),
      },
    );

    testWidgets('shows the three lists as tiles', (tester) async {
      await openHub(tester);

      expect(find.text('Tax Management'), findsOneWidget);
      expect(find.text('Tax Summary'), findsOneWidget);
      expect(find.text('Tax Brackets'), findsOneWidget);
      expect(find.text('Manual Tax'), findsOneWidget);
    });

    testWidgets('each tile opens its own list', (tester) async {
      await openHub(tester);

      await tester.tap(find.text('Tax Brackets'));
      await tester.pumpAndSettle();
      expect(find.text('brackets page'), findsOneWidget);

      AppRoutes.navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Manual Tax'));
      await tester.pumpAndSettle();
      expect(find.text('manual page'), findsOneWidget);

      AppRoutes.navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tax Summary'));
      await tester.pumpAndSettle();
      expect(find.text('summary page'), findsOneWidget);
    });

    testWidgets('a list the user may not view is not offered', (tester) async {
      await openHub(tester, deniedFeatures: const {'tax-brackets'});

      expect(find.text('Tax Summary'), findsOneWidget);
      expect(find.text('Manual Tax'), findsOneWidget);
      expect(find.text('Tax Brackets'), findsNothing);
    });

    testWidgets('without the hub\'s own permission nothing is offered', (
      tester,
    ) async {
      await openHub(tester, deniedFeatures: const {'tax-management'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(find.text('Tax Summary'), findsNothing);
    });

    testWidgets('with the hub but no list, it says so', (tester) async {
      await openHub(
        tester,
        deniedFeatures: const {'tax-summary', 'tax-brackets', 'manual-tax'},
      );

      expect(find.text('Nothing to Open'), findsOneWidget);
      expect(find.byType(NoPermissionDialog), findsNothing);
    });
  });

  // ── Tax Brackets ───────────────────────────────────────────────────────────

  group('Tax Brackets', () {
    Future<FakeTaxBracketRepository> open(
      WidgetTester tester, {
      FakeTaxBracketRepository? repository,
      Set<String> denied = const {},
    }) async {
      final repo = repository ?? FakeTaxBracketRepository();
      await _pump(
        tester,
        home: const TaxBracketsScreen(),
        denied: denied,
        providers: [
          ChangeNotifierProvider(
            create: (_) => TaxBracketProvider(repository: repo),
          ),
        ],
      );
      return repo;
    }

    testWidgets('lists the company\'s brackets as cards', (tester) async {
      final repo = await open(tester);

      expect(find.text('Tax Brackets'), findsOneWidget);
      expect(find.text('Tanvir Constructions'), findsOneWidget);
      expect(find.text('First 350k'), findsOneWidget);
      expect(find.text('Next 350k'), findsOneWidget);
      expect(find.text('Rest of income'), findsOneWidget);
      expect(find.text('Male'), findsNWidgets(3));
      expect(find.text('Active'), findsNWidgets(2));
      expect(find.text('Inactive'), findsOneWidget);
      expect(
        find.text('Range: ৳350,000.01 – ৳700,000.00', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.text('Range: ৳700,000.00 and above', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('Rate: 5.00%', findRichText: true), findsOneWidget);
      expect(repo.listQueries.single['company_id'], 7);
    });

    testWidgets('says so when there are none', (tester) async {
      await open(tester, repository: FakeTaxBracketRepository(brackets: []));

      expect(find.text('No Tax Brackets Found'), findsOneWidget);
      expect(find.text('Create Tax Bracket'), findsWidgets);
    });

    testWidgets('without view permission nothing is asked for', (tester) async {
      final repo = await open(tester, denied: const {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(repo.listQueries, isEmpty);
    });

    testWidgets('a card opens what the row carries, including "no limit"', (
      tester,
    ) async {
      await open(tester);

      await tester.tap(find.text('Rest of income'));
      await tester.pumpAndSettle();

      expect(find.byType(TaxBracketDetailsModal), findsOneWidget);
      expect(find.text('Tax Bracket Details'), findsOneWidget);
      expect(find.text('Rest of income (no limit)'), findsOneWidget);
      expect(find.text('15.00%'), findsOneWidget);
      expect(find.text('Jul 01, 2026'), findsOneWidget);
      expect(find.text('No end date'), findsOneWidget);
    });

    testWidgets('the menu keeps only the permitted actions', (tester) async {
      await open(tester, denied: const {'update', 'audit-view'});

      await tester.tap(_menuButtons.first);
      await tester.pumpAndSettle();

      expect(find.text('Delete'), findsOneWidget);
      expect(find.text('Edit'), findsNothing);
      expect(find.text('View History'), findsNothing);
    });

    testWidgets('has no menu when no action is permitted', (tester) async {
      await open(tester, denied: const {'update', 'delete', 'audit-view'});

      expect(_menuButtons, findsNothing);
      expect(find.text('First 350k'), findsOneWidget);
    });

    testWidgets('delete asks first, then removes the bracket', (tester) async {
      final repo = await open(tester);

      await _pickFromMenu(
        tester,
        card: TaxBracketListCard,
        text: 'Next 350k',
        entry: 'Delete',
      );
      expect(find.text('Delete Tax Bracket'), findsOneWidget);
      expect(repo.deleted, isEmpty);

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete'),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.deleted, [2]);
      expect(find.text('Next 350k'), findsNothing);
      await _settleToasts(tester);
    });

    testWidgets('a refused delete keeps the bracket', (tester) async {
      final repo = await open(tester);
      repo.mutationError = apiError('Tax bracket is in use.');

      await _pickFromMenu(
        tester,
        card: TaxBracketListCard,
        text: 'Next 350k',
        entry: 'Delete',
      );
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete'),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.deleted, isEmpty);
      expect(find.text('Next 350k'), findsOneWidget);
      await _settleToasts(tester);
    });

    testWidgets('edit starts from the row and sends the whole record', (
      tester,
    ) async {
      final repo = await open(tester);

      await _pickFromMenu(
        tester,
        card: TaxBracketListCard,
        text: 'Next 350k',
        entry: 'Edit',
      );
      expect(find.byType(TaxBracketFormModal), findsOneWidget);
      expect(
        tester.widget<TextField>(_field('Bracket Name')).controller?.text,
        'Next 350k',
      );
      expect(
        tester.widget<TextField>(_field('Max Amount (৳)')).controller?.text,
        '700000.00',
      );

      await tester.enterText(_field('Bracket Name'), 'Second slab');
      await tester.enterText(_field('Tax Rate (%)'), '7.5');
      await tester.tap(_submitIn(TaxBracketFormModal));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.updated.single.id, 2);
      expect(repo.updated.single.data, {
        'company': 7,
        'gender': 'male',
        'bracket_name': 'Second slab',
        'min_amount': '350000.01',
        'max_amount': '700000.00',
        'tax_rate': '7.50',
        'effective_from': '2026-07-01',
        'effective_to': '2027-06-30',
        'is_active': true,
      });
      await _settleToasts(tester);
    });

    testWidgets('editing the open-ended bracket sends no maximum', (
      tester,
    ) async {
      final repo = await open(tester);

      await _pickFromMenu(
        tester,
        card: TaxBracketListCard,
        text: 'Rest of income',
        entry: 'Edit',
      );
      await tester.tap(_submitIn(TaxBracketFormModal));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.updated.single.data['max_amount'], isNull);
      expect(repo.updated.single.data['effective_to'], isNull);
      expect(repo.updated.single.data['is_active'], false);
      await _settleToasts(tester);
    });

    testWidgets('a maximum below the minimum stays in the form', (
      tester,
    ) async {
      final repo = await open(tester);

      await _pickFromMenu(
        tester,
        card: TaxBracketListCard,
        text: 'Next 350k',
        entry: 'Edit',
      );
      await tester.enterText(_field('Max Amount (৳)'), '100');
      await tester.tap(_submitIn(TaxBracketFormModal));
      await _showToast(tester);

      expect(
        find.text('Minimum amount cannot be greater than maximum amount'),
        findsOneWidget,
      );
      expect(find.byType(TaxBracketFormModal), findsOneWidget);
      expect(repo.updated, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('a rate above 100 stays in the form', (tester) async {
      final repo = await open(tester);

      await _pickFromMenu(
        tester,
        card: TaxBracketListCard,
        text: 'Next 350k',
        entry: 'Edit',
      );
      await tester.enterText(_field('Tax Rate (%)'), '101');
      await tester.tap(_submitIn(TaxBracketFormModal));
      await _showToast(tester);

      expect(find.text('Tax rate must be between 0 and 100'), findsOneWidget);
      expect(repo.updated, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('create asks for a gender before anything else', (
      tester,
    ) async {
      final repo = await open(tester, denied: const {'audit-view-model'});

      await tester.tap(find.byTooltip('Create Tax Bracket'));
      await tester.pumpAndSettle();
      expect(find.byType(TaxBracketFormModal), findsOneWidget);
      await tester.tap(_submitIn(TaxBracketFormModal));
      await _showToast(tester);

      expect(find.text('Please select a gender'), findsOneWidget);
      expect(repo.created, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('create is not offered without the permission', (tester) async {
      await open(tester, denied: const {'create', 'audit-view-model'});

      expect(find.byTooltip('Create Tax Bracket'), findsNothing);
    });

    testWidgets('searching asks the backend, once typing settles', (
      tester,
    ) async {
      final repo = await open(tester);

      await tester.enterText(find.byType(TextField).first, 'rest');
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pumpAndSettle();

      expect(repo.listQueries.last['search'], 'rest');
    });

    testWidgets('the gender filter narrows the list', (tester) async {
      final repo = await open(tester);

      await tester.tap(find.byTooltip('Tax Bracket Filters'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('All Genders'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Female').last);
      await tester.pumpAndSettle();

      expect(repo.listQueries.last['gender'], 'female');
    });
  });

  // ── Manual Tax ─────────────────────────────────────────────────────────────

  group('Manual Tax', () {
    Future<FakeManualTaxRepository> open(
      WidgetTester tester, {
      FakeManualTaxRepository? repository,
      Set<String> denied = const {},
    }) async {
      final repo = repository ?? FakeManualTaxRepository();
      await _pump(
        tester,
        home: const ManualTaxScreen(),
        denied: denied,
        providers: [
          ChangeNotifierProvider(
            create: (_) => ManualTaxProvider(repository: repo),
          ),
        ],
      );
      return repo;
    }

    testWidgets('lists the company\'s manual taxes', (tester) async {
      final repo = await open(tester);

      expect(find.text('Manual Tax'), findsOneWidget);
      expect(find.text('Rina Akter'), findsOneWidget);
      expect(find.text('Aminul Islam'), findsOneWidget);
      expect(find.text('EMP-002'), findsOneWidget);
      expect(
        find.text('Tax Amount: ৳8,500.50', findRichText: true),
        findsOneWidget,
      );
      expect(repo.listQueries.single['company_id'], 7);
      expect(repo.optionQueries, hasLength(1));
    });

    testWidgets('says so when there are none', (tester) async {
      await open(tester, repository: FakeManualTaxRepository(records: []));

      expect(find.text('No Manual Taxes Found'), findsOneWidget);
      expect(find.text('Add Manual Tax'), findsWidgets);
    });

    testWidgets('without view permission nothing is asked for', (tester) async {
      final repo = await open(tester, denied: const {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(repo.listQueries, isEmpty);
    });

    testWidgets('a card opens what the row carries', (tester) async {
      await open(tester);

      await tester.tap(find.text('Rina Akter'));
      await tester.pumpAndSettle();

      expect(find.byType(ManualTaxDetailsModal), findsOneWidget);
      expect(find.text('Manual Tax Details'), findsOneWidget);
      expect(find.text('Fixed Tax Amount'), findsOneWidget);
      expect(find.text('৳8,500.50'), findsOneWidget);
      expect(find.text('Oct 01, 2026  09:30 AM'), findsOneWidget);
    });

    testWidgets('edit shows who it is for and sends only the amount', (
      tester,
    ) async {
      final repo = await open(tester);

      await _pickFromMenu(
        tester,
        card: ManualTaxListCard,
        text: 'Rina Akter',
        entry: 'Edit',
      );
      expect(find.byType(ManualTaxFormModal), findsOneWidget);
      expect(find.text('EMP-002 - Rina Akter'), findsOneWidget);
      expect(
        tester.widget<TextField>(_field('Tax Amount (৳)')).controller?.text,
        '8500.50',
      );

      await tester.enterText(_field('Tax Amount (৳)'), '9000');
      await tester.tap(_submitIn(ManualTaxFormModal));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.updated.single.id, 2);
      expect(repo.updated.single.data, {'amount': '9000.00'});
      await _settleToasts(tester);
    });

    testWidgets('an amount of zero stays in the form', (tester) async {
      final repo = await open(tester);

      await _pickFromMenu(
        tester,
        card: ManualTaxListCard,
        text: 'Rina Akter',
        entry: 'Edit',
      );
      await tester.enterText(_field('Tax Amount (৳)'), '0');
      await tester.tap(_submitIn(ManualTaxFormModal));
      await _showToast(tester);

      expect(find.text('Please enter a tax amount above zero'), findsOneWidget);
      expect(repo.updated, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('create needs an employee, and loads the company\'s', (
      tester,
    ) async {
      final repo = await open(tester, denied: const {'audit-view-model'});
      repo.optionQueries.clear();

      await tester.tap(find.byTooltip('Add Manual Tax'));
      await tester.pumpAndSettle();

      expect(find.byType(ManualTaxFormModal), findsOneWidget);
      expect(repo.optionQueries.single.kinds, {ManualTaxOptionKind.employee});

      await tester.enterText(_field('Tax Amount (৳)'), '500');
      await tester.tap(_submitIn(ManualTaxFormModal));
      await _showToast(tester);

      expect(find.text('Please select an employee'), findsOneWidget);
      expect(repo.created, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('delete asks first, then removes the record', (tester) async {
      final repo = await open(tester);

      await _pickFromMenu(
        tester,
        card: ManualTaxListCard,
        text: 'Rina Akter',
        entry: 'Delete',
      );
      expect(find.text('Delete Manual Tax'), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete'),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.deleted, [2]);
      expect(find.text('Rina Akter'), findsNothing);
      await _settleToasts(tester);
    });

    testWidgets('the menu keeps only the permitted actions', (tester) async {
      await open(tester, denied: const {'update', 'delete'});

      await tester.tap(_menuButtons.first);
      await tester.pumpAndSettle();

      expect(find.text('View History'), findsOneWidget);
      expect(find.text('Edit'), findsNothing);
      expect(find.text('Delete'), findsNothing);
    });

    testWidgets('searching asks the backend, once typing settles', (
      tester,
    ) async {
      final repo = await open(tester);

      await tester.enterText(find.byType(TextField).first, 'rina');
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pumpAndSettle();

      expect(repo.listQueries.last['search'], 'rina');
    });

    testWidgets('picking a location narrows the list and reloads the pickers', (
      tester,
    ) async {
      final repo = await open(tester);
      repo.optionQueries.clear();

      await tester.tap(find.byTooltip('Manual Tax Filters'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('All Locations'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('LOC-2 - Chattogram').last);
      await tester.pumpAndSettle();

      expect(repo.listQueries.last['location_id'], 2);
      expect(repo.optionQueries.single.locationId, 2);
      expect(repo.optionQueries.single.kinds, {
        ManualTaxOptionKind.department,
        ManualTaxOptionKind.employee,
      });
    });
  });

  // ── Tax Summary ────────────────────────────────────────────────────────────

  group('Tax Summary', () {
    Future<FakeTaxSummaryRepository> open(
      WidgetTester tester, {
      FakeTaxSummaryRepository? repository,
      Set<String> denied = const {},
    }) async {
      final repo = repository ?? FakeTaxSummaryRepository();
      await _pump(
        tester,
        home: const TaxSummaryScreen(),
        denied: denied,
        providers: [
          ChangeNotifierProvider(
            create: (_) => TaxSummaryProvider(repository: repo),
          ),
        ],
      );
      return repo;
    }

    testWidgets('lists the company\'s payroll runs', (tester) async {
      final repo = await open(tester);

      expect(find.text('Tax Summary'), findsOneWidget);
      expect(find.text('October 2026 Payroll'), findsOneWidget);
      expect(find.text('September 2026 Payroll'), findsOneWidget);
      expect(find.text('Approved'), findsOneWidget);
      expect(find.text('Draft'), findsOneWidget);
      expect(
        find.text('Total Net Pay: ৳540,000.00', findRichText: true),
        findsNWidgets(2),
      );
      expect(repo.listQueries.single['company_id'], 7);
    });

    testWidgets('says so when there are no runs', (tester) async {
      await open(tester, repository: FakeTaxSummaryRepository(runs: []));
      expect(find.text('No Payroll Runs Found'), findsOneWidget);
    });

    testWidgets('without view permission nothing is asked for', (tester) async {
      final repo = await open(tester, denied: const {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(repo.listQueries, isEmpty);
    });

    testWidgets('a card opens the run\'s tax summary', (tester) async {
      final repo = await open(tester);

      await tester.tap(find.text('October 2026 Payroll'));
      await tester.pumpAndSettle();

      expect(find.byType(TaxRunSummarySheet), findsOneWidget);
      expect(find.text('Payroll Run Tax Summary'), findsOneWidget);
      expect(find.text('৳540,000.00'), findsWidgets);
      expect(find.text('৳23,500.50'), findsOneWidget);
      expect(repo.runSummaryRequests, [2]);
    });

    testWidgets('a failed summary says so and can be retried', (tester) async {
      final repo = await open(
        tester,
        repository: FakeTaxSummaryRepository()
          ..summaryError = apiError('Not found'),
      );

      await tester.tap(find.text('October 2026 Payroll'));
      await tester.pumpAndSettle();
      expect(find.text('Not found'), findsOneWidget);

      repo.summaryError = null;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('৳23,500.50'), findsOneWidget);
      expect(repo.runSummaryRequests, [2, 2]);
    });

    testWidgets(
      'from the summary: the employees taxed, then one\'s calculation',
      (tester) async {
        final repo = await open(tester);

        await tester.tap(find.text('October 2026 Payroll'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('View Employees with Tax'));
        await tester.pumpAndSettle();

        expect(find.byType(TaxEmployeesWithTaxSheet), findsOneWidget);
        expect(find.text('Employees with Tax'), findsWidgets);
        expect(find.text('Aminul Islam'), findsOneWidget);
        expect(find.text('Rina Akter'), findsOneWidget);
        expect(repo.employeeRequests, [2]);

        await tester.tap(find.text('Aminul Islam'));
        await tester.pumpAndSettle();

        expect(find.byType(TaxEmployeeDetailsSheet), findsOneWidget);
        expect(repo.detailsRequests.single, (runId: 2, employeeId: 'EMP-001'));
        expect(find.text('Calculation Steps'), findsOneWidget);
        expect(find.text('Exemption amount calculated'), findsOneWidget);
        expect(find.text('Progressive tax calculation'), findsOneWidget);
        expect(find.text('(5% × 40,000.00) = 2,000.00'), findsOneWidget);
      },
    );

    testWidgets('the progressive step draws its bracket table', (tester) async {
      await open(tester);
      await tester.tap(find.text('October 2026 Payroll'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('View Employees with Tax'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Aminul Islam'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Progressive Tax Bracket Breakdown'),
        200,
        scrollable: find.byType(Scrollable).last,
      );

      expect(find.text('Progressive Tax Bracket Breakdown'), findsOneWidget);
      expect(find.text('First 350k'), findsOneWidget);
      expect(find.text('Rest of income'), findsOneWidget);
      expect(find.text('৳350,000.01 and above'), findsOneWidget);
      expect(find.text('Total Progressive Tax'), findsOneWidget);
    });

    testWidgets('the employee list can be filtered', (tester) async {
      await open(tester);
      await tester.tap(find.text('October 2026 Payroll'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('View Employees with Tax'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.descendant(
          of: find.byType(TaxEmployeesWithTaxSheet),
          matching: find.byType(TextField),
        ),
        'rina',
      );
      await tester.pumpAndSettle();

      expect(find.text('Rina Akter'), findsOneWidget);
      expect(find.text('Aminul Islam'), findsNothing);
    });

    testWidgets('the card menu opens the employees directly', (tester) async {
      final repo = await open(tester);

      await _pickFromMenu(
        tester,
        card: TaxPayrollRunCard,
        text: 'September 2026 Payroll',
        entry: 'Employees with Tax',
      );

      expect(find.byType(TaxEmployeesWithTaxSheet), findsOneWidget);
      expect(repo.employeeRequests, [1]);
    });

    testWidgets('the fiscal summary asks for a range first', (tester) async {
      final repo = await open(tester);

      await tester.tap(find.byTooltip('Fiscal Year Summary'));
      await _showToast(tester);

      expect(
        find.text('Set a fiscal start and end date in the filters first'),
        findsOneWidget,
      );
      expect(find.byType(TaxFiscalSummarySheet), findsNothing);
      expect(repo.fiscalRequests, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('clearing a fiscal date asks again without it', (tester) async {
      final repo = await open(tester);
      final provider = tester
          .element(find.byType(TaxSummaryScreen))
          .read<TaxSummaryProvider>();
      await provider.setFiscalRange(
        start: DateTime(2026, 7, 1),
        end: DateTime(2027, 6, 30),
      );
      await tester.pumpAndSettle();
      final asked = repo.listQueries.length;

      await tester.tap(find.byTooltip('Tax Summary Filters'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Clear Fiscal End Date'));
      await tester.pumpAndSettle();

      expect(repo.listQueries.length, asked + 1);
      expect(repo.listQueries.last['fiscal_end'], isNull);
    });

    testWidgets(
      'with a range, the fiscal summary opens and rolls up the runs',
      (tester) async {
        final repo = await open(tester);
        final provider = tester
            .element(find.byType(TaxSummaryScreen))
            .read<TaxSummaryProvider>();
        await provider.setFiscalRange(
          start: DateTime(2026, 7, 1),
          end: DateTime(2027, 6, 30),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Fiscal Year Summary'));
        await tester.pumpAndSettle();

        expect(find.byType(TaxFiscalSummarySheet), findsOneWidget);
        expect(find.text('Fiscal Year Tax Summary'), findsOneWidget);
        expect(find.text('Jul 01, 2026 – Jun 30, 2027'), findsOneWidget);
        expect(find.text('৳70,500.00'), findsOneWidget);
        // The server lists one run of three; the sheet says so.
        expect(find.text('Payroll Runs (showing 1 of 3)'), findsOneWidget);
        expect(repo.fiscalRequests.single, (
          start: '2026-07-01',
          end: '2027-06-30',
        ));
      },
    );

    testWidgets('downloads follow the export permissions', (tester) async {
      await open(tester, denied: const {'export', 'excel_export'});

      await tester.tap(find.text('October 2026 Payroll'));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.download_rounded), findsNothing);
    });

    testWidgets('a run download offers summary and with-employees variants', (
      tester,
    ) async {
      final repo = await open(tester, denied: const {'excel_export'});

      await tester.tap(find.text('October 2026 Payroll'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.download_rounded));
      await tester.pumpAndSettle();

      expect(find.text('PDF — summary'), findsOneWidget);
      expect(find.text('PDF — with employees'), findsOneWidget);
      expect(find.text('Excel — summary'), findsNothing);

      await tester.tap(find.text('PDF — with employees'));
      await tester.pumpAndSettle();

      expect(
        repo.downloads.single.url,
        'run/2?company_id=7&f=pdf&employees=true',
      );
      await _settleToasts(tester);
    });
  });
}
