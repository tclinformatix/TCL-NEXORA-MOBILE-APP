import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/salary/salary_deduction_type_models.dart';
import 'package:nexora/models/salary/salary_type_common_models.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/providers/salaryProviders/salary_deduction_type_details_provider.dart';
import 'package:nexora/providers/salaryProviders/salary_deduction_type_provider.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/salary/modals/salary_deduction_type_modals.dart';
import 'package:nexora/screens/salary/salary_deduction_type_details_screen.dart';
import 'package:nexora/screens/salary/salary_deduction_types_screen.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;
import '../helpers/salary_type_fixtures.dart';

Widget _app({
  required FakeSalaryDeductionTypeRepository repo,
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
        create: (_) => SalaryDeductionTypeProvider(repository: repo),
      ),
      ChangeNotifierProvider(
        create: (_) => SalaryDeductionTypeDetailsProvider(repository: repo),
      ),
    ],
    child: ToastificationWrapper(
      child: MaterialApp(navigatorKey: AppRoutes.navigatorKey, home: home),
    ),
  );
}

Future<FakeSalaryDeductionTypeRepository> _openList(
  WidgetTester tester, {
  FakeSalaryDeductionTypeRepository? repository,
  Set<String> denied = const {},
}) async {
  tester.view.physicalSize = const Size(420, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final repo = repository ?? FakeSalaryDeductionTypeRepository();
  await tester.pumpWidget(
    _app(repo: repo, denied: denied, home: const SalaryDeductionTypesScreen()),
  );
  await tester.pumpAndSettle();
  return repo;
}

/// The details page is pushed over a blank page so that its back button and
/// the pop after a delete have somewhere to go.
Future<FakeSalaryDeductionTypeRepository> _openDetails(
  WidgetTester tester, {
  FakeSalaryDeductionTypeRepository? repository,
  Set<String> denied = const {},
  int id = 5,
}) async {
  tester.view.physicalSize = const Size(420, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final repo = repository ?? FakeSalaryDeductionTypeRepository();
  await tester.pumpWidget(
    _app(repo: repo, denied: denied, home: const SizedBox()),
  );
  AppRoutes.navigatorKey.currentState!.push(
    MaterialPageRoute<void>(
      builder: (_) => SalaryDeductionTypeDetailsScreen(deductionTypeId: id),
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
  of: find.byType(SalaryDeductionTypeFormModal),
  matching: find.bySubtype<ElevatedButton>(),
);

/// Opens [SalaryDeductionTypeFormModal] from a button and records what it pops.
Future<List<Map<String, dynamic>?>> _openForm(
  WidgetTester tester, {
  SalaryDeductionTypeDetailModel? initial,
}) async {
  tester.view.physicalSize = const Size(420, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final utils = deductionUtils();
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
                      builder: (_) => SalaryDeductionTypeFormModal(
                        companies: const [
                          SalaryTypeCompanyModel(id: 7, name: 'Tanvir'),
                        ],
                        calculationTypes: utils.calculationTypes,
                        categories: utils.categories,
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

SalaryDeductionTypeDetailModel _detail({
  String calculationType = 'PERCENTAGE',
  String amount = '10.00',
  String? maxAmount = '8000.00',
}) => SalaryDeductionTypeDetailModel.fromJson(
  deductionTypeDetailJson(
    id: 5,
    calculationType: calculationType,
    amount: amount,
    maxAmount: maxAmount,
  ),
);

void main() {
  group('list', () {
    testWidgets('shows the company\'s types as cards', (tester) async {
      await _openList(tester);

      expect(find.text('Salary Deduction Types'), findsOneWidget);
      expect(find.text('Provident Fund'), findsOneWidget);
      expect(find.text('Staff Loan'), findsOneWidget);
      expect(find.text('Income Tax'), findsOneWidget);
      expect(find.text('DEDUCTION-PF'), findsOneWidget);
      // The category shows as a chip, by its display label.
      expect(find.text('Statutory Deduction'), findsOneWidget);
      expect(find.text('Loan Repayment'), findsOneWidget);
      expect(find.text('Tax'), findsOneWidget);
      // A percentage type reads as a rate, a fixed one as taka, with its cap.
      expect(find.textContaining('10%', findRichText: true), findsWidgets);
      expect(
        find.textContaining('৳2,500.00', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.textContaining('৳8,000.00', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('Inactive'), findsOneWidget);
    });

    testWidgets('asks for the first company\'s list with no filters', (
      tester,
    ) async {
      final repo = await _openList(tester);

      final query = repo.listQueries.single;
      expect(query['company_id'], 7);
      expect(query['category'], isNull);
      expect(query['is_active'], isNull);
      expect(query['page_size'], 20);
    });

    testWidgets('says so when there are none', (tester) async {
      await _openList(
        tester,
        repository: FakeSalaryDeductionTypeRepository(types: []),
      );

      expect(find.text('No Salary Deduction Types Found'), findsOneWidget);
    });

    testWidgets('without view permission nothing is asked for', (tester) async {
      final repo = await _openList(tester, denied: const {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(repo.listQueries, isEmpty);
    });

    testWidgets('the card menu only offers the record\'s history', (
      tester,
    ) async {
      final repo = await _openList(tester);

      await tester.tap(_menuButtons.first);
      await tester.pumpAndSettle();
      expect(find.text('Edit'), findsNothing);
      expect(find.text('Delete'), findsNothing);

      await tester.tap(find.text('View History'));
      await tester.pumpAndSettle();

      expect(repo.historyRequests, [3]);
      expect(find.text('Salary Deduction Type History'), findsOneWidget);
    });

    testWidgets('has no menu without the audit permission', (tester) async {
      await _openList(tester, denied: const {'audit-view'});

      expect(_menuButtons, findsNothing);
    });

    testWidgets('create sends the typed type, an empty cap as null', (
      tester,
    ) async {
      // Only create is permitted among the FAB's actions, so it is a plain FAB.
      final repo = await _openList(tester, denied: const {'audit-view-model'});

      await tester.tap(find.byTooltip('Create Salary Deduction Type'));
      await tester.pumpAndSettle();
      expect(find.byType(SalaryDeductionTypeFormModal), findsOneWidget);

      await tester.enterText(_field('Deduction Name'), '  Mess Fooding  ');
      await tester.enterText(_field('Default Amount (৳)'), '1800');
      await tester.tap(_submitButton());
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.created.single, {
        'company': 7,
        'deduction_name': 'Mess Fooding',
        'category': 'STATUTORY',
        'calculation_type': 'FIXED',
        'default_amount': '1800.00',
        'max_deduction_amount': null,
        'is_mandatory': false,
        'is_active': true,
        'description': '',
      });
      expect(find.byType(SalaryDeductionTypeFormModal), findsNothing);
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
      expect(find.byType(SalaryDeductionTypeFormModal), findsOneWidget);
      await _settleToasts(tester);
    });

    testWidgets('a cap below a fixed default amount is refused', (
      tester,
    ) async {
      final results = await _openForm(tester);

      await tester.enterText(_field('Deduction Name'), 'Mess');
      await tester.enterText(_field('Default Amount (৳)'), '5000');
      await tester.enterText(_field('Maximum Deduction Cap (৳)'), '1000');
      await tester.tap(_submitButton());
      await tester.pump();
      expect(results, isEmpty);
      await _settleToasts(tester);

      await tester.enterText(_field('Maximum Deduction Cap (৳)'), '5000');
      await tester.tap(_submitButton());
      await tester.pumpAndSettle();
      expect(results.single?['max_deduction_amount'], '5000.00');
    });

    testWidgets('edit seeds the record, shows no company and omits it', (
      tester,
    ) async {
      final results = await _openForm(tester, initial: _detail());

      expect(find.text('Edit Salary Deduction Type'), findsOneWidget);
      expect(find.text('Provident Fund'), findsOneWidget);
      expect(find.text('8000.00'), findsOneWidget);
      expect(_field('Percentage of Gross Salary (%)'), findsOneWidget);

      await tester.tap(_submitButton());
      await tester.pumpAndSettle();

      expect(results.single, {
        'deduction_name': 'Provident Fund',
        'category': 'STATUTORY',
        'calculation_type': 'PERCENTAGE',
        'default_amount': '10.00',
        'max_deduction_amount': '8000.00',
        'is_mandatory': true,
        'is_active': true,
        'description': 'Retirement savings.',
      });
    });

    testWidgets('clearing the cap sends null so the backend removes it', (
      tester,
    ) async {
      final results = await _openForm(tester, initial: _detail());

      await tester.enterText(_field('Maximum Deduction Cap (৳)'), '');
      await tester.tap(_submitButton());
      await tester.pumpAndSettle();

      expect(results.single?.containsKey('max_deduction_amount'), isTrue);
      expect(results.single?['max_deduction_amount'], isNull);
    });

    testWidgets('a percentage of 100 is refused, and a cap does not bound it', (
      tester,
    ) async {
      final results = await _openForm(tester, initial: _detail());
      final amount = _field('Percentage of Gross Salary (%)');

      await tester.enterText(amount, '100');
      await tester.tap(_submitButton());
      await tester.pump();
      expect(results, isEmpty);
      await _settleToasts(tester);

      // 50 (a rate) is above the 8000 cap's number only if misread as taka.
      await tester.enterText(_field('Maximum Deduction Cap (৳)'), '20');
      await tester.enterText(amount, '50');
      await tester.tap(_submitButton());
      await tester.pumpAndSettle();
      expect(results.single?['default_amount'], '50.00');
      expect(results.single?['max_deduction_amount'], '20.00');
    });
  });

  group('details', () {
    testWidgets('shows the record\'s specifications and information', (
      tester,
    ) async {
      final repo = await _openDetails(tester);

      expect(repo.detailRequests, [5]);
      expect(find.text('Salary Deduction Type Details'), findsOneWidget);
      expect(find.text('Provident Fund'), findsWidgets);
      expect(find.text('Deduction Specifications'), findsOneWidget);
      expect(find.text('Statutory Deduction'), findsOneWidget);
      expect(find.text('Percentage of Gross Salary'), findsOneWidget);
      expect(find.text('10%'), findsOneWidget);
      expect(find.text('৳8,000.00'), findsOneWidget);
      expect(find.text('Tanvir Constructions (TCL)'), findsOneWidget);
      expect(find.text('Retirement savings.'), findsOneWidget);
    });

    testWidgets('a record with no cap shows a dash for it', (tester) async {
      final repo = FakeSalaryDeductionTypeRepository()
        ..detail = _detail(maxAmount: null);
      await _openDetails(tester, repository: repo);

      expect(find.text('Max Deduction Cap'), findsOneWidget);
      expect(find.text('৳8,000.00'), findsNothing);
    });

    testWidgets('a failed load shows the backend\'s message', (tester) async {
      final repo = FakeSalaryDeductionTypeRepository()
        ..detailsError = apiError('Not found', statusCode: 404);
      await _openDetails(tester, repository: repo);

      expect(find.text('Not found'), findsOneWidget);
    });

    testWidgets('without view permission the record is not requested', (
      tester,
    ) async {
      final repo = await _openDetails(tester, denied: const {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(repo.detailRequests, isEmpty);
    });

    testWidgets('has no actions when none is permitted', (tester) async {
      await _openDetails(
        tester,
        denied: const {'update', 'delete', 'audit-view'},
      );

      expect(find.text('Deduction Specifications'), findsOneWidget);
      expect(find.byType(FloatingActionButton), findsNothing);
    });

    testWidgets('offers edit, delete and history when all are permitted', (
      tester,
    ) async {
      await _openDetails(tester);

      await tester.tap(find.byType(FloatingActionButton).first);
      await tester.pumpAndSettle();

      expect(find.byTooltip('Edit Salary Deduction Type'), findsOneWidget);
      expect(find.byTooltip('Delete Salary Deduction Type'), findsOneWidget);
      expect(find.byTooltip('Audit History'), findsOneWidget);
    });

    testWidgets('edit sends the changed fields and reloads the record', (
      tester,
    ) async {
      final repo = await _openDetails(
        tester,
        denied: const {'delete', 'audit-view'},
      );

      await tester.tap(find.byTooltip('Edit Salary Deduction Type'));
      await tester.pumpAndSettle();
      await tester.enterText(_field('Deduction Name'), 'Provident');
      await tester.tap(_submitButton());
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.updated.single.id, 5);
      expect(repo.updated.single.data['deduction_name'], 'Provident');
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

      await tester.tap(find.byTooltip('Delete Salary Deduction Type'));
      await tester.pumpAndSettle();
      expect(find.text('Delete Salary Deduction Type'), findsOneWidget);
      expect(repo.deleted, isEmpty);

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete'),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.deleted, [5]);
      expect(find.byType(SalaryDeductionTypeDetailsScreen), findsNothing);
      await _settleToasts(tester);
    });

    testWidgets('a refused delete keeps the page', (tester) async {
      final repo = await _openDetails(
        tester,
        denied: const {'update', 'audit-view'},
      );
      repo.mutationError = apiError('Deduction type is in use.');

      await tester.tap(find.byTooltip('Delete Salary Deduction Type'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete'),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.deleted, isEmpty);
      expect(find.byType(SalaryDeductionTypeDetailsScreen), findsOneWidget);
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
      expect(find.text('Salary Deduction Type History'), findsOneWidget);
    });
  });
}
