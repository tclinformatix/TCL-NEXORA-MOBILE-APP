import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/loan/loan_type_models.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/loanProviders/loan_type_details_provider.dart';
import 'package:nexora/providers/loanProviders/loan_type_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/loan/loan_type_details_screen.dart';
import 'package:nexora/screens/loan/loan_types_screen.dart';
import 'package:nexora/screens/loan/modals/loan_type_modals.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/loan_type_fixtures.dart';
import '../helpers/my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;

Widget _app({
  required FakeLoanTypeRepository repo,
  Set<String> denied = const {},
  required Widget home,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
      ChangeNotifierProvider<PermissionsProvider>.value(
        value: FakePermissionsProvider(denied: denied),
      ),
      ChangeNotifierProvider(create: (_) => LoanTypeProvider(repository: repo)),
      ChangeNotifierProvider(
        create: (_) => LoanTypeDetailsProvider(repository: repo),
      ),
    ],
    child: ToastificationWrapper(
      child: MaterialApp(navigatorKey: AppRoutes.navigatorKey, home: home),
    ),
  );
}

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(420, 4200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<FakeLoanTypeRepository> _openList(
  WidgetTester tester, {
  FakeLoanTypeRepository? repository,
  Set<String> denied = const {},
}) async {
  _tall(tester);
  final repo = repository ?? FakeLoanTypeRepository();
  await tester.pumpWidget(
    _app(repo: repo, denied: denied, home: const LoanTypesScreen()),
  );
  await tester.pumpAndSettle();
  return repo;
}

/// The details page is pushed over a blank page so that its back button and the
/// pop after a delete have somewhere to go.
Future<FakeLoanTypeRepository> _openDetails(
  WidgetTester tester, {
  FakeLoanTypeRepository? repository,
  Set<String> denied = const {},
}) async {
  _tall(tester);
  final repo = repository ?? FakeLoanTypeRepository();
  await tester.pumpWidget(
    _app(repo: repo, denied: denied, home: const SizedBox()),
  );
  AppRoutes.navigatorKey.currentState!.push(
    MaterialPageRoute<void>(
      builder: (_) => const LoanTypeDetailsScreen(loanTypeId: 5),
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

Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is CustomTextFormField && w.label == label,
  ),
  matching: find.byType(TextField),
);

Finder _submitButton() => find.descendant(
  of: find.byType(LoanTypeFormModal),
  matching: find.bySubtype<ElevatedButton>(),
);

Future<void> _pickType(WidgetTester tester, String from, String to) async {
  await tester.tap(find.text(from).last);
  await tester.pumpAndSettle();
  await tester.tap(find.text(to).last);
  await tester.pumpAndSettle();
}

final _menuButtons = find.byWidgetPredicate((w) => w is PopupMenuButton);

void main() {
  group('list', () {
    testWidgets('shows the company\'s types as cards', (tester) async {
      await _openList(tester);

      expect(find.text('Loan Types'), findsOneWidget);
      expect(find.text('Tanvir Constructions'), findsOneWidget);
      expect(find.text('Car Loan'), findsOneWidget);
      expect(find.text('Salary Loan'), findsOneWidget);
      expect(find.text('Old Loan'), findsOneWidget);
      expect(find.text('LOAN-CAR'), findsOneWidget);
      // Each cap reads by its own limit type.
      expect(
        find.textContaining('৳100,000.00', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.textContaining('200% of salary', findRichText: true),
        findsOneWidget,
      );
      // Car Loan and Old Loan both carry 5%.
      expect(
        find.textContaining('5% per year', findRichText: true),
        findsNWidgets(2),
      );
      expect(find.text('Inactive'), findsOneWidget);
      expect(find.text('Multiple Allowed'), findsOneWidget);
    });

    testWidgets('asks for the first company\'s list with no filters', (
      tester,
    ) async {
      final repo = await _openList(tester);

      final query = repo.listQueries.single;
      expect(query['company_id'], 7);
      expect(query['limit_type'], isNull);
      expect(query['page_size'], 20);
    });

    testWidgets('says so when there are none', (tester) async {
      await _openList(tester, repository: FakeLoanTypeRepository(types: []));

      expect(find.text('No Loan Types Found'), findsOneWidget);
    });

    testWidgets('without view permission nothing is asked for', (tester) async {
      final repo = await _openList(tester, denied: const {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(repo.listQueries, isEmpty);
    });

    testWidgets('the card menu only offers history, and not without audit', (
      tester,
    ) async {
      final repo = await _openList(tester);

      await tester.tap(_menuButtons.first);
      await tester.pumpAndSettle();
      expect(find.text('Edit'), findsNothing);
      await tester.tap(find.text('View History'));
      await tester.pumpAndSettle();
      expect(repo.historyRequests, [3]);
      expect(find.text('Loan Type History'), findsOneWidget);
    });

    testWidgets('has no menu without the audit permission', (tester) async {
      await _openList(tester, denied: const {'audit-view'});

      expect(_menuButtons, findsNothing);
    });

    testWidgets('no create permission means no create button', (tester) async {
      await _openList(tester, denied: const {'create', 'audit-view-model'});

      expect(find.byTooltip('Create Loan Type'), findsNothing);
    });

    testWidgets('create sends a fixed type with no percentage', (tester) async {
      final repo = await _openList(tester, denied: const {'audit-view-model'});

      await tester.tap(find.byTooltip('Create Loan Type'));
      await tester.pumpAndSettle();
      await tester.enterText(_field('Loan Name'), '  Bike Loan  ');
      await tester.enterText(_field('Maximum Loan Amount (৳)'), '75000');
      await tester.enterText(_field('Interest Rate (% per year)'), '7.5');
      await tester.enterText(_field('Max Repayment Period (months)'), '18');
      await tester.tap(_submitButton());
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.created.single, {
        'company': 7,
        'loan_name': 'Bike Loan',
        'max_loan_calculation_type': 'FIXED',
        'max_loan_amount': '75000.00',
        'max_loan_percentage': null,
        'interest_rate': '7.50',
        'interest_method': 'FLAT',
        'max_repayment_period_months': 18,
        'repayment_type': 'MONTHLY',
        'allow_multiple': false,
        'is_active': true,
        'description': '',
      });
      await _settleToasts(tester);
    });

    testWidgets('create sends a percentage type with no amount', (
      tester,
    ) async {
      final repo = await _openList(tester, denied: const {'audit-view-model'});

      await tester.tap(find.byTooltip('Create Loan Type'));
      await tester.pumpAndSettle();
      await _pickType(tester, 'Fixed Amount', 'Percentage of Salary');
      expect(_field('Maximum Loan (% of Salary)'), findsOneWidget);
      expect(_field('Maximum Loan Amount (৳)'), findsNothing);

      await tester.enterText(_field('Loan Name'), 'Advance Loan');
      await tester.enterText(_field('Maximum Loan (% of Salary)'), '200');
      await tester.tap(_submitButton());
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.created.single['max_loan_calculation_type'], 'PERCENTAGE');
      expect(repo.created.single['max_loan_percentage'], '200.00');
      expect(repo.created.single['max_loan_amount'], isNull);
      await _settleToasts(tester);
    });

    testWidgets('a refused create keeps the list as it was', (tester) async {
      final repo = FakeLoanTypeRepository()
        ..mutationError = loanTypeError('Loan name cannot be empty.');
      await _openList(
        tester,
        repository: repo,
        denied: const {'audit-view-model'},
      );
      final asked = repo.listQueries.length;

      await tester.tap(find.byTooltip('Create Loan Type'));
      await tester.pumpAndSettle();
      await tester.enterText(_field('Loan Name'), 'Bike Loan');
      await tester.enterText(_field('Maximum Loan Amount (৳)'), '1000');
      await tester.tap(_submitButton());
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.created, isEmpty);
      expect(repo.listQueries, hasLength(asked));
      await _settleToasts(tester);
    });
  });

  group('form', () {
    Future<List<Map<String, dynamic>?>> open(WidgetTester tester) async {
      _tall(tester);
      final results = <Map<String, dynamic>?>[];
      await tester.pumpWidget(
        ToastificationWrapper(
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () async {
                    results.add(
                      await showModalBottomSheet<Map<String, dynamic>>(
                        context: context,
                        useSafeArea: true,
                        isScrollControlled: true,
                        requestFocus: false,
                        builder: (_) => LoanTypeFormModal(
                          companies: loanTypeUtils().companies,
                          repaymentTypes: loanTypeUtils().repaymentTypes,
                          limitTypes: loanTypeUtils().limitTypes,
                          interestMethods: loanTypeUtils().interestMethods,
                          defaultCompanyId: 7,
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
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      return results;
    }

    testWidgets('starts on the model\'s own defaults', (tester) async {
      final results = await open(tester);

      await tester.enterText(_field('Loan Name'), 'Plain Loan');
      await tester.enterText(_field('Maximum Loan Amount (৳)'), '500');
      await tester.tap(_submitButton());
      await tester.pumpAndSettle();

      final payload = results.single!;
      expect(payload['max_loan_calculation_type'], 'FIXED');
      expect(payload['interest_rate'], '0.00');
      expect(payload['interest_method'], 'FLAT');
      expect(payload['max_repayment_period_months'], 12);
      expect(payload['repayment_type'], 'MONTHLY');
      expect(payload['allow_multiple'], isFalse);
      expect(payload['is_active'], isTrue);
    });

    testWidgets('a fixed type needs an amount above zero', (tester) async {
      final results = await open(tester);

      await tester.enterText(_field('Loan Name'), 'Plain Loan');
      await tester.enterText(_field('Maximum Loan Amount (৳)'), '0');
      await tester.tap(_submitButton());
      await tester.pump();

      expect(results, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('a name is required', (tester) async {
      final results = await open(tester);

      await tester.enterText(_field('Maximum Loan Amount (৳)'), '100');
      await tester.tap(_submitButton());
      await tester.pump();

      expect(results, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('an interest rate over 100 is refused', (tester) async {
      final results = await open(tester);

      await tester.enterText(_field('Loan Name'), 'Plain Loan');
      await tester.enterText(_field('Maximum Loan Amount (৳)'), '100');
      await tester.enterText(_field('Interest Rate (% per year)'), '101');
      await tester.tap(_submitButton());
      await tester.pump();

      expect(results, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('a repayment period of zero is refused', (tester) async {
      final results = await open(tester);

      await tester.enterText(_field('Loan Name'), 'Plain Loan');
      await tester.enterText(_field('Maximum Loan Amount (৳)'), '100');
      await tester.enterText(_field('Max Repayment Period (months)'), '0');
      await tester.tap(_submitButton());
      await tester.pump();

      expect(results, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('a percentage the column cannot hold is refused', (
      tester,
    ) async {
      final results = await open(tester);
      await _pickType(tester, 'Fixed Amount', 'Percentage of Salary');

      await tester.enterText(_field('Loan Name'), 'Advance Loan');
      await tester.enterText(_field('Maximum Loan (% of Salary)'), '1000');
      await tester.tap(_submitButton());
      await tester.pump();

      expect(results, isEmpty);
      await _settleToasts(tester);
    });
  });

  group('details', () {
    testWidgets('shows the specifications and information', (tester) async {
      final repo = await _openDetails(tester);

      expect(repo.detailRequests, [5]);
      expect(find.text('Loan Type Details'), findsOneWidget);
      expect(find.text('Loan Specifications'), findsOneWidget);
      expect(find.text('Repayment & Interest'), findsOneWidget);
      expect(find.text('Fixed Amount'), findsOneWidget);
      expect(find.text('৳100,000.00'), findsOneWidget);
      expect(find.text('5% per year'), findsOneWidget);
      expect(find.text('Flat Rate'), findsOneWidget);
      expect(find.text('24 months'), findsOneWidget);
      expect(find.text('Monthly Installments'), findsOneWidget);
      expect(find.text('One at a Time'), findsOneWidget);
      expect(find.text('Tanvir Constructions (TCL)'), findsOneWidget);
      expect(find.text('Vehicle purchase loan.'), findsOneWidget);
    });

    testWidgets('a percentage type reads as a share of salary', (tester) async {
      final repo = FakeLoanTypeRepository()
        ..detail = LoanTypeDetailModel.fromJson(
          loanTypeDetailJson(
            id: 5,
            limitType: 'PERCENTAGE',
            amount: null,
            percentage: '200.00',
            allowMultiple: true,
          ),
        );
      await _openDetails(tester, repository: repo);

      expect(find.text('200% of salary'), findsOneWidget);
      expect(find.text('Percentage of Salary'), findsOneWidget);
      expect(find.text('Multiple Allowed'), findsOneWidget);
    });

    testWidgets('a failed load shows the backend\'s message', (tester) async {
      final repo = FakeLoanTypeRepository()
        ..detailsError = loanTypeError('Not found', statusCode: 404);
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

    testWidgets('edit seeds the form and sends it without the company', (
      tester,
    ) async {
      final repo = await _openDetails(
        tester,
        denied: const {'delete', 'audit-view'},
      );

      await tester.tap(find.byTooltip('Edit Loan Type'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(_field('Maximum Loan Amount (৳)'))
            .controller!
            .text,
        '100000.00',
      );
      await tester.enterText(_field('Loan Name'), 'Auto Loan');
      await tester.tap(_submitButton());
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.updated.single.id, 5);
      final data = repo.updated.single.data;
      expect(data['loan_name'], 'Auto Loan');
      expect(data.containsKey('company'), isFalse);
      // The code is the server's; it is never sent.
      expect(data.containsKey('loan_code'), isFalse);
      expect(data['max_loan_amount'], '100000.00');
      expect(data['max_loan_percentage'], isNull);
      expect(repo.detailRequests, [5, 5]);
      await _settleToasts(tester);
    });

    testWidgets('switching to a percentage clears the amount', (tester) async {
      final repo = await _openDetails(
        tester,
        denied: const {'delete', 'audit-view'},
      );

      await tester.tap(find.byTooltip('Edit Loan Type'));
      await tester.pumpAndSettle();
      await _pickType(tester, 'Fixed Amount', 'Percentage of Salary');
      await tester.enterText(_field('Maximum Loan (% of Salary)'), '150');
      await tester.tap(_submitButton());
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      final data = repo.updated.single.data;
      expect(data['max_loan_calculation_type'], 'PERCENTAGE');
      expect(data['max_loan_percentage'], '150.00');
      expect(data['max_loan_amount'], isNull);
      await _settleToasts(tester);
    });

    testWidgets('delete asks first, then deletes and leaves the page', (
      tester,
    ) async {
      final repo = await _openDetails(
        tester,
        denied: const {'update', 'audit-view'},
      );

      await tester.tap(find.byTooltip('Delete Loan Type'));
      await tester.pumpAndSettle();
      expect(repo.deleted, isEmpty);
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete'),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.deleted, [5]);
      expect(find.byType(LoanTypeDetailsScreen), findsNothing);
      await _settleToasts(tester);
    });

    testWidgets('a type with loans cannot be deleted and the page stays', (
      tester,
    ) async {
      final repo = await _openDetails(
        tester,
        denied: const {'update', 'audit-view'},
      );
      repo.mutationError = loanTypeError(
        'Cannot delete a loan type that has loans recorded against it. Deactivate it instead.',
      );

      await tester.tap(find.byTooltip('Delete Loan Type'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete'),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.deleted, isEmpty);
      expect(find.byType(LoanTypeDetailsScreen), findsOneWidget);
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
      expect(find.text('Loan Type History'), findsOneWidget);
    });

    testWidgets('offers only the actions the user holds', (tester) async {
      await _openDetails(
        tester,
        denied: const {'update', 'delete', 'audit-view'},
      );

      expect(find.byType(FloatingActionButton), findsNothing);
    });
  });
}
