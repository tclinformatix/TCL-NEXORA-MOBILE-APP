import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/salaryAdvance/emergency_advance_payout_models.dart';
import 'package:nexora/models/salaryAdvance/my_early_payout_models.dart';
import 'package:nexora/repositories/salaryAdvanceRepositories/emergency_advance_payout_repository.dart';
import 'package:nexora/screens/salaryAdvance/modals/emergency_advance_payout_form_modal.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/fake_emergency_advance_repository.dart';

const _companies = [
  MyEarlyPayoutCompanyModel(id: 1, name: 'Tanvir Constructions Limited'),
];

/// Hosts a button that opens a sheet and records what it pops with.
class _Host<T> extends StatefulWidget {
  final Widget modal;

  const _Host({required this.modal});

  @override
  State<_Host<T>> createState() => _HostState<T>();
}

class _HostState<T> extends State<_Host<T>> {
  T? result;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ElevatedButton(
          onPressed: () async {
            final popped = await showModalBottomSheet<T>(
              context: context,
              useSafeArea: true,
              isScrollControlled: true,
              requestFocus: false,
              builder: (_) => widget.modal,
            );
            setState(() => result = popped);
          },
          child: const Text('Open'),
        ),
      ),
    );
  }
}

Future<void> _open<T>(
  WidgetTester tester,
  Widget modal, {
  FakeEmergencyAdvanceRepository? repository,
}) async {
  // Tall enough that the whole form is laid out without scrolling.
  tester.view.physicalSize = const Size(400, 3600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    Provider<EmergencyAdvancePayoutRepository>.value(
      value: repository ?? FakeEmergencyAdvanceRepository(),
      child: ToastificationWrapper(
        child: MaterialApp(home: _Host<T>(modal: modal)),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}

T? _result<T>(WidgetTester tester) =>
    tester.state<_HostState<T>>(find.byType(_Host<T>)).result;

Widget _createModal() => const EmergencyAdvancePayoutCreateModal(
  companies: _companies,
  defaultCompanyId: 1,
);

/// Picks the employee and the pay period, the way a user would.
Future<void> _pickEmployeeAndPeriod(WidgetTester tester) async {
  await tester.tap(find.text('Select Employee'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Syed Niloy (TCL10126)'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Select the salary this is against'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('November 2026'));
  await tester.pumpAndSettle();
}

/// The reason field, found by its hint.
Finder _reasonField() => find.byWidgetPredicate(
  (widget) =>
      widget is TextField &&
      widget.decoration?.hintText ==
          'Why does the employee need the money now?',
);

ElevatedButton _button(WidgetTester tester, String label) =>
    tester.widget<ElevatedButton>(
      find.ancestor(
        of: find.text(label),
        matching: find.byWidgetPredicate((w) => w is ElevatedButton),
      ),
    );

FakeEmergencyAdvanceRepository _repositoryWith(
  Map<String, dynamic> stateJson,
) =>
    FakeEmergencyAdvanceRepository()
      ..stateResponder = (_) =>
          Future.value(EmergencyAdvanceCreationState.fromJson(stateJson));

void main() {
  group('create', () {
    testWidgets('loads the company\'s employees and waits for an employee', (
      tester,
    ) async {
      final repository = FakeEmergencyAdvanceRepository();
      await _open<EmergencyAdvanceCreateResult>(
        tester,
        _createModal(),
        repository: repository,
      );

      expect(find.text('Record Emergency Request'), findsOneWidget);
      expect(repository.employeeCalls.single['companyId'], 1);
      expect(find.text('Select Employee'), findsOneWidget);
      // Nothing below the employee until one is picked.
      expect(find.text('Select the salary this is against'), findsNothing);
      expect(find.text('Last Salary Disbursement'), findsNothing);
    });

    testWidgets('an employee brings their panels and the pay period field', (
      tester,
    ) async {
      final repository = FakeEmergencyAdvanceRepository();
      await _open<EmergencyAdvanceCreateResult>(
        tester,
        _createModal(),
        repository: repository,
      );

      await tester.tap(find.text('Select Employee'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Syed Niloy (TCL10126)'));
      await tester.pumpAndSettle();

      expect(repository.contextCalls.single['employeeId'], 'TCL10126');
      expect(find.text('Last Salary Disbursement'), findsOneWidget);
      expect(find.text('No salary has been paid yet.'), findsOneWidget);
      expect(find.text('Last Salary Advance'), findsOneWidget);
      expect(find.text('Select the salary this is against'), findsOneWidget);
    });

    testWidgets(
      'an approved period shows what is payable and records without paying',
      (tester) async {
        final repository = FakeEmergencyAdvanceRepository();
        await _open<EmergencyAdvanceCreateResult>(
          tester,
          _createModal(),
          repository: repository,
        );

        await _pickEmployeeAndPeriod(tester);

        expect(repository.stateCalls.single['payPeriodId'], 26);
        expect(find.text('PAYABLE FROM PAYROLL'), findsOneWidget);
        expect(find.textContaining('Nothing is paid now'), findsOneWidget);
        expect(
          find.textContaining('Resolves through payroll disbursement'),
          findsOneWidget,
        );
        // The salary still outstanding is prefilled as the amount.
        expect(find.text('48500'), findsOneWidget);
        // A reason is required.
        expect(_button(tester, 'Record Request').onPressed, isNull);

        await tester.enterText(find.text('48500'), '20000');
        await tester.enterText(_reasonField(), '  Medical bill ');
        await tester.pump();
        await tester.tap(find.text('Record Request'));
        await tester.pumpAndSettle();

        expect(repository.createCalls.single['amount'], 20000.0);
        expect(repository.createCalls.single['reason'], 'Medical bill');
        expect(repository.createCalls.single['payPeriodId'], 26);
        // Recording pays nothing.
        expect(repository.payrollCalls, isEmpty);
        expect(repository.advanceCalls, isEmpty);
        final result = _result<EmergencyAdvanceCreateResult>(tester)!;
        expect(result.record?.id, 42);
        expect(result.openRecordId, isNull);
      },
    );

    testWidgets('an amount over the prediction needs a confirmation', (
      tester,
    ) async {
      await _open<EmergencyAdvanceCreateResult>(tester, _createModal());
      await _pickEmployeeAndPeriod(tester);

      await tester.enterText(find.text('48500'), '90000');
      await tester.enterText(_reasonField(), 'Medical bill');
      await tester.pump();

      // Not an error any more: the notice names the excess and asks.
      expect(find.textContaining('above the'), findsOneWidget);
      expect(find.text('Record this amount anyway'), findsOneWidget);
      expect(_button(tester, 'Record Request').onPressed, isNull);

      await tester.tap(find.text('Record this amount anyway'));
      await tester.pump();
      expect(_button(tester, 'Record Request').onPressed, isNotNull);
    });

    testWidgets('a confirmed amount over the prediction is sent as such', (
      tester,
    ) async {
      final repository = FakeEmergencyAdvanceRepository();
      await _open<EmergencyAdvanceCreateResult>(
        tester,
        _createModal(),
        repository: repository,
      );
      await _pickEmployeeAndPeriod(tester);

      await tester.enterText(find.text('48500'), '90000');
      await tester.enterText(_reasonField(), 'Medical bill');
      await tester.pump();
      await tester.tap(find.text('Record this amount anyway'));
      await tester.pump();
      await tester.tap(find.text('Record Request'));
      await tester.pumpAndSettle();

      expect(repository.createCalls.single['amount'], 90000.0);
      expect(repository.createCalls.single['acknowledgeOverCap'], isTrue);
    });

    testWidgets('an amount within the prediction sends no confirmation', (
      tester,
    ) async {
      final repository = FakeEmergencyAdvanceRepository();
      await _open<EmergencyAdvanceCreateResult>(
        tester,
        _createModal(),
        repository: repository,
      );
      await _pickEmployeeAndPeriod(tester);

      expect(find.text('Record this amount anyway'), findsNothing);
      await tester.enterText(_reasonField(), 'Medical bill');
      await tester.pump();
      await tester.tap(find.text('Record Request'));
      await tester.pumpAndSettle();

      expect(repository.createCalls.single['acknowledgeOverCap'], isFalse);
    });

    testWidgets('the amount has a slider and quick picks up to the limit', (
      tester,
    ) async {
      await _open<EmergencyAdvanceCreateResult>(tester, _createModal());
      await _pickEmployeeAndPeriod(tester);

      expect(find.byType(Slider), findsOneWidget);
      expect(find.text('up to ৳48,500.00'), findsOneWidget);

      await tester.tap(find.widgetWithText(ChoiceChip, '50%'));
      await tester.pump();
      expect(find.text('24250'), findsOneWidget);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Max'));
      await tester.pump();
      expect(find.text('48500'), findsOneWidget);
    });

    testWidgets('Max reaches a limit with cents exactly', (tester) async {
      await _open<EmergencyAdvanceCreateResult>(
        tester,
        _createModal(),
        repository: _repositoryWith(
          creationStateJson(suggested: 9600.5, max: 9600.5),
        ),
      );
      await _pickEmployeeAndPeriod(tester);

      await tester.tap(find.widgetWithText(ChoiceChip, '25%'));
      await tester.pump();
      expect(find.text('2400'), findsOneWidget);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Max'));
      await tester.pump();
      await tester.enterText(_reasonField(), 'Medical bill');
      await tester.pump();

      // Rounded up to 9,601 it would be over the limit and refused.
      expect(find.text('9600.50'), findsOneWidget);
      expect(find.textContaining('what is left'), findsNothing);
      expect(_button(tester, 'Record Request').onPressed, isNotNull);
    });

    testWidgets('an amount of zero cannot be recorded', (tester) async {
      await _open<EmergencyAdvanceCreateResult>(tester, _createModal());
      await _pickEmployeeAndPeriod(tester);

      await tester.enterText(find.text('48500'), '0');
      await tester.enterText(_reasonField(), 'Medical bill');
      await tester.pump();

      expect(_button(tester, 'Record Request').onPressed, isNull);
    });

    testWidgets('an unapproved period shows the advance limit instead', (
      tester,
    ) async {
      await _open<EmergencyAdvanceCreateResult>(
        tester,
        _createModal(),
        repository: _repositoryWith(
          creationStateJson(
            route: 'ADVANCE',
            suggested: 15000,
            max: 15000,
            warnings: ['Payroll for November 2026 is already calculated.'],
          ),
        ),
      );

      await _pickEmployeeAndPeriod(tester);

      expect(find.text('PAYABLE FROM PAYROLL'), findsNothing);
      expect(find.text('STILL AVAILABLE'), findsOneWidget);
      expect(
        find.textContaining('Resolves through salary advance'),
        findsOneWidget,
      );
      expect(find.text('Basic salary'), findsWidgets);
      expect(find.text('Projected net pay · limit'), findsOneWidget);
      expect(find.text('Mess fooding estimated.'), findsOneWidget);
      expect(
        find.text('Payroll for November 2026 is already calculated.'),
        findsOneWidget,
      );
      expect(find.text('15000'), findsOneWidget);
      // An advance is capped by the headroom, whose binding limit is net pay.
      expect(find.byType(Slider), findsOneWidget);
    });

    testWidgets('the advance limit card opens the projected payslip', (
      tester,
    ) async {
      await _open<EmergencyAdvanceCreateResult>(
        tester,
        _createModal(),
        repository: _repositoryWith(
          creationStateJson(route: 'ADVANCE', suggested: 15000, max: 15000),
        ),
      );
      await _pickEmployeeAndPeriod(tester);

      expect(find.text('Projected payslip'), findsNothing);
      await tester.tap(find.text('See the projected payslip'));
      await tester.pumpAndSettle();

      expect(find.text('Projected payslip'), findsOneWidget);
      expect(find.text('Estimate'), findsOneWidget);
      expect(
        find.text("How November 2026's net pay was projected"),
        findsOneWidget,
      );
      expect(find.text('Monthly Tax'), findsOneWidget);
      expect(find.text('NET PAYABLE SALARY'), findsOneWidget);
      // A forecast has no payment to report.
      expect(find.text('Unpaid'), findsNothing);
    });

    testWidgets('a blocked period says why and offers nothing to submit', (
      tester,
    ) async {
      await _open<EmergencyAdvanceCreateResult>(
        tester,
        _createModal(),
        repository: _repositoryWith(
          creationStateJson(
            blockedReason:
                'The salary for November 2026 has already been paid.',
          ),
        ),
      );

      await _pickEmployeeAndPeriod(tester);

      expect(
        find.text('The salary for November 2026 has already been paid.'),
        findsOneWidget,
      );
      expect(_reasonField(), findsNothing);
      expect(_button(tester, 'Record Request').onPressed, isNull);
      expect(find.textContaining('Open record'), findsNothing);
    });

    testWidgets('an open record already covering the period can be opened', (
      tester,
    ) async {
      await _open<EmergencyAdvanceCreateResult>(
        tester,
        _createModal(),
        repository: _repositoryWith(
          creationStateJson(
            blockedReason: 'Emergency record #5 is already open.',
            existingRecordId: 5,
          ),
        ),
      );
      await _pickEmployeeAndPeriod(tester);

      await tester.tap(find.text('Open record #5'));
      await tester.pumpAndSettle();

      final result = _result<EmergencyAdvanceCreateResult>(tester)!;
      expect(result.openRecordId, 5);
      expect(result.record, isNull);
    });

    testWidgets('a refusal stays in the sheet with the backend\'s message', (
      tester,
    ) async {
      final repository = FakeEmergencyAdvanceRepository()
        ..createResponder = () => Future.error(
          refusal('Emergency record #5 is already open for November 2026.'),
        );
      await _open<EmergencyAdvanceCreateResult>(
        tester,
        _createModal(),
        repository: repository,
      );
      await _pickEmployeeAndPeriod(tester);

      await tester.enterText(_reasonField(), 'Medical bill');
      await tester.pump();
      await tester.tap(find.text('Record Request'));
      await tester.pumpAndSettle();

      expect(
        find.text('Emergency record #5 is already open for November 2026.'),
        findsOneWidget,
      );
      expect(find.text('Record Emergency Request'), findsOneWidget);
      expect(_result<EmergencyAdvanceCreateResult>(tester), isNull);
    });
  });

  group('edit', () {
    EmergencyAdvancePayoutDetail details() =>
        EmergencyAdvancePayoutDetail.fromJson(emergencyRecordJson());

    testWidgets('prefills the record and shows the fixed employee and period', (
      tester,
    ) async {
      await _open<EmergencyAdvanceEditResult>(
        tester,
        EmergencyAdvancePayoutEditModal(details: details()),
      );

      expect(find.text('Edit Emergency Request'), findsOneWidget);
      expect(find.text('Syed Saurav Anwar Niloy (TCL10126)'), findsOneWidget);
      expect(find.text('November 2026'), findsOneWidget);
      expect(find.text('20000'), findsOneWidget);
      expect(find.text('Medical'), findsOneWidget);
      expect(
        find.textContaining('when recorded (outstanding net salary)'),
        findsOneWidget,
      );
    });

    testWidgets('returns the new amount, reason and remarks', (tester) async {
      await _open<EmergencyAdvanceEditResult>(
        tester,
        EmergencyAdvancePayoutEditModal(details: details()),
      );

      await tester.enterText(find.text('20000'), '25000.5');
      await tester.enterText(find.text('Medical'), ' Surgery ');
      await tester.pump();
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();

      final result = _result<EmergencyAdvanceEditResult>(tester)!;
      expect(result.amount, 25000.5);
      expect(result.reason, 'Surgery');
      expect(result.remarks, '');
    });

    testWidgets(
      'the amount has a slider and quick picks up to what payroll can pay',
      (tester) async {
        await _open<EmergencyAdvanceEditResult>(
          tester,
          EmergencyAdvancePayoutEditModal(details: details()),
        );

        expect(find.byType(Slider), findsOneWidget);
        // Payroll is the route here: no advance limit card.
        expect(find.text('STILL AVAILABLE'), findsNothing);

        await tester.tap(find.widgetWithText(ChoiceChip, 'Max'));
        await tester.pump();
        expect(find.text('48500'), findsOneWidget);
        await tester.tap(find.text('Save Changes'));
        await tester.pumpAndSettle();

        expect(_result<EmergencyAdvanceEditResult>(tester)!.amount, 48500);
      },
    );

    testWidgets('an amount over what can be paid today needs a confirmation', (
      tester,
    ) async {
      await _open<EmergencyAdvanceEditResult>(
        tester,
        EmergencyAdvancePayoutEditModal(details: details()),
      );

      await tester.enterText(find.text('20000'), '60000');
      await tester.pump();

      expect(find.text('Record this amount anyway'), findsOneWidget);
      expect(_button(tester, 'Save Changes').onPressed, isNull);

      await tester.tap(find.text('Record this amount anyway'));
      await tester.pump();
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();

      final result = _result<EmergencyAdvanceEditResult>(tester)!;
      expect(result.amount, 60000.0);
      expect(result.acknowledgeOverCap, isTrue);
    });

    testWidgets('a record waiting for an advance shows the advance limit', (
      tester,
    ) async {
      await _open<EmergencyAdvanceEditResult>(
        tester,
        EmergencyAdvancePayoutEditModal(
          details: EmergencyAdvancePayoutDetail.fromJson(
            emergencyRecordJson(scenario: EmergencyScenario.needsAdvance),
          ),
        ),
      );

      expect(find.text('STILL AVAILABLE'), findsOneWidget);
      expect(find.text('Mess fooding estimated.'), findsOneWidget);
      expect(find.text('See the projected payslip'), findsOneWidget);
      // The 20,000 asked for is over the 15,000 the headroom allows today.
      expect(_button(tester, 'Save Changes').onPressed, isNull);

      await tester.enterText(find.text('20000'), '15000');
      await tester.pump();
      expect(_button(tester, 'Save Changes').onPressed, isNotNull);
    });

    testWidgets('an empty reason or a zero amount disables saving', (
      tester,
    ) async {
      await _open<EmergencyAdvanceEditResult>(
        tester,
        EmergencyAdvancePayoutEditModal(details: details()),
      );

      await tester.enterText(find.text('Medical'), '   ');
      await tester.pump();
      expect(_button(tester, 'Save Changes').onPressed, isNull);

      await tester.enterText(find.byType(TextField).at(1), 'Surgery');
      await tester.enterText(find.byType(TextField).first, '0');
      await tester.pump();
      expect(_button(tester, 'Save Changes').onPressed, isNull);
    });
  });

  group('edit: another pay period', () {
    const december = EmergencyAdvancePayPeriodOption(
      id: 27,
      periodName: 'December 2026',
    );

    Future<void> moveToDecember(
      WidgetTester tester,
      FakeEmergencyAdvanceRepository repository,
    ) async {
      repository.periodResults = const [emergencyPayPeriod, december];
      await _open<EmergencyAdvanceEditResult>(
        tester,
        EmergencyAdvancePayoutEditModal(
          details: EmergencyAdvancePayoutDetail.fromJson(emergencyRecordJson()),
        ),
        repository: repository,
      );
      await tester.tap(find.text('November 2026'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('December 2026'));
      await tester.pumpAndSettle();
    }

    testWidgets('asks about it for this record and starts the amount from it', (
      tester,
    ) async {
      final repository = FakeEmergencyAdvanceRepository();
      await moveToDecember(tester, repository);

      expect(repository.stateCalls.single['payPeriodId'], 27);
      expect(repository.stateCalls.single['recordId'], 8);
      expect(find.textContaining('Moving from November 2026'), findsOneWidget);
      expect(find.text('48500'), findsOneWidget);

      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();

      final result = _result<EmergencyAdvanceEditResult>(tester)!;
      expect(result.payPeriodId, 27);
      expect(result.amount, 48500);
      expect(result.acknowledgeOverCap, isFalse);
    });

    testWidgets('a blocked period cannot be moved to', (tester) async {
      final repository = _repositoryWith(
        creationStateJson(blockedReason: 'That salary has already been paid.'),
      );
      await moveToDecember(tester, repository);

      expect(
        find.text('The record cannot be moved to this period'),
        findsOneWidget,
      );
      expect(find.text('That salary has already been paid.'), findsOneWidget);
      expect(_button(tester, 'Save Changes').onPressed, isNull);
    });

    testWidgets('not for less than an advance taken over has paid out', (
      tester,
    ) async {
      final repository = _repositoryWith({
        ...creationStateJson(route: 'ADVANCE'),
        'adopt_advance': {
          'id': 7,
          'status': 'APPROVED',
          'status_display': 'Approved',
          'advance_amount': '30000.00',
          'disbursed_amount': '10000.00',
        },
      });
      await moveToDecember(tester, repository);

      await tester.enterText(find.text('48500'), '5000');
      await tester.pump();

      expect(find.textContaining('has already paid out'), findsOneWidget);
      expect(_button(tester, 'Save Changes').onPressed, isNull);
    });
  });

  group('raise a salary advance', () {
    EmergencyAdvancePayoutDetail details() =>
        EmergencyAdvancePayoutDetail.fromJson(
          emergencyRecordJson(scenario: EmergencyScenario.needsAdvance),
        );

    Widget modal(List<Map<String, Object?>> calls, {String? refusalText}) =>
        EmergencyAdvanceStartAdvanceModal(
          details: details(),
          onSubmit:
              ({required amount, required remarks, required submitNow}) async {
                calls.add({
                  'amount': amount,
                  'remarks': remarks,
                  'submitNow': submitNow,
                });
                return refusalText;
              },
        );

    testWidgets('prefills the request, reduced to the most that can be taken', (
      tester,
    ) async {
      await _open<bool>(tester, modal([]));

      expect(find.text('Raise Salary Advance'), findsOneWidget);
      // The request was for 20,000; the headroom allows 15,000.
      expect(find.text('15000'), findsOneWidget);
      expect(find.textContaining('so the amount was reduced'), findsOneWidget);
      expect(find.text('STILL AVAILABLE'), findsOneWidget);
      expect(find.text('Raise Advance'), findsOneWidget);
    });

    testWidgets('raises the advance - approved as it is raised - and closes', (
      tester,
    ) async {
      final calls = <Map<String, Object?>>[];
      await _open<bool>(tester, modal(calls));

      // An emergency skips the approval workflow: nothing to switch.
      expect(find.byType(Switch), findsNothing);
      expect(
        find.textContaining('approved as soon as it is raised'),
        findsOneWidget,
      );
      await tester.tap(find.text('Raise Advance'));
      await tester.pumpAndSettle();

      expect(calls.single, {
        'amount': 15000.0,
        'remarks': '',
        'submitNow': false,
      });
      expect(_result<bool>(tester), isTrue);
    });

    testWidgets('an amount over the limit cannot be raised', (tester) async {
      final calls = <Map<String, Object?>>[];
      await _open<bool>(tester, modal(calls));

      await tester.enterText(find.text('15000'), '16000');
      await tester.pump();

      expect(find.textContaining('At most'), findsWidgets);
      expect(_button(tester, 'Raise Advance').onPressed, isNull);
      expect(calls, isEmpty);
    });

    testWidgets('a refusal stays in the sheet', (tester) async {
      final calls = <Map<String, Object?>>[];
      await _open<bool>(
        tester,
        modal(calls, refusalText: 'No approval workflow is configured.'),
      );

      await tester.tap(find.text('Raise Advance'));
      await tester.pumpAndSettle();

      expect(find.text('No approval workflow is configured.'), findsOneWidget);
      expect(find.text('Raise Salary Advance'), findsOneWidget);
      expect(_result<bool>(tester), isNull);
    });
  });
}
