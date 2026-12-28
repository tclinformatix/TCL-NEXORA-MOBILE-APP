import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/providers/salaryAdvanceProviders/emergency_advance_payouts_provider.dart';
import 'package:nexora/repositories/payrollRepositories/payroll_disbursement_repository.dart';
import 'package:nexora/repositories/salaryAdvanceRepositories/emergency_advance_payout_repository.dart';
import 'package:nexora/repositories/salaryAdvanceRepositories/salary_advance_management_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/payroll/modals/payroll_locked_batch_pay_modal.dart';
import 'package:nexora/screens/salaryAdvance/emergency_advance_payouts_screen.dart';
import 'package:nexora/screens/salaryAdvance/modals/emergency_advance_bulk_raise_modal.dart';
import 'package:nexora/screens/salaryAdvance/modals/salary_advance_disburse_modal.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/fake_emergency_advance_repository.dart';
import '../helpers/my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;
import '../helpers/payroll_disbursement_fixtures.dart'
    show FakePayrollDisbursementRepository;

const _niloy = 'Syed Saurav Anwar Niloy';
const _shanto = 'Ahsanul Shanto';

/// Two requests of different employees on [scenario]'s step, as list rows and
/// as the live records a bulk action re-reads.
FakeEmergencyAdvanceRepository _repository(
  EmergencyScenario scenario, {
  int secondRun = 312,
  String secondAmount = '10000.00',
}) {
  return FakeEmergencyAdvanceRepository()
    ..rows = [
      emergencyListRowJson(id: 8, scenario: scenario),
      {
        ...emergencyListRowJson(
          id: 9,
          scenario: scenario,
          amount: secondAmount,
        ),
        'employee_id': 'TCL10002',
        'employee_name': _shanto,
        'payroll': {
          'run_id': secondRun,
          'run_name': 'Site November 2026',
          'status': 'APPROVED',
          'is_paid': false,
        },
      },
    ]
    ..bulkRecords = [
      emergencyBulkRecordJson(id: 8, scenario: scenario),
      emergencyBulkRecordJson(
        id: 9,
        scenario: scenario,
        amount: secondAmount,
        employeeId: 'TCL10002',
        name: _shanto,
        runId: secondRun,
      ),
    ];
}

Future<FakeAdvanceActionsRepository> _open(
  WidgetTester tester,
  FakeEmergencyAdvanceRepository repo, {
  String? step,
  Set<String> denied = const {},
}) async {
  tester.view.physicalSize = const Size(420, 2400) * 2.875;
  tester.view.devicePixelRatio = 2.875;
  addTearDown(tester.view.reset);
  // The test font is far wider than the real one: ignore overflow only.
  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().contains('overflowed')) return;
    original?.call(details);
  };
  addTearDown(() => FlutterError.onError = original);

  final advances = FakeAdvanceActionsRepository();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<EmergencyAdvancePayoutRepository>.value(value: repo),
        Provider<PayrollDisbursementRepository>.value(
          value: FakePayrollDisbursementRepository(),
        ),
        Provider<SalaryAdvanceManagementRepository>.value(value: advances),
        ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
        ChangeNotifierProvider<PermissionsProvider>.value(
          value: FakePermissionsProvider(denied: denied),
        ),
        ChangeNotifierProvider(
          create: (_) => EmergencyAdvancePayoutsProvider(repository: repo),
        ),
      ],
      child: ToastificationWrapper(
        child: MaterialApp(
          navigatorKey: AppRoutes.navigatorKey,
          routes: {
            AppRoutes.emergencyAdvancePayoutDetails: (_) =>
                const Scaffold(body: Text('details page')),
          },
          home: EmergencyAdvancePayoutsScreen(
            args: step == null
                ? null
                : EmergencyAdvancePayoutsArgs(companyId: 1, nextAction: step),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return advances;
}

/// Lets a sheet open and a toast show without waiting for the toast to close.
Future<void> _pumpBriefly(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

/// Ticks both rows and takes the step.
Future<void> _resolveBoth(
  WidgetTester tester,
  String verb, {
  required String entry,
}) async {
  await tester.tap(find.byTooltip(entry));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Select All'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('$verb Selected (2)'));
  await tester.pumpAndSettle();
}

Finder _fields(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is CustomTextFormField && w.label == label,
  ),
  matching: find.byType(TextField),
);

String _textOf(WidgetTester tester, Finder field) =>
    tester.widget<TextField>(field).controller!.text;

void main() {
  group('choosing rows', () {
    testWidgets('nothing is offered without a next step filter', (
      tester,
    ) async {
      await _open(tester, _repository(EmergencyScenario.payable));

      expect(find.byIcon(Icons.checklist_rounded), findsNothing);
      await tester.longPress(find.textContaining(_shanto));
      await tester.pumpAndSettle();
      expect(find.text('0 Selected'), findsNothing);
      expect(find.text('1 Selected'), findsNothing);
    });

    for (final (denied, step) in [
      ('resolve', 'PAY_FROM_PAYROLL'),
      ('mark-as-pay', 'PAY_FROM_PAYROLL'),
      ('create', 'START_ADVANCE'),
      ('disburse', 'DISBURSE_ADVANCE'),
    ]) {
      testWidgets('no $denied permission, no bulk $step', (tester) async {
        await _open(
          tester,
          _repository(EmergencyScenario.payable),
          step: step,
          denied: {denied},
        );

        expect(find.byIcon(Icons.checklist_rounded), findsNothing);
      });
    }

    testWidgets('a long press selects, and a tap ticks instead of opening', (
      tester,
    ) async {
      await _open(
        tester,
        _repository(EmergencyScenario.payable),
        step: 'PAY_FROM_PAYROLL',
      );

      await tester.longPress(find.textContaining(_shanto));
      await tester.pumpAndSettle();
      // The app bar title and the selection bar.
      expect(find.text('1 Selected'), findsWidgets);
      expect(find.text('Pay Selected (1)'), findsOneWidget);

      await tester.tap(find.textContaining(_niloy));
      await tester.pumpAndSettle();
      expect(find.text('Pay Selected (2)'), findsOneWidget);
      expect(find.text('details page'), findsNothing);
    });

    testWidgets('requests in two payroll runs cannot be paid together', (
      tester,
    ) async {
      await _open(
        tester,
        _repository(EmergencyScenario.payable, secondRun: 400),
        step: 'PAY_FROM_PAYROLL',
      );

      await tester.tap(find.byTooltip('Select to Pay'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Select All'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('These are in 2 payroll runs.'),
        findsOneWidget,
      );
      final button = tester.widget<ElevatedButton>(
        find.ancestor(
          of: find.text('Pay Selected (2)'),
          matching: find.bySubtype<ElevatedButton>(),
        ),
      );
      expect(button.onPressed, isNull);
    });

    testWidgets('a request that moved on is left out, and said so', (
      tester,
    ) async {
      final repo = _repository(EmergencyScenario.needsAdvance);
      repo.bulkRecords = [repo.bulkRecords.first];
      await _open(tester, repo, step: 'START_ADVANCE');

      await tester.tap(find.byTooltip('Select to Raise'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Select All'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Raise Selected (2)'));
      await _pumpBriefly(tester);

      expect(
        find.text(
          '#9 no longer needs "Raise salary advance" and was left out.',
        ),
        findsOneWidget,
      );
      expect(find.text('Raise 1 Approved Advance'), findsOneWidget);
      await _settleToasts(tester);
    });
  });

  group('raising advances', () {
    testWidgets('opens on the most each may take, and shows each outcome', (
      tester,
    ) async {
      final repo = _repository(EmergencyScenario.needsAdvance)
        ..bulkRaiseRefusals = {9: 'An advance is already pending.'};
      await _open(tester, repo, step: 'START_ADVANCE');
      await _resolveBoth(tester, 'Raise', entry: 'Select to Raise');

      expect(find.byType(EmergencyAdvanceBulkRaiseModal), findsOneWidget);
      final amounts = _fields('Advance');
      // 20,000 asked, 15,000 allowed; 10,000 asked stays as asked.
      expect(_textOf(tester, amounts.at(0)), '15000.00');
      expect(_textOf(tester, amounts.at(1)), '10000.00');
      expect(find.text('Total ৳25,000.00'), findsOneWidget);

      await tester.enterText(amounts.at(0), '15001');
      await tester.pump();
      expect(
        find.text('Above the most this employee can take.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Raise 2 Approved Advances'));
      await tester.pump();
      expect(repo.bulkRaises, isEmpty);

      await tester.enterText(amounts.at(0), '12000');
      await tester.enterText(_fields('Remarks (Optional)'), 'flood');
      await tester.pump();
      await tester.tap(find.text('Raise 2 Approved Advances'));
      await tester.pumpAndSettle();

      expect(repo.bulkRaises.single.items, [
        (id: 8, amount: 12000.0),
        (id: 9, amount: 10000.0),
      ]);
      expect(repo.bulkRaises.single.remarks, 'flood');
      expect(find.textContaining('Advance #108 raised'), findsOneWidget);
      expect(find.text('An advance is already pending.'), findsOneWidget);
      expect(
        find.textContaining('1 of 2 raised and ready to disburse.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(find.byType(EmergencyAdvanceBulkRaiseModal), findsNothing);
      // Selection mode ended with the run.
      expect(find.byTooltip('Select to Raise'), findsOneWidget);
    });

    testWidgets('a failed request keeps the sheet and says why', (
      tester,
    ) async {
      final repo = _repository(EmergencyScenario.needsAdvance)
        ..bulkRaiseError = ApiException(
          statusCode: 400,
          message: 'Select up to 100 records at a time.',
        );
      await _open(tester, repo, step: 'START_ADVANCE');
      await _resolveBoth(tester, 'Raise', entry: 'Select to Raise');

      await tester.tap(find.text('Raise 2 Approved Advances'));
      await tester.pumpAndSettle();

      expect(find.text('Select up to 100 records at a time.'), findsOneWidget);
      expect(find.text('Raise 2 Approved Advances'), findsOneWidget);
    });
  });

  group('paying from payroll', () {
    Future<void> toReview(WidgetTester tester) async {
      // Amounts → Payment → (Exceptions) → Review.
      for (var i = 0; i < 4; i++) {
        final next = find.text('Continue');
        if (next.evaluate().isEmpty) break;
        await tester.tap(next);
        await tester.pumpAndSettle();
      }
    }

    testWidgets('locks the batch and sends an amount for every employee', (
      tester,
    ) async {
      final repo = _repository(EmergencyScenario.payable);
      await _open(tester, repo, step: 'PAY_FROM_PAYROLL');
      await _resolveBoth(tester, 'Pay', entry: 'Select to Pay');

      expect(find.byType(PayrollLockedBatchPayModal), findsOneWidget);
      expect(find.text('Pay 2 Requests from Payroll'), findsOneWidget);
      // The batch is locked: no Employees step.
      expect(find.textContaining('Employees'), findsNothing);
      expect(find.textContaining('Amounts'), findsOneWidget);
      // 20,000 of the 48,500 owed, for each.
      expect(find.textContaining('40,000.00'), findsWidgets);

      await toReview(tester);
      await tester.tap(find.text('Disburse 40,000.00'));
      await _pumpBriefly(tester);

      final sent = repo.bulkPayments.single;
      expect(sent.ids, [8, 9]);
      expect(sent.payment['amounts'], {
        'TCL10126': '20000.00',
        'TCL10002': '20000.00',
      });
      expect(sent.payment, contains('disbursement'));
      expect(sent.payment, contains('payment_date'));
      expect(sent.payment, isNot(contains('employee_ids')));
      expect(
        find.textContaining('Paid 2 requests from HO November 2026'),
        findsOneWidget,
      );
      expect(find.byType(PayrollLockedBatchPayModal), findsNothing);
      await _settleToasts(tester);
    });

    testWidgets('takes a typed advice reference, with no advice to attach', (
      tester,
    ) async {
      final repo = _repository(EmergencyScenario.payable);
      await _open(tester, repo, step: 'PAY_FROM_PAYROLL');
      await _resolveBoth(tester, 'Pay', entry: 'Select to Pay');

      // Amounts → Payment.
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      // The section that picks an advice is not there; only the reference.
      expect(find.text('Bank Advice'), findsNothing);
      await tester.enterText(
        find.descendant(
          of: find.byWidgetPredicate(
            (w) =>
                w is CustomTextFormField && w.label == 'Bank Advice Reference',
          ),
          matching: find.byType(EditableText),
        ),
        'BA-2026-014',
      );
      await toReview(tester);
      await tester.tap(find.text('Disburse 40,000.00'));
      await _pumpBriefly(tester);

      final disbursement =
          repo.bulkPayments.single.payment['disbursement'] as Map;
      expect(disbursement['bank_advice_ref'], 'BA-2026-014');
      expect(disbursement['bank_advice_id'], isNull);
      await _settleToasts(tester);
    });

    testWidgets('paying everyone in full sends the full balance', (
      tester,
    ) async {
      final repo = _repository(EmergencyScenario.payable);
      await _open(tester, repo, step: 'PAY_FROM_PAYROLL');
      await _resolveBoth(tester, 'Pay', entry: 'Select to Pay');

      await tester.tap(find.text('Pay everyone in full'));
      await tester.pumpAndSettle();
      await toReview(tester);
      await tester.tap(find.text('Disburse 97,000.00'));
      await _pumpBriefly(tester);

      // Left out, the server would fall back to each request's 20,000.
      expect(repo.bulkPayments.single.payment['amounts'], {
        'TCL10126': '48500.00',
        'TCL10002': '48500.00',
      });
      await _settleToasts(tester);
    });

    testWidgets('a refusal keeps the window and names the requests', (
      tester,
    ) async {
      final repo = _repository(EmergencyScenario.payable)
        ..bulkPayError = ApiException(
          statusCode: 400,
          message: 'Nothing was paid.',
          details: {
            'rows': [
              {'id': 9, 'error': 'The salary is on hold.'},
            ],
          },
        );
      await _open(tester, repo, step: 'PAY_FROM_PAYROLL');
      await _resolveBoth(tester, 'Pay', entry: 'Select to Pay');
      await toReview(tester);

      await tester.tap(find.text('Disburse 40,000.00'));
      await _pumpBriefly(tester);

      expect(
        find.text('Nothing was paid. #9: The salary is on hold.'),
        findsOneWidget,
      );
      expect(find.byType(PayrollLockedBatchPayModal), findsOneWidget);
      await _settleToasts(tester);
    });
  });

  group('disbursing advances', () {
    testWidgets('sends the records advances in one batch', (tester) async {
      final repo = _repository(EmergencyScenario.advanceApproved);
      // Each record has its own advance.
      final resolution =
          repo.bulkRecords[1]['resolution'] as Map<String, dynamic>;
      repo.bulkRecords[1]['resolution'] = {
        ...resolution,
        'advance': {
          ...resolution['advance'] as Map<String, dynamic>,
          'id': 104,
          'advance_amount': 10000.0,
        },
      };
      final advances = await _open(tester, repo, step: 'DISBURSE_ADVANCE');
      final listReads = repo.listCalls.length;
      await _resolveBoth(tester, 'Disburse', entry: 'Select to Disburse');

      expect(find.byType(SalaryAdvanceBulkDisburseModal), findsOneWidget);
      expect(find.text('Disburse Emergency Advances'), findsOneWidget);
      await tester.tap(find.text('Disburse Selected (2)').last);
      await _pumpBriefly(tester);

      final items = advances.batches.single['items'] as List;
      expect(
        [for (final item in items) (item['id'], item['disbursed_amount'])],
        [(103, '20000.00'), (104, '10000.00')],
      );
      expect(find.byType(SalaryAdvanceBulkDisburseModal), findsNothing);
      expect(repo.listCalls.length, listReads + 1);
      await _settleToasts(tester);
    });
  });
}
