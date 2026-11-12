import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/payroll/payroll_disbursement_models.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/payrollProviders/payroll_disbursement_details_provider.dart';
import 'package:nexora/providers/payrollProviders/payroll_disbursement_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/payrollRepositories/payroll_disbursement_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/screens/payroll/modals/payroll_disbursement_pay_modal.dart';
import 'package:nexora/screens/payroll/payroll_disbursement_details_screen.dart';
import 'package:nexora/screens/payroll/payroll_disbursement_screen.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:nexora/widgets/general/pagination_navigation_widget.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:toastification/toastification.dart';

import '../helpers/my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;
import '../helpers/payroll_disbursement_fixtures.dart';

/// The toast manager is global: let any toast a test raised expire.
Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

Widget _app({
  required Widget home,
  required FakePayrollDisbursementRepository repo,
  Set<String> denied = const {},
  List<SingleChildWidget> providers = const [],
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
      ChangeNotifierProvider<PermissionsProvider>.value(
        value: FakePermissionsProvider(denied: denied),
      ),
      Provider<PayrollDisbursementRepository>.value(value: repo),
      ChangeNotifierProvider(
        create: (_) => PayrollDisbursementProvider(repository: repo),
      ),
      ChangeNotifierProvider(
        create: (_) => PayrollDisbursementDetailsProvider(repository: repo),
      ),
      ...providers,
    ],
    child: ToastificationWrapper(
      child: MaterialApp(
        navigatorKey: AppRoutes.navigatorKey,
        home: home,
        routes: {
          // Opening a letter leaves the run page; the letter's own page has its
          // own tests (bank_advice_screens_test.dart).
          AppRoutes.bankAdviceDetails: (context) => Scaffold(
            body: Text('Letter ${ModalRoute.of(context)?.settings.arguments}'),
          ),
        },
      ),
    ),
  );
}

/// A phone-width window, tall enough for a whole form. The test font is far
/// wider than the real one, so rows that fit on a phone overflow here; nothing
/// else is excused.
void _tallPhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(420, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().contains('overflowed')) return;
    original?.call(details);
  };
  addTearDown(() => FlutterError.onError = original);
}

/// The text field of the [CustomTextFormField] with this label.
Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is CustomTextFormField && w.label == label,
  ),
  matching: find.byType(TextField),
);

Future<void> _openRunPage(
  WidgetTester tester,
  FakePayrollDisbursementRepository repo, {
  Set<String> denied = const {},
}) async {
  _tallPhone(tester);
  await tester.pumpWidget(
    _app(
      repo: repo,
      denied: denied,
      home: const PayrollDisbursementDetailsScreen(runId: 11),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _openTab(WidgetTester tester, String label) async {
  final tab = find
      .descendant(of: find.byType(TabBar), matching: find.textContaining(label))
      .first;
  // A scrollable TabBar's later labels sit off-screen in the test font:
  // swipe the bar (not ensureVisible, which would also scroll the page's
  // collapsing header) until the label is under the finger.
  for (var i = 0; i < 6; i++) {
    final x = tester.getCenter(tab).dx;
    if (x > 30 && x < 390) break;
    await tester.drag(find.byType(TabBar), Offset(x > 390 ? -250 : 250, 0));
    await tester.pumpAndSettle();
  }
  await tester.tap(tab);
  await tester.pumpAndSettle();
}

void main() {
  group('the queue', () {
    testWidgets('lists the runs that still have somebody to pay', (
      tester,
    ) async {
      _tallPhone(tester);
      await tester.pumpWidget(
        _app(
          repo: FakePayrollDisbursementRepository(),
          home: const PayrollDisbursementScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Payroll Disbursement'), findsWidgets);
      expect(find.text('May 2026 Payroll'), findsOneWidget);
      expect(find.text('April 2026 Payroll'), findsOneWidget);
      expect(find.text('Still to pay'), findsNWidgets(2));
    });

    testWidgets('the KPI tiles are a sheet behind the overview icon', (
      tester,
    ) async {
      _tallPhone(tester);
      await tester.pumpWidget(
        _app(
          repo: FakePayrollDisbursementRepository(),
          home: const PayrollDisbursementScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Not on the page itself.
      expect(find.text('Awaiting Posting'), findsNothing);

      await tester.tap(find.byTooltip('Disbursement overview'));
      await tester.pumpAndSettle();

      expect(find.text('Ready to Pay'), findsOneWidget);
      expect(find.text('35 salaries across 2 run(s)'), findsOneWidget);
      expect(find.text('Part-paid'), findsOneWidget);
      expect(find.text('On Hold'), findsOneWidget);
      expect(find.text('Paid So Far'), findsOneWidget);
      expect(find.text('Awaiting Posting'), findsOneWidget);
      expect(find.text('350,000.00'), findsOneWidget);
    });

    testWidgets('the hold register is a sheet of its own', (tester) async {
      _tallPhone(tester);
      final repo = FakePayrollDisbursementRepository(
        holds: [PayrollSalaryHold.fromJson(salaryHoldJson(1, 'E001'))],
      );
      await tester.pumpWidget(
        _app(repo: repo, home: const PayrollDisbursementScreen()),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Salary hold register'));
      await tester.pumpAndSettle();

      expect(find.text('Salary Hold Register'), findsOneWidget);
      expect(find.text('E001'), findsOneWidget);
      expect(find.text('Form missing'), findsOneWidget);
      expect(find.text('Release Holds'), findsNothing); // a FAB tooltip
      expect(find.byTooltip('Release Holds'), findsOneWidget);
    });

    testWidgets('without the view permission there is only the notice', (
      tester,
    ) async {
      _tallPhone(tester);
      await tester.pumpWidget(
        _app(
          repo: FakePayrollDisbursementRepository(),
          denied: {'view'},
          home: const PayrollDisbursementScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(find.text('May 2026 Payroll'), findsNothing);
    });
  });

  group('a run', () {
    testWidgets(
      'opens on an overview of everything the web shows above its tabs',
      (tester) async {
        final repo = FakePayrollDisbursementRepository();
        await _openRunPage(tester, repo);

        for (final tab in [
          'Overview',
          'To Pay',
          'On Hold',
          'Paid',
          'Payments',
          'Bank Advices',
          'Vouchers',
        ]) {
          expect(
            find.descendant(
              of: find.byType(TabBar),
              matching: find.textContaining(tab),
            ),
            findsWidgets,
            reason: tab,
          );
        }
        expect(find.text('Payroll Run'), findsWidgets);
        expect(
          find.text('May 2026 (01 May 2026 – 31 May 2026)'),
          findsOneWidget,
        );
        expect(find.text('Net Payroll'), findsOneWidget);
        expect(find.text('250,000.00'), findsWidgets);
        expect(find.text('Ready to Pay'), findsOneWidget);
      },
    );

    testWidgets('the app bar link to the payroll run is a placeholder', (
      tester,
    ) async {
      await _openRunPage(tester, FakePayrollDisbursementRepository());

      await tester.tap(find.byTooltip('Payroll Run'));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(
        find.text('The payroll run is not available in the app yet.'),
        findsOneWidget,
      );
      await _settleToasts(tester);
    });

    testWidgets('To Pay lists who is owed, a page at a time', (tester) async {
      final repo = FakePayrollDisbursementRepository();
      await _openRunPage(tester, repo);

      await _openTab(tester, 'To Pay');

      expect(find.text('Person 1'), findsOneWidget);
      expect(find.text('E001'), findsOneWidget);
      expect(repo.recordRequests.last['state'], PayrollRecordState.payable);
      expect(repo.recordRequests.last['page'], 1);
      expect(find.byType(PaginationNavigationWidget), findsOneWidget);
    });

    testWidgets('Paid totals what was disbursed to the people on the page', (
      tester,
    ) async {
      PayrollDisbursementRecord paid(String id, String net) =>
          PayrollDisbursementRecord.fromJson(
            disbursementRecordJson(
              id,
              name: 'Paid $id',
              net: net,
              isPaid: true,
            ),
          );
      final repo = FakePayrollDisbursementRepository(
        records: [
          paid('E001', '10000.00'),
          paid('E002', '2500.50'),
          paid('E003', '100.25'),
          // Owed money is not disbursed money: never in the total.
          PayrollDisbursementRecord.fromJson(
            disbursementRecordJson('E004', name: 'Still owed'),
          ),
        ],
      );
      await _openRunPage(tester, repo);

      await _openTab(tester, 'Paid');

      expect(find.text('Disbursed Amount'), findsOneWidget);
      expect(find.text('Total of the 3 paid on this page'), findsOneWidget);
      expect(find.text('12,600.75'), findsOneWidget);
    });

    testWidgets(
      'a long press starts the selection; the bulk bar holds or pays',
      (tester) async {
        final repo = FakePayrollDisbursementRepository(people: 3);
        await _openRunPage(tester, repo);
        await _openTab(tester, 'To Pay');

        await tester.longPress(find.text('Person 1'));
        await tester.pumpAndSettle();

        expect(find.text('1 selected'), findsOneWidget);
        expect(find.text('Hold (1)'), findsOneWidget);
        expect(find.text('Disburse (1)'), findsOneWidget);
        expect(find.text('Select All'), findsOneWidget);

        await tester.tap(find.text('Select All'));
        await tester.pumpAndSettle();
        expect(find.text('3 selected'), findsOneWidget);
        expect(find.text('Hold (3)'), findsOneWidget);

        // Select All again clears the ticks and leaves the mode on. (The
        // Cancel button is pushed off a 420px screen by the wide test font.)
        await tester.tap(find.text('Deselect All'));
        await tester.pumpAndSettle();
        expect(find.text('0 selected'), findsOneWidget);
        expect(find.text('Hold (0)'), findsOneWidget);
      },
    );

    testWidgets('holding asks why, then holds the ticked salaries', (
      tester,
    ) async {
      final repo = FakePayrollDisbursementRepository(people: 3);
      await _openRunPage(tester, repo);
      await _openTab(tester, 'To Pay');
      await tester.longPress(find.text('Person 1'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Hold (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Hold Salary'), findsOneWidget);

      // Nothing can be held without a reason.
      final submit = find.widgetWithText(ElevatedButton, 'Hold 1 salary');
      expect(tester.widget<ElevatedButton>(submit).onPressed, isNull);

      await tester.enterText(_field('Reason'), 'Clearance form missing');
      await tester.pump();
      await tester.tap(submit);
      await tester.pumpAndSettle();
      await _settleToasts(tester);

      expect(repo.holdRequests.single['employee_ids'], ['E001']);
      expect(repo.holdRequests.single['reason'], 'Clearance form missing');
      expect(repo.holdRequests.single['category'], 'CLEARANCE_PENDING');
    });

    testWidgets('the filter icon opens who-is-owed filters in a bottom sheet', (
      tester,
    ) async {
      final repo = FakePayrollDisbursementRepository();
      await _openRunPage(tester, repo);
      await _openTab(tester, 'To Pay');

      await tester.tap(find.byTooltip('Who is owed filters'));
      await tester.pumpAndSettle();

      expect(find.text('Who is owed', findRichText: true), findsWidgets);
      expect(find.text('Location', findRichText: true), findsWidgets);
      expect(find.text('Reset Filters'), findsOneWidget);
    });

    testWidgets('nobody left to pay says so', (tester) async {
      final repo = FakePayrollDisbursementRepository(people: 0);
      await _openRunPage(tester, repo);
      await _openTab(tester, 'To Pay');

      expect(find.text('Nothing to Pay'), findsOneWidget);
      expect(find.text('Nobody is left to pay.'), findsOneWidget);
    });

    testWidgets('without the pay and hold permissions the list is read-only', (
      tester,
    ) async {
      final repo = FakePayrollDisbursementRepository(people: 3);
      await _openRunPage(tester, repo, denied: {'mark-as-pay', 'hold'});
      await _openTab(tester, 'To Pay');

      expect(find.text('Person 1'), findsOneWidget);
      await tester.longPress(find.text('Person 1'));
      await tester.pumpAndSettle();
      expect(find.textContaining('selected'), findsNothing);
      expect(find.byType(FloatingActionButton), findsNothing);
    });

    testWidgets('the On Hold tab releases holds with a note', (tester) async {
      final repo = FakePayrollDisbursementRepository(
        holds: [
          PayrollSalaryHold.fromJson(salaryHoldJson(1, 'E001')),
          PayrollSalaryHold.fromJson(
            salaryHoldJson(2, 'E002', status: 'RELEASED'),
          ),
        ],
      );
      await _openRunPage(tester, repo);
      await _openTab(tester, 'On Hold');

      expect(find.text('Form received'), findsOneWidget); // the released one

      await tester.tap(find.byTooltip('Release Holds'));
      await tester.pumpAndSettle();
      expect(find.text('0 selected'), findsOneWidget);

      await tester.tap(find.text('Select All'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Release Selected (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Release Salary Hold'), findsOneWidget);

      // The note is required.
      await tester.tap(find.widgetWithText(ElevatedButton, 'Release'));
      await tester.pumpAndSettle();
      expect(repo.releaseRequests, isEmpty);
      expect(
        find.text('A note is required to release a salary hold'),
        findsOneWidget,
      );

      await tester.enterText(_field('Release note'), 'Form received today');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Release'));
      await tester.pumpAndSettle();
      await _settleToasts(tester);

      expect(repo.releaseRequests.single, {
        'hold_ids': [1],
        'note': 'Form received today',
      });
    });

    testWidgets('Vouchers shows the accrual the run was booked with', (
      tester,
    ) async {
      await _openRunPage(tester, FakePayrollDisbursementRepository());
      await _openTab(tester, 'Vouchers');

      expect(find.text('Linked Documents'), findsOneWidget);
      expect(find.text('Ledger Vouchers'), findsOneWidget);
      expect(find.text('Salary accrual'), findsOneWidget);
      // The number appears in the chain and again in the ledger list.
      expect(
        find.textContaining('JV-0001', findRichText: true),
        findsNWidgets(2),
      );
      expect(
        find.textContaining('Nothing has been paid yet', findRichText: true),
        findsOneWidget,
      );
    });

    testWidgets('Vouchers explains what posts when, for a run with none', (
      tester,
    ) async {
      final repo = FakePayrollDisbursementRepository();
      final json = <String, dynamic>{
        ...disbursementRunJson(detail: true),
        'vouchers': <String, dynamic>{
          'accrual': null,
          'disbursements': <Map<String, dynamic>>[],
          'total_posted': '0.00',
        },
      };
      repo.run = PayrollDisbursementRun.fromJson(json);
      await _openRunPage(tester, repo);
      await _openTab(tester, 'Vouchers');

      expect(find.text('Linked Documents'), findsOneWidget);
      expect(find.text('Not raised'), findsOneWidget);
      expect(find.text('Ledger Vouchers'), findsOneWidget);
      expect(
        find.textContaining('Nothing has reached the ledger yet'),
        findsOneWidget,
      );
    });

    testWidgets(
      'Bank Advices pays an issued letter, and opens one on its own page',
      (tester) async {
        final repo = FakePayrollDisbursementRepository(
          people: 3,
          advices: [PayrollBankAdvice.fromJson(bankAdviceJson())],
        );
        await _openRunPage(tester, repo);
        await _openTab(tester, 'Bank Advices');

        expect(find.text('ADV/2026/0001'), findsOneWidget);

        await tester.tap(find.text('ADV/2026/0001'));
        await tester.pumpAndSettle();
        // The letter's page, handed the letter's id.
        expect(find.textContaining('Letter '), findsOneWidget);
        AppRoutes.navigatorKey.currentState!.pop();
        await tester.pumpAndSettle();

        await tester.tap(find.text('Disburse ADV/2026/0001'));
        await tester.pumpAndSettle();
        // The pay form opens on the letter: its lines are the batch.
        expect(find.text('Disburse Payroll'), findsOneWidget);
        expect(find.text('Bank Advice', findRichText: true), findsWidgets);
        expect(find.textContaining('ADV/2026/0001'), findsWidgets);
      },
    );
  });

  group('the pay form', () {
    Future<
      ({
        FakePayrollDisbursementRepository repo,
        PayrollDisbursementDetailsProvider provider,
      })
    >
    open(WidgetTester tester, {int people = 3}) async {
      _tallPhone(tester);
      final repo = FakePayrollDisbursementRepository(people: people);
      final provider = PayrollDisbursementDetailsProvider(
        repository: repo,
        permissions: PayrollDisbursementPermissions()
          ..view = true
          ..markAsPay = true
          ..hold = true,
      );
      provider.startRun(11);
      await provider.fetchRun(11);
      await provider.fetchToPay();

      await tester.pumpWidget(
        _app(
          repo: repo,
          providers: [
            ChangeNotifierProvider<PayrollDisbursementDetailsProvider>.value(
              value: provider,
            ),
          ],
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    useSafeArea: true,
                    isScrollControlled: true,
                    builder: (_) => PayrollDisbursementPayModal(
                      companyId: 7,
                      roster: repo.records,
                    ),
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      return (repo: repo, provider: provider);
    }

    testWidgets('walks employees, amounts, payment, exceptions and review', (
      tester,
    ) async {
      final (:repo, provider: _) = await open(tester);

      expect(find.text('Disburse Payroll'), findsOneWidget);
      expect(find.text('3 selected · 30,000.00'), findsOneWidget);
      for (final step in [
        'Employees',
        'Amounts',
        'Payment',
        'Exceptions',
        'Review',
      ]) {
        expect(find.widgetWithText(ChoiceChip, step), findsOneWidget);
      }

      await tester.tap(find.text('Continue')); // → Amounts
      await tester.pumpAndSettle();
      expect(_field('Pay now'), findsNWidgets(3));

      await tester.tap(find.text('Continue')); // → Payment
      await tester.pumpAndSettle();
      expect(_field('Payment Date'), findsOneWidget);
      expect(find.text('Bank Transfer'), findsOneWidget);

      await tester.tap(find.text('Continue')); // → Exceptions
      await tester.pumpAndSettle();
      expect(find.text('No exceptions.'), findsOneWidget);

      await tester.tap(find.text('Continue')); // → Review
      await tester.pumpAndSettle();
      expect(find.text('BY METHOD'), findsOneWidget);
      expect(find.text('Disburse 30,000.00'), findsOneWidget);

      await tester.tap(find.text('Disburse 30,000.00'));
      await tester.pumpAndSettle();
      await _settleToasts(tester);

      final request = repo.disburseRequests.single;
      expect(request['employee_ids'], ['E001', 'E002', 'E003']);
      expect(request.containsKey('amounts'), isFalse);
      expect((request['disbursement'] as Map)['method'], 'BANK');
      // Accepted: the form has closed.
      expect(find.text('Disburse Payroll'), findsNothing);
    });

    testWidgets('a typed amount pays only part of what is owed', (
      tester,
    ) async {
      final (:repo, provider: _) = await open(tester);

      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      await tester.enterText(_field('Pay now').first, '2500');
      await tester.pump();
      expect(find.text('Left 7,500.00'), findsOneWidget);

      for (var i = 0; i < 3; i++) {
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();
      }
      expect(find.textContaining('paid only part'), findsOneWidget);
      expect(find.text('Disburse 22,500.00'), findsOneWidget);

      await tester.tap(find.text('Disburse 22,500.00'));
      await tester.pumpAndSettle();
      await _settleToasts(tester);

      expect(repo.disburseRequests.single['amounts'], {'E001': '2500.00'});
    });

    testWidgets('an amount over what is owed stops the form on that step', (
      tester,
    ) async {
      final (:repo, provider: _) = await open(tester);

      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      await tester.enterText(_field('Pay now').first, '99999');
      await tester.pump();

      expect(find.text('Only 10,000.00 is owed'), findsOneWidget);
      final next = find.widgetWithText(ElevatedButton, 'Continue');
      expect(tester.widget<ElevatedButton>(next).onPressed, isNull);
      expect(repo.disburseRequests, isEmpty);
    });

    testWidgets('a cheque batch cannot be sent without a cheque book', (
      tester,
    ) async {
      await open(tester);
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(ChoiceChip, 'Cheque'));
      await tester.pumpAndSettle();
      expect(find.text('Cheque Scope'), findsOneWidget);
      expect(find.textContaining('Choose a cheque book'), findsOneWidget);

      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      expect(find.textContaining('a cheque book is needed'), findsWidgets);
      final disburse = find.widgetWithText(
        ElevatedButton,
        'Disburse 30,000.00',
      );
      expect(tester.widget<ElevatedButton>(disburse).onPressed, isNull);
    });

    testWidgets('a refusal keeps the form open with everything typed', (
      tester,
    ) async {
      final (:repo, provider: _) = await open(tester);
      repo.writeFailure = ApiException(
        statusCode: 400,
        message: 'No payable account is set up.',
      );

      for (var i = 0; i < 4; i++) {
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Disburse 30,000.00'));
      await tester.pumpAndSettle();
      await tester.pump();

      expect(find.text('Disburse Payroll'), findsOneWidget);
      expect(repo.disburseRequests, isEmpty);
      expect(find.text('Disburse 30,000.00'), findsOneWidget);
      await _settleToasts(tester);
    });
  });
}
