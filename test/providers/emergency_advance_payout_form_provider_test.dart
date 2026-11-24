import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/salaryAdvance/emergency_advance_payout_models.dart';
import 'package:nexora/providers/salaryAdvanceProviders/emergency_advance_payout_form_provider.dart';
import 'package:nexora/utils/common_primitives.dart';

import '../helpers/fake_emergency_advance_repository.dart';

EmergencyAdvanceCreationState _state(Map<String, dynamic> json) =>
    EmergencyAdvanceCreationState.fromJson(json);

void main() {
  late FakeEmergencyAdvanceRepository repository;
  late EmergencyAdvancePayoutFormProvider provider;

  setUp(() {
    repository = FakeEmergencyAdvanceRepository();
    provider = EmergencyAdvancePayoutFormProvider(
      repository: repository,
      companyId: 1,
    );
  });

  Future<void> pickEverything() async {
    await provider.loadEmployees();
    await provider.selectEmployee('TCL10126');
    await provider.selectPeriod(26);
  }

  test('loads the company\'s employees', () async {
    await provider.loadEmployees();

    expect(repository.employeeCalls.single['companyId'], 1);
    expect(provider.employees.single.employeeId, 'TCL10126');
    expect(provider.employeesHasMore, isTrue);
    expect(provider.employeesLoading, isFalse);
  });

  test(
    'picking an employee loads the side panels and the create-scope periods',
    () async {
      await provider.loadEmployees();

      await provider.selectEmployee('TCL10126');

      expect(repository.contextCalls.single['employeeId'], 'TCL10126');
      expect(repository.periodCalls.single['employeeId'], 'TCL10126');
      expect(provider.contextStatus, DataUiStatus.loaded);
      expect(provider.periods.single.id, 26);
      // Nothing is asked about a period until one is picked.
      expect(repository.stateCalls, isEmpty);
    },
  );

  test('picking a period asks the server what may be recorded', () async {
    await pickEverything();

    expect(repository.stateCalls.single, {
      'companyId': 1,
      'employeeId': 'TCL10126',
      'payPeriodId': 26,
    });
    expect(provider.stateStatus, DataUiStatus.loaded);
    expect(provider.creationState?.isPayroll, isTrue);
    expect(provider.creationState?.suggestedAmount, 48500);
    expect(provider.creationState?.maxAmount, 48500);
  });

  test('changing the employee drops the period and its state', () async {
    await pickEverything();

    await provider.selectEmployee('TCL10127');

    expect(provider.periodId, isNull);
    expect(provider.creationState, isNull);
    expect(provider.stateStatus, DataUiStatus.initial);
    expect(repository.contextCalls.last['employeeId'], 'TCL10127');
  });

  test(
    'changing the company drops the employee and everything under it',
    () async {
      await pickEverything();

      await provider.selectCompany(2);

      expect(provider.employeeId, isNull);
      expect(provider.periodId, isNull);
      expect(provider.employeeContext, isNull);
      expect(provider.periods, isEmpty);
      expect(repository.employeeCalls.last['companyId'], 2);
    },
  );

  test('a creation state that lands after a newer pick is dropped', () async {
    await provider.loadEmployees();
    await provider.selectEmployee('TCL10126');
    final slow = Completer<EmergencyAdvanceCreationState>();
    repository.stateResponder = (periodId) => periodId == 26
        ? slow.future
        : Future.value(
            _state(creationStateJson(blockedReason: 'Already paid.')),
          );

    final first = provider.selectPeriod(26);
    await provider.selectPeriod(27);
    slow.complete(_state(creationStateJson()));
    await first;

    expect(provider.periodId, 27);
    expect(provider.creationState?.isBlocked, isTrue);
  });

  test('a failed read surfaces the backend message', () async {
    await provider.loadEmployees();
    await provider.selectEmployee('TCL10126');
    repository.stateResponder = (_) =>
        Future.error(refusal('Pay period not found in the selected company.'));

    await provider.selectPeriod(26);

    expect(provider.stateStatus, DataUiStatus.error);
    expect(
      provider.stateError,
      'Pay period not found in the selected company.',
    );
  });

  test('an unapproved period comes back on the advance route', () async {
    await provider.loadEmployees();
    await provider.selectEmployee('TCL10126');
    repository.stateResponder = (_) => Future.value(
      _state(creationStateJson(route: 'ADVANCE', suggested: 15000, max: 15000)),
    );

    await provider.selectPeriod(26);

    expect(provider.creationState?.isAdvance, isTrue);
    expect(provider.creationState?.headroom?.figures?.maxRequestable, 15000);
  });

  group('submit', () {
    test('records the request with the typed amount', () async {
      await pickEverything();

      final record = await provider.submit(
        amount: 15000,
        reason: 'Medical',
        remarks: 'urgent',
      );

      expect(record?.id, 42);
      expect(repository.createCalls.single, {
        'companyId': 1,
        'employeeId': 'TCL10126',
        'payPeriodId': 26,
        'amount': 15000.0,
        'reason': 'Medical',
        'remarks': 'urgent',
        'acknowledgeOverCap': false,
      });
      expect(provider.submitStatus, DataUiStatus.loaded);
      // Recording pays nothing: there is no resolving call.
      expect(repository.payrollCalls, isEmpty);
      expect(repository.advanceCalls, isEmpty);
    });

    test('an amount above the prediction goes with its confirmation', () async {
      await pickEverything();

      await provider.submit(
        amount: 90000,
        reason: 'Medical',
        remarks: '',
        acknowledgeOverCap: true,
      );

      expect(repository.createCalls.single['amount'], 90000.0);
      expect(repository.createCalls.single['acknowledgeOverCap'], isTrue);
    });

    test('a refusal keeps the form open with the backend message', () async {
      await pickEverything();
      repository.createResponder = () => Future.error(
        refusal('At most 48,500.00 can be paid for this period.'),
      );

      final record = await provider.submit(
        amount: 90000,
        reason: 'Medical',
        remarks: '',
      );

      expect(record, isNull);
      expect(provider.submitStatus, DataUiStatus.error);
      expect(provider.submitError, contains('At most 48,500.00'));
      expect(provider.isSubmitting, isFalse);
    });

    test('a blocked period cannot be submitted', () async {
      await provider.loadEmployees();
      await provider.selectEmployee('TCL10126');
      repository.stateResponder = (_) => Future.value(
        _state(
          creationStateJson(
            blockedReason: 'Emergency record #5 is already open.',
            existingRecordId: 5,
          ),
        ),
      );
      await provider.selectPeriod(26);

      final record = await provider.submit(
        amount: 100,
        reason: 'x',
        remarks: '',
      );

      expect(record, isNull);
      expect(repository.createCalls, isEmpty);
    });

    test('nothing is submitted before a period is chosen', () async {
      await provider.loadEmployees();
      await provider.selectEmployee('TCL10126');

      final record = await provider.submit(
        amount: 100,
        reason: 'x',
        remarks: '',
      );

      expect(record, isNull);
      expect(repository.createCalls, isEmpty);
    });

    test('picking another period clears the last refusal', () async {
      await pickEverything();
      repository.createResponder = () => Future.error(refusal('Nope.'));
      await provider.submit(amount: 1, reason: 'x', remarks: '');
      expect(provider.submitError, 'Nope.');

      await provider.selectPeriod(27);

      expect(provider.submitError, isNull);
      expect(provider.submitStatus, DataUiStatus.initial);
    });
  });
}
