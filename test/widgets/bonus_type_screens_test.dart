import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/providers/salaryProviders/bonus_type_details_provider.dart';
import 'package:nexora/providers/salaryProviders/bonus_type_provider.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/salary/bonus_type_details_screen.dart';
import 'package:nexora/screens/salary/bonus_types_screen.dart';
import 'package:nexora/screens/salary/modals/bonus_type_modals.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/bonus_fixtures.dart';
import '../helpers/my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;

Widget _app({
  required FakeBonusTypeRepository repo,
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
        create: (_) => BonusTypeProvider(repository: repo),
      ),
      ChangeNotifierProvider(
        create: (_) => BonusTypeDetailsProvider(repository: repo),
      ),
    ],
    child: ToastificationWrapper(
      child: MaterialApp(navigatorKey: AppRoutes.navigatorKey, home: home),
    ),
  );
}

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(420, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<FakeBonusTypeRepository> _openList(
  WidgetTester tester, {
  FakeBonusTypeRepository? repository,
  Set<String> denied = const {},
}) async {
  _tall(tester);
  final repo = repository ?? FakeBonusTypeRepository();
  await tester.pumpWidget(
    _app(repo: repo, denied: denied, home: const BonusTypesScreen()),
  );
  await tester.pumpAndSettle();
  return repo;
}

/// The details page is pushed over a blank page so that its back button and the
/// pop after a delete have somewhere to go.
Future<FakeBonusTypeRepository> _openDetails(
  WidgetTester tester, {
  FakeBonusTypeRepository? repository,
  Set<String> denied = const {},
}) async {
  _tall(tester);
  final repo = repository ?? FakeBonusTypeRepository();
  await tester.pumpWidget(
    _app(repo: repo, denied: denied, home: const SizedBox()),
  );
  AppRoutes.navigatorKey.currentState!.push(
    MaterialPageRoute<void>(
      builder: (_) => const BonusTypeDetailsScreen(bonusTypeId: 5),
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
  of: find.byType(BonusTypeFormModal),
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

      expect(find.text('Bonus Types'), findsOneWidget);
      expect(find.text('Tanvir Constructions'), findsOneWidget);
      expect(find.text('Eid Bonus'), findsOneWidget);
      expect(find.text('Annual Bonus'), findsOneWidget);
      expect(find.text('Performance Bonus'), findsOneWidget);
      expect(find.text('BONUS-EID'), findsOneWidget);
      // Each reads by its own calculation.
      expect(
        find.textContaining('৳5,000.00', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.textContaining('50% of salary', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.textContaining('Performance based', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('Recurring'), findsOneWidget);
      expect(find.text('Inactive'), findsOneWidget);
    });

    testWidgets('asks for the first company\'s list with no filters', (
      tester,
    ) async {
      final repo = await _openList(tester);

      final query = repo.listQueries.single;
      expect(query['company_id'], 7);
      expect(query['is_recurring'], isNull);
      expect(query['page_size'], 20);
    });

    testWidgets('says so when there are none', (tester) async {
      await _openList(tester, repository: FakeBonusTypeRepository(types: []));

      expect(find.text('No Bonus Types Found'), findsOneWidget);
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
      expect(find.text('Bonus Type History'), findsOneWidget);
    });

    testWidgets('has no menu without the audit permission', (tester) async {
      await _openList(tester, denied: const {'audit-view'});

      expect(_menuButtons, findsNothing);
    });

    testWidgets('create sends a fixed type with no percentage', (tester) async {
      final repo = await _openList(tester, denied: const {'audit-view-model'});

      await tester.tap(find.byTooltip('Create Bonus Type'));
      await tester.pumpAndSettle();
      await tester.enterText(_field('Bonus Name'), '  Puja Bonus  ');
      await tester.enterText(_field('Default Amount (৳)'), '2500');
      await tester.tap(_submitButton());
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.created.single, {
        'company': 7,
        'bonus_name': 'Puja Bonus',
        'calculation_type': 'FIXED',
        'default_amount': '2500.00',
        'percentage': null,
        'is_taxable': true,
        'is_recurring': false,
        'is_active': true,
        'description': '',
      });
      await _settleToasts(tester);
    });

    testWidgets('create sends a percentage type with no amount', (
      tester,
    ) async {
      final repo = await _openList(tester, denied: const {'audit-view-model'});

      await tester.tap(find.byTooltip('Create Bonus Type'));
      await tester.pumpAndSettle();
      await _pickType(tester, 'Fixed Amount', 'Percentage of Salary');
      expect(_field('Percentage of Salary (%)'), findsOneWidget);
      expect(_field('Default Amount (৳)'), findsNothing);

      await tester.enterText(_field('Bonus Name'), 'Annual Bonus');
      await tester.enterText(_field('Percentage of Salary (%)'), '100');
      await tester.tap(_submitButton());
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.created.single['calculation_type'], 'PERCENTAGE');
      expect(repo.created.single['percentage'], '100.00');
      expect(repo.created.single['default_amount'], isNull);
      await _settleToasts(tester);
    });
  });

  group('form', () {
    Future<List<Map<String, dynamic>?>> open(
      WidgetTester tester, {
      String? calc,
    }) async {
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
                        builder: (_) => BonusTypeFormModal(
                          companies: bonusTypeUtils().companies,
                          calculationTypes: bonusTypeUtils().calculationTypes,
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

    testWidgets('a fixed type needs an amount above zero', (tester) async {
      final results = await open(tester);

      await tester.enterText(_field('Bonus Name'), 'Puja Bonus');
      await tester.enterText(_field('Default Amount (৳)'), '0');
      await tester.tap(_submitButton());
      await tester.pump();

      expect(results, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('a name under three characters is refused', (tester) async {
      final results = await open(tester);

      await tester.enterText(_field('Bonus Name'), 'Ab');
      await tester.enterText(_field('Default Amount (৳)'), '10');
      await tester.tap(_submitButton());
      await tester.pump();

      expect(results, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('a performance type\'s baseline is optional', (tester) async {
      final results = await open(tester);
      await _pickType(tester, 'Fixed Amount', 'Performance Based');

      await tester.enterText(_field('Bonus Name'), 'Performance Bonus');
      await tester.tap(_submitButton());
      await tester.pumpAndSettle();

      expect(results.single?['calculation_type'], 'PERFORMANCE');
      expect(results.single?['default_amount'], isNull);
      expect(results.single?['percentage'], isNull);
    });
  });

  group('details', () {
    testWidgets('shows the specifications and information', (tester) async {
      final repo = await _openDetails(tester);

      expect(repo.detailRequests, [5]);
      expect(find.text('Bonus Type Details'), findsOneWidget);
      expect(find.text('Bonus Type Specifications'), findsOneWidget);
      expect(find.text('Fixed Amount'), findsOneWidget);
      expect(find.text('৳5,000.00'), findsOneWidget);
      expect(find.text('Tanvir Constructions (TCL)'), findsOneWidget);
      expect(find.text('Festival bonus.'), findsOneWidget);
    });

    testWidgets('a failed load shows the backend\'s message', (tester) async {
      final repo = FakeBonusTypeRepository()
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

    testWidgets('edit sends the changed fields without the company', (
      tester,
    ) async {
      final repo = await _openDetails(
        tester,
        denied: const {'delete', 'audit-view'},
      );

      await tester.tap(find.byTooltip('Edit Bonus Type'));
      await tester.pumpAndSettle();
      await tester.enterText(_field('Bonus Name'), 'Eid Festival Bonus');
      await tester.tap(_submitButton());
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.updated.single.id, 5);
      expect(repo.updated.single.data['bonus_name'], 'Eid Festival Bonus');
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

      await tester.tap(find.byTooltip('Delete Bonus Type'));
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
      expect(find.byType(BonusTypeDetailsScreen), findsNothing);
      await _settleToasts(tester);
    });

    testWidgets('a type used by records cannot be deleted and the page stays', (
      tester,
    ) async {
      final repo = await _openDetails(
        tester,
        denied: const {'update', 'audit-view'},
      );
      repo.mutationError = apiError(
        'Cannot delete a bonus type that is used in bonus records. Deactivate it instead.',
      );

      await tester.tap(find.byTooltip('Delete Bonus Type'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete'),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.deleted, isEmpty);
      expect(find.byType(BonusTypeDetailsScreen), findsOneWidget);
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
      expect(find.text('Bonus Type History'), findsOneWidget);
    });
  });
}
