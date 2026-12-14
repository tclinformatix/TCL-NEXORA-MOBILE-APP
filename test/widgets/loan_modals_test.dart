import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/loan/loan_management_models.dart';
import 'package:nexora/providers/loanProviders/loan_management_provider.dart';
import 'package:nexora/screens/loan/modals/loan_disburse_modal.dart';
import 'package:nexora/screens/loan/modals/loan_overview_modal.dart';
import 'package:nexora/screens/loan/modals/loan_pay_period_modal.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/loan_fixtures.dart';

/// Hosts a button that opens [modal] as a bottom sheet, under a loaded list
/// provider (the modals read their state from it).
Future<({FakeLoanManagementRepository repo, LoanManagementProvider provider})>
_open(
  WidgetTester tester,
  Widget modal, {
  FakeLoanManagementRepository? repository,
  Future<void> Function(LoanManagementProvider provider)? prepare,
}) async {
  tester.view.physicalSize = const Size(420, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final repo = repository ?? FakeLoanManagementRepository();
  final provider = LoanManagementProvider(repository: repo);
  await provider.fetchUtils();
  await prepare?.call(provider);

  await tester.pumpWidget(
    ChangeNotifierProvider<LoanManagementProvider>.value(
      value: provider,
      child: ToastificationWrapper(
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    useSafeArea: true,
                    isScrollControlled: true,
                    requestFocus: false,
                    builder: (_) => modal,
                  ),
                  child: const Text('Open'),
                ),
              ),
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

void main() {
  group('LoanBulkDisburseModal', () {
    testWidgets('names what is being paid out', (tester) async {
      final items = [
        LoanListItemModel.fromJson(loanListItemJson(id: 41)),
        LoanListItemModel.fromJson(
          loanListItemJson(id: 44, name: 'Nadia Karim', amount: '20000.00'),
        ),
      ];
      await _open(tester, LoanBulkDisburseModal(companyId: 7, items: items));

      expect(find.text('Disburse Selected Loans'), findsOneWidget);
      expect(
        find.text('2 loan(s) selected  •  Total ৳80,000.00'),
        findsOneWidget,
      );
      expect(find.text('Disburse Selected (2)'), findsOneWidget);
    });

    testWidgets('sends the ids with the batch-wide payment, in one request', (
      tester,
    ) async {
      final items = [
        LoanListItemModel.fromJson(loanListItemJson(id: 41)),
        LoanListItemModel.fromJson(loanListItemJson(id: 44)),
      ];
      final opened = await _open(
        tester,
        LoanBulkDisburseModal(companyId: 7, items: items),
      );
      // The toast manager is global; the success toast must expire.
      await tester.tap(find.text('Disburse Selected (2)'));
      await tester.pump();
      await tester.pump();

      final call = opened.repo.disburseBatchCalls.single;
      expect(call['items'], [
        {'id': 41},
        {'id': 44},
      ]);
      expect(call['payment_method'], 'CASH');
      expect(call['erp_bank_account_id'], isNull);
      expect(call.containsKey('cheque'), isFalse);

      await tester.pump(const Duration(seconds: 10));
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('a cheque batch needs a cheque book first', (tester) async {
      final items = [LoanListItemModel.fromJson(loanListItemJson(id: 41))];
      final opened = await _open(
        tester,
        LoanBulkDisburseModal(companyId: 7, items: items),
      );

      await tester.tap(find.text('Cheque'));
      await tester.pumpAndSettle();
      expect(find.textContaining('One cheque per loan'), findsOneWidget);

      await tester.tap(find.text('Disburse Selected (1)'));
      await tester.pump();

      expect(opened.repo.disburseBatchCalls, isEmpty);
      await tester.pump(const Duration(seconds: 10));
      await tester.pump(const Duration(seconds: 1));
    });
  });

  group('LoanBulkDisburseModal cheque pages', () {
    testWidgets('each loan is written on its own page', (tester) async {
      final items = [
        LoanListItemModel.fromJson(loanListItemJson(id: 41)),
        LoanListItemModel.fromJson(loanListItemJson(id: 44)),
      ];
      final opened = await _open(
        tester,
        LoanBulkDisburseModal(companyId: 7, items: items),
      );

      await tester.tap(find.text('Cheque'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Select Cheque Book'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('CB-0001'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Disburse Selected (2)'));
      await tester.pump();
      await tester.pump();

      final sent = opened.repo.disburseBatchCalls.single['items'] as List;
      expect(
        [for (final item in sent) item['cheque']['cheque_leaf_id']],
        ['leaf-1', 'leaf-2'],
      );
      await tester.pump(const Duration(seconds: 10));
      await tester.pump(const Duration(seconds: 1));
    });
  });

  group('LoanPayPeriodModal', () {
    Future<void> prepare(LoanManagementProvider provider) async {
      await provider.selectPayPeriod(26);
    }

    testWidgets('lists what payroll will deduct and what it skips', (
      tester,
    ) async {
      var opened = -1;
      await _open(
        tester,
        LoanPayPeriodModal(onOpenLoan: (id) => opened = id),
        prepare: prepare,
      );

      expect(find.text('Pay Period Detail'), findsOneWidget);
      expect(
        find.text('Repayment Analytics for November 2026'),
        findsOneWidget,
      );
      expect(find.text('Unprocessed'), findsOneWidget);
      expect(find.text('Ahsanul Amin Shanto'), findsOneWidget);
      expect(find.text('Expected Deduction: ৳5,250.00'), findsOneWidget);
      expect(find.text('Remaining: ৳49,500.00'), findsOneWidget);
      expect(find.text('Total Expected Deduction: ৳5,250.00'), findsOneWidget);

      // Payroll suspended Rafiq's deduction for the period.
      expect(find.text('Deduction skipped this period'), findsOneWidget);
      expect(find.text('Rafiq Hasan'), findsOneWidget);
      expect(find.text('Would have paid: ৳5,000.00'), findsOneWidget);

      await tester.tap(find.text('Ahsanul Amin Shanto'));
      await tester.pumpAndSettle();
      expect(opened, 41);
    });

    testWidgets('searching narrows the entries', (tester) async {
      await _open(
        tester,
        LoanPayPeriodModal(onOpenLoan: (_) {}),
        prepare: prepare,
      );

      await tester.enterText(find.byType(TextField).first, 'rafiq');
      await tester.pumpAndSettle();

      expect(find.text('Ahsanul Amin Shanto'), findsNothing);
      expect(find.text('Rafiq Hasan'), findsOneWidget);
      expect(
        find.text('No matching loans scheduled for recovery.'),
        findsOneWidget,
      );
    });
  });

  group('LoanOverviewModal', () {
    testWidgets('is the borrowing dashboard, worded for loans, with a '
        'by-type chart', (tester) async {
      await _open(tester, const LoanOverviewModal(companyId: 7));

      expect(find.text('Loan Overview'), findsOneWidget);
      expect(find.text('Total Outstanding'), findsOneWidget);
      expect(
        find.text('2 loan(s) still being repaid by 2 employee(s)'),
        findsOneWidget,
      );
      expect(find.text('Loans by Status'), findsOneWidget);
      expect(find.text('Outstanding by Loan Type'), findsOneWidget);
    });
  });
}
