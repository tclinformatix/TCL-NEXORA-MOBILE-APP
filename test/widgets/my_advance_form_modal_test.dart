import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/salaryAdvance/salary_advance_details_models.dart';
import 'package:nexora/repositories/salaryAdvanceRepositories/my_advance_repository.dart';
import 'package:nexora/screens/salaryAdvance/modals/my_advance_form_modal.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/my_advance_fixtures.dart';

/// Hosts a button that opens [modal] as a bottom sheet and records what the
/// sheet pops with.
class _Host extends StatefulWidget {
  final Widget modal;

  const _Host({required this.modal});

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  Map<String, dynamic>? result;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ElevatedButton(
          onPressed: () async {
            final popped = await showModalBottomSheet<Map<String, dynamic>>(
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

Future<FakeMyAdvanceRepository> _open(
  WidgetTester tester,
  Widget modal, {
  FakeMyAdvanceRepository? repository,
}) async {
  tester.view.physicalSize = const Size(400, 3200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final repo = repository ?? FakeMyAdvanceRepository();
  await tester.pumpWidget(
    Provider<MyAdvanceRepository>.value(
      value: repo,
      child: ToastificationWrapper(
        child: MaterialApp(home: _Host(modal: modal)),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
  return repo;
}

Map<String, dynamic>? _result(WidgetTester tester) =>
    tester.state<_HostState>(find.byType(_Host)).result;

/// Opens the pay-period dropdown and taps [name].
Future<void> _pickPeriod(WidgetTester tester, String name) async {
  await tester.tap(find.text('Select Pay Period'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(name).last);
  await tester.pumpAndSettle();
}

void main() {
  group('create', () {
    testWidgets('has no company, employee or import controls', (tester) async {
      final repo = await _open(tester, const MyAdvanceFormModal(companyId: 7));

      expect(find.text('Request Salary Advance'), findsOneWidget);
      expect(find.byType(Switch), findsNothing);
      expect(find.textContaining('Employee'), findsNothing);
      // Pay periods are fetched for the employee's own company.
      expect(repo.payPeriodCompanyIds, [7]);
    });

    testWidgets('defaults the date to today and says it can\'t be in the '
        'future', (tester) async {
      await _open(tester, const MyAdvanceFormModal(companyId: 7));

      final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
      expect(find.text(today), findsOneWidget);
      expect(
        find.text('Advance date cannot be in the future.'),
        findsOneWidget,
      );
    });

    testWidgets('previews the monthly deduction', (tester) async {
      await _open(tester, const MyAdvanceFormModal(companyId: 7));

      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g. 40000'),
        '5000',
      );
      await tester.enterText(find.widgetWithText(TextFormField, '1'), '4');
      await tester.pumpAndSettle();

      expect(find.text('Monthly deduction: ৳1,250.00'), findsOneWidget);
    });

    testWidgets('refuses to save an incomplete request', (tester) async {
      await _open(tester, const MyAdvanceFormModal(companyId: 7));

      await tester.tap(find.text('Submit Request'));
      await tester.pumpAndSettle();

      // Still open, nothing popped.
      expect(find.text('Request Salary Advance'), findsOneWidget);
      expect(_result(tester), isNull);
      await tester.pumpAndSettle(const Duration(seconds: 6));
    });

    testWidgets('a valid request pops the body the backend expects', (
      tester,
    ) async {
      await _open(tester, const MyAdvanceFormModal(companyId: 7));

      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g. 40000'),
        '5000.50',
      );
      await _pickPeriod(tester, 'July 2027');
      await tester.enterText(
        find.widgetWithText(
          TextFormField,
          'Why are you requesting a salary advance?',
        ),
        '  Medical bills  ',
      );
      await tester.tap(find.text('Submit Request'));
      await tester.pumpAndSettle();

      final payload = _result(tester)!;
      expect(payload['advance_amount'], 5000.5);
      expect(
        payload['advance_date'],
        DateFormat('yyyy-MM-dd').format(DateTime.now()),
      );
      expect(payload['recovery_installments'], 1);
      expect(payload['recovery_start_period'], 37);
      expect(payload['reason'], 'Medical bills');
      expect(payload['remarks'], '');
      // The employee is always the caller: the backend sets it.
      expect(payload.containsKey('employee'), isFalse);
    });

    testWidgets('a period whose payroll is approved blocks the request and '
        'points to early payouts', (tester) async {
      await _open(tester, const MyAdvanceFormModal(companyId: 7));

      await _pickPeriod(tester, 'August 2027');

      expect(find.textContaining('already approved'), findsOneWidget);
      expect(find.text('Open My Early Payouts'), findsOneWidget);
      final submit = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Submit Request'),
      );
      expect(submit.onPressed, isNull);
    });
  });

  group('edit', () {
    final details = SalaryAdvanceDetailModel.fromJson(myAdvanceDetailsJson());

    testWidgets('prefills the Draft and offers Save Changes', (tester) async {
      await _open(
        tester,
        MyAdvanceFormModal(companyId: 7, initialDetails: details),
      );

      expect(find.text('Edit Advance Request'), findsOneWidget);
      expect(find.text('5000'), findsOneWidget);
      expect(find.text('2026-10-12'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('Personal financial requirements'), findsOneWidget);
      // Not in the loaded options, so it is shown from the advance itself.
      expect(find.text('November 2026'), findsOneWidget);
      expect(find.text('Save Changes'), findsOneWidget);
    });

    testWidgets('saves the same body, with the period it already had', (
      tester,
    ) async {
      await _open(
        tester,
        MyAdvanceFormModal(companyId: 7, initialDetails: details),
      );

      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();

      final payload = _result(tester)!;
      expect(payload['advance_amount'], 5000);
      expect(payload['advance_date'], '2026-10-12');
      expect(payload['recovery_installments'], 2);
      expect(payload['recovery_start_period'], 26);
      expect(payload['reason'], 'Personal financial requirements');
      expect(payload.containsKey('employee'), isFalse);
    });
  });
}
