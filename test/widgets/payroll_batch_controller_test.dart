import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/payroll/payroll_disbursement_models.dart';
import 'package:nexora/models/payroll/payroll_disbursement_settings_models.dart';
import 'package:nexora/screens/payroll/utils/payroll_batch_controller.dart';
import 'package:nexora/screens/payroll/utils/payroll_disbursement_utils.dart';
import 'package:nexora/screens/salaryAdvance/utils/salary_advance_payment_section.dart';

import '../helpers/payroll_disbursement_fixtures.dart';

PayrollDisbursementRecord _rec(
  String id, {
  String net = '10000.00',
  String paid = '0.00',
  bool isPaid = false,
  bool onHold = false,
  String location = 'Head Office',
}) => PayrollDisbursementRecord.fromJson(
  disbursementRecordJson(
    id,
    name: 'Person $id',
    net: net,
    paid: paid,
    isPaid: isPaid,
    onHold: onHold,
    location: location,
  ),
);

PayrollBatchController _controller({
  List<PayrollDisbursementRecord>? roster,
  PayrollDisbursementSettingsModel? settings,
  Set<String>? initialSelection,
  List<PayrollBankAdvice> advices = const [],
  int? adviceId,
}) => PayrollBatchController(
  companyId: 7,
  roster:
      roster ??
      [
        _rec('E001'),
        _rec('E002', paid: '4000.00'),
        _rec('E003', onHold: true),
        _rec('E004', isPaid: true),
        _rec('E005', location: 'Site A'),
      ],
  settings: settings,
  initialSelection: initialSelection,
  payableAdvices: advices,
  initialAdviceId: adviceId,
);

void main() {
  group('who is in the batch', () {
    test('opens with everyone payable ticked; held and paid are not', () {
      final c = _controller();

      expect(c.selected.map((r) => r.employeeId), ['E001', 'E002', 'E005']);
      expect(c.payable, hasLength(3));
    });

    test('a held or paid salary cannot be ticked', () {
      final c = _controller();
      c.toggle(c.rows.firstWhere((r) => r.employeeId == 'E003'));
      c.toggle(c.rows.firstWhere((r) => r.employeeId == 'E004'));

      expect(c.selectedIds, isNot(contains('E003')));
      expect(c.selectedIds, isNot(contains('E004')));
    });

    test('opens on just the people ticked on the run page', () {
      final c = _controller(initialSelection: {'E002'});

      expect(c.selected.map((r) => r.employeeId), ['E002']);
      expect(c.listView, PayrollBatchListView.selected);
    });

    test('search and location narrow what select-all touches', () {
      final c = _controller();
      c.toggleVisible(false);
      expect(c.selected, isEmpty);

      c.setLocationFilter('Site A');
      c.toggleVisible(true);

      expect(c.selected.map((r) => r.employeeId), ['E005']);
      c.setLocationFilter('');
      c.setSearch('person e002');
      expect(c.visible.map((r) => r.employeeId), ['E002']);
    });
  });

  group('amounts', () {
    test('everyone is paid what they owe; a full batch sends no amounts', () {
      final c = _controller();

      expect(c.selectedTotal, 10000 + 6000 + 10000);
      expect(c.partialRows, isEmpty);
      expect(c.buildPayload().containsKey('amounts'), isFalse);
    });

    test('only the part-payments are named', () {
      final c = _controller();
      c.setAmount('E001', '2500.50');

      final payload = c.buildPayload();
      expect(payload['amounts'], {'E001': '2500.50'});
      expect(c.partialRows.map((r) => r.employeeId), ['E001']);
      expect(c.selectedTotal, 2500.50 + 6000 + 10000);
    });

    test('a percentage pays the same share of what each owes', () {
      final c = _controller();
      c.applyPercent(50);

      expect(c.amounts['E001'], '5000.00');
      expect(c.amounts['E002'], '3000.00');
      expect(c.partialRows, hasLength(3));
    });

    test('a fixed sum is never more than someone owes', () {
      final c = _controller();
      c.applyFixed(8000);

      expect(c.amounts['E001'], '8000.00');
      expect(c.amounts['E002'], '6000.00');
    });

    test('paying everyone in full clears them', () {
      final c = _controller()
        ..applyPercent(10)
        ..payEveryoneInFull();

      expect(c.amounts, isEmpty);
      expect(c.partialRows, isEmpty);
    });

    test('an amount the server would refuse blocks the batch', () {
      final c = _controller();
      c.setAmount('E002', '9000');

      expect(c.amountErrors['E002'], 'Only 6,000.00 is owed');
      expect(c.canContinue, isTrue); // the employees step
      c.next();
      expect(c.step, PayrollBatchStep.amounts);
      expect(c.canContinue, isFalse);
      expect(c.blockingReason, contains('1 amount(s)'));
    });

    test('amount text is checked like the server checks it', () {
      expect(payrollAmountError('', 100), isNull);
      expect(payrollAmountError('12.345', 100), contains('two decimals'));
      expect(payrollAmountError('abc', 100), isNotNull);
      expect(payrollAmountError('0', 100), 'Must be more than zero');
      expect(payrollAmountError('100.00', 100), isNull);
      expect(payrollAmountError('100.01', 100), contains('owed'));
    });
  });

  group('payment', () {
    test('opens on the company defaults', () {
      final c = _controller(
        settings: PayrollDisbursementSettingsModel.fromJson({
          'company': 7,
          'default_payment_method': 'CASH',
          'default_cash_account_id': 'cash-9',
        }),
      );

      expect(c.method, SalaryAdvancePaymentMethod.cash);
      expect(c.cashAccountId, 'cash-9');
    });

    test('PER_EMPLOYEE is not a picker method: the form opens on bank', () {
      final c = _controller(
        settings: PayrollDisbursementSettingsModel.fromJson({
          'company': 7,
          'default_payment_method': 'PER_EMPLOYEE',
        }),
      );

      expect(c.method, SalaryAdvancePaymentMethod.bank);
    });

    test('a bank batch sends the account and no cheque', () {
      final c = _controller()..setBankAccount('bank-1');
      final disbursement = c.buildPayload()['disbursement'] as Map;

      expect(disbursement['method'], 'BANK');
      expect(disbursement['erp_bank_account_id'], 'bank-1');
      expect(disbursement['erp_cash_account_id'], isNull);
      expect(disbursement.containsKey('cheque'), isFalse);
      expect(disbursement['overrides'], isEmpty);
      expect(disbursement['bank_advice_id'], isNull);
    });

    test('a cash batch drops the bank account', () {
      final c = _controller()
        ..setBankAccount('bank-1')
        ..setCashAccount('cash-1')
        ..setMethod(SalaryAdvancePaymentMethod.cash);
      final disbursement = c.buildPayload()['disbursement'] as Map;

      expect(disbursement['erp_bank_account_id'], isNull);
      expect(disbursement['erp_cash_account_id'], 'cash-1');
    });

    test('a cheque batch needs a book, and sends the cheque block', () {
      final c = _controller()
        ..setMethod(SalaryAdvancePaymentMethod.cheque)
        ..payeeNameController.text = 'Tanvir Constructions';

      expect(c.batchChequeCount, 3);
      expect(c.needsChequeBook, isTrue);
      expect(c.blockingReason, contains('cheque book'));

      c.setChequeBook('book-1', bankAccountOfBook: 'bank-1');
      expect(c.blockingReason, isNull);

      final disbursement = c.buildPayload()['disbursement'] as Map;
      final cheque = disbursement['cheque'] as Map;
      expect(cheque['cheque_book_id'], 'book-1');
      expect(cheque['mode'], payrollChequeConsolidated);
      expect(cheque['payee_name'], 'Tanvir Constructions');
      // The book decides the account the cheques are drawn on.
      expect(disbursement['erp_bank_account_id'], 'bank-1');
    });

    test('one cheque each is made out to the employee, not one payee', () {
      final c = _controller()
        ..setMethod(SalaryAdvancePaymentMethod.cheque)
        ..payeeNameController.text = 'Someone'
        ..setChequeMode(payrollChequePerEmployee)
        ..setChequeBook('book-1');

      expect(c.payeeNameController.text, isEmpty);
      final cheque = (c.buildPayload()['disbursement'] as Map)['cheque'] as Map;
      expect(cheque['payee_name'], '');
      expect(cheque['mode'], payrollChequePerEmployee);
    });
  });

  group('exceptions', () {
    test('an exception opens on a method other than the batch', () {
      final c = _controller();
      c.addException(c.selected.first);

      expect(c.overrides['E001']!.method, isNot(c.method));
    });

    test('only the account belonging to the exception method is sent', () {
      final c = _controller();
      final row = c.selected.first;
      c.addException(row);
      c.setExceptionMethod(row, SalaryAdvancePaymentMethod.cash);
      c.setExceptionAccount(row, id: 'cash-2', label: 'Site cash');

      final overrides =
          (c.buildPayload()['disbursement'] as Map)['overrides'] as List;
      expect(overrides.single, {
        'employee_id': 'E001',
        'method': 'CASH',
        'erp_bank_account_id': null,
        'erp_cash_account_id': 'cash-2',
      });
    });

    test('changing an exception method forgets its old account', () {
      final c = _controller();
      final row = c.selected.first;
      c.addException(row);
      c.setExceptionMethod(row, SalaryAdvancePaymentMethod.cash);
      c.setExceptionAccount(row, id: 'cash-2');
      c.setExceptionMethod(row, SalaryAdvancePaymentMethod.bank);

      expect(c.overrides['E001']!.cashAccountId, isNull);
      expect(c.overrides['E001']!.bankAccountId, isNull);
    });

    test('an exception for somebody no longer in the batch is not sent', () {
      final c = _controller();
      final row = c.selected.first;
      c.addException(row);
      c.toggle(row); // unticked

      expect(c.exceptionRows, isEmpty);
      expect((c.buildPayload()['disbursement'] as Map)['overrides'], isEmpty);
      c.toggle(row); // ticked again: the exception comes back
      expect(c.exceptionRows, hasLength(1));
    });

    test('cheque exceptions need a book of their own', () {
      final c = _controller();
      final row = c.selected.first;
      c.addException(row);
      c.setExceptionMethod(row, SalaryAdvancePaymentMethod.cheque);

      expect(c.exceptionChequeCount, 1);
      expect(c.batchChequeCount, 0);
      expect(c.blockingReason, contains('exception(s) are paid by cheque'));

      c.setExceptionChequeBook('book-2', bankAccountOfBook: 'bank-3');
      expect(c.blockingReason, isNull);
      final disbursement = c.buildPayload()['disbursement'] as Map;
      expect(
        (disbursement['exception_cheque'] as Map)['cheque_book_id'],
        'book-2',
      );
      expect(disbursement.containsKey('cheque'), isFalse);
    });

    test('overrides off removes the Exceptions step', () {
      final c = _controller(
        settings: PayrollDisbursementSettingsModel.fromJson({
          'company': 7,
          'allow_method_override': false,
        }),
      );

      expect(c.allowOverride, isFalse);
      expect(c.steps, isNot(contains(PayrollBatchStep.exceptions)));
    });

    test('review totals group by method and by location', () {
      final c = _controller();
      c.addException(c.selected.first); // E001 by another method

      expect(c.byMethod, hasLength(2));
      expect(c.byLocation.map((l) => l.location), ['Head Office', 'Site A']);
      expect(
        c.byLocation.fold<double>(0, (sum, l) => sum + l.total),
        c.selectedTotal,
      );
    });
  });

  group('paying a bank advice', () {
    final advice = PayrollBankAdvice.fromJson(bankAdviceJson());

    test('the letter is the batch and pays exactly its lines', () {
      final c = _controller(advices: [advice], adviceId: 70);
      expect(c.sourceMode, PayrollBatchSource.advice);
      expect(c.steps, isNot(contains(PayrollBatchStep.amounts)));

      c.setAdviceLines(const [
        PayrollBankAdviceLine(
          employeeId: 'E001',
          employeeName: 'Person 1',
          amount: 4000,
        ),
        PayrollBankAdviceLine(
          employeeId: 'E004',
          employeeName: 'Person 4',
          amount: 1000,
        ),
      ]);

      // E004 is already paid: left on the list, but not ticked.
      expect(c.rows.map((r) => r.employeeId), ['E001', 'E004']);
      expect(c.selected.map((r) => r.employeeId), ['E001']);
      expect(c.selectedTotal, 4000);

      final payload = c.buildPayload();
      expect(payload.containsKey('amounts'), isFalse);
      final disbursement = payload['disbursement'] as Map;
      expect(disbursement['bank_advice_id'], 70);
      expect(disbursement['bank_advice_ref'], 'ADV/2026/0001');
    });

    test('a line asking for more than is now owed blocks the batch', () {
      final c = _controller(advices: [advice], adviceId: 70);
      c.setAdviceLines(const [
        PayrollBankAdviceLine(
          employeeId: 'E002', // owed 6,000
          employeeName: 'Person 2',
          amount: 9000,
        ),
      ]);

      expect(c.staleLines, hasLength(1));
      expect(c.blockingReason, contains('ask for more than is still owed'));
    });

    test('going back to choosing people forgets the letter', () {
      final c = _controller(advices: [advice], adviceId: 70);
      c.setSourceMode(PayrollBatchSource.select);

      expect(c.adviceId, isNull);
      expect(c.adviceRefController.text, isEmpty);
      expect(c.selected, hasLength(3));
    });
  });

  group('steps', () {
    test('forward is gated, backward is free', () {
      final c = _controller();
      expect(c.step, PayrollBatchStep.employees);
      c.next();
      c.next();
      expect(c.step, PayrollBatchStep.payment);

      c.goBackTo(0);
      expect(c.stepIndex, 0);
      c.goBackTo(3); // forward: ignored
      expect(c.stepIndex, 0);
    });

    test('nothing ticked cannot go on, and cannot be sent', () {
      final c = _controller()..toggleVisible(false);

      expect(c.canContinue, isFalse);
      expect(c.blockingReason, 'Select at least one employee to disburse.');
    });
  });
}
