import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/salaryAdvance/salary_advance_details_models.dart';
import 'package:nexora/repositories/salaryAdvanceRepositories/my_advance_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/salaryAdvance/modals/my_advance_form_modal.dart';
import 'package:nexora/screens/salaryAdvance/utils/early_payout_prefill.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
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

/// Every route the form pushed (name and arguments) — the early payout one.
final List<RouteSettings> _pushed = [];

Future<FakeMyAdvanceRepository> _open(
  WidgetTester tester,
  Widget modal, {
  FakeMyAdvanceRepository? repository,
}) async {
  tester.view.physicalSize = const Size(400, 4200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  _pushed.clear();

  final repo = repository ?? FakeMyAdvanceRepository();
  await tester.pumpWidget(
    Provider<MyAdvanceRepository>.value(
      value: repo,
      child: ToastificationWrapper(
        child: MaterialApp(
          navigatorKey: AppRoutes.navigatorKey,
          home: _Host(modal: modal),
          onGenerateRoute: (settings) {
            _pushed.add(settings);
            return MaterialPageRoute(
              settings: settings,
              builder: (_) => Text('route:${settings.name}'),
            );
          },
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
  return repo;
}

Map<String, dynamic>? _result(WidgetTester tester) =>
    tester.state<_HostState>(find.byType(_Host)).result;

/// The text field of the [CustomTextFormField] with this label.
Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is CustomTextFormField && w.label == label,
  ),
  matching: find.byType(TextField),
);

String _text(WidgetTester tester, String label) =>
    tester.widget<TextField>(_field(label)).controller!.text;

bool _submitEnabled(WidgetTester tester, String label) =>
    tester
        .widget<ElevatedButton>(find.widgetWithText(ElevatedButton, label))
        .onPressed !=
    null;

/// Opens the pay-period dropdown and taps [name].
Future<void> _pickPeriod(WidgetTester tester, String name) async {
  await tester.tap(find.text('Select Pay Period'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(name).last);
  await tester.pumpAndSettle();
}

void main() {
  group('create', () {
    testWidgets('has no company, employee or installment controls', (
      tester,
    ) async {
      final repo = await _open(tester, const MyAdvanceFormModal(companyId: 7));

      expect(find.text('Request Salary Advance'), findsOneWidget);
      expect(find.byType(Switch), findsNothing);
      expect(find.textContaining('Employee'), findsNothing);
      // An advance is repaid from one salary: there is no installment count
      // and no loan installment choice (that is HR's).
      expect(_field('Recovery Installments'), findsNothing);
      expect(find.textContaining('Loan installments'), findsNothing);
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

    testWidgets('asks to choose the pay period before it shows a limit', (
      tester,
    ) async {
      final repo = await _open(tester, const MyAdvanceFormModal(companyId: 7));

      expect(
        find.textContaining('Choose the pay period the advance is repaid'),
        findsOneWidget,
      );
      expect(repo.headroomCalls, isEmpty);
    });

    testWidgets('picking a period asks for the headroom and shows the limit', (
      tester,
    ) async {
      final repo = await _open(tester, const MyAdvanceFormModal(companyId: 7));

      await _pickPeriod(tester, 'July 2027');

      expect(repo.headroomCalls, [(payPeriodId: 37, excludeAdvanceId: null)]);
      expect(find.text('YOU CAN REQUEST'), findsOneWidget);
      expect(find.text('up to ৳26,500.00'), findsOneWidget);
      expect(find.textContaining('limited by net pay'), findsOneWidget);
    });

    testWidgets('an amount over the limit is flagged and blocks submit', (
      tester,
    ) async {
      await _open(tester, const MyAdvanceFormModal(companyId: 7));
      await _pickPeriod(tester, 'July 2027');

      await tester.enterText(_field('Advance Amount'), '30000');
      await tester.pumpAndSettle();

      expect(
        find.textContaining('limited by projected net pay'),
        findsOneWidget,
      );
      expect(_submitEnabled(tester, 'Submit Request'), isFalse);

      await tester.enterText(_field('Advance Amount'), '26500');
      await tester.pumpAndSettle();

      expect(find.textContaining('limited by projected net pay'), findsNothing);
      expect(_submitEnabled(tester, 'Submit Request'), isTrue);
    });

    testWidgets('Max fills the limit', (tester) async {
      await _open(tester, const MyAdvanceFormModal(companyId: 7));
      await _pickPeriod(tester, 'July 2027');

      await tester.tap(find.text('Max'));
      await tester.pumpAndSettle();

      expect(_text(tester, 'Advance Amount'), '26500');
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

      await _pickPeriod(tester, 'July 2027');
      await tester.enterText(_field('Advance Amount'), '5000.50');
      await tester.enterText(_field('Reason'), '  Medical bills  ');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Submit Request'));
      await tester.pumpAndSettle();

      final payload = _result(tester)!;
      expect(payload['advance_amount'], 5000.5);
      expect(
        payload['advance_date'],
        DateFormat('yyyy-MM-dd').format(DateTime.now()),
      );
      // One salary, always.
      expect(payload['recovery_installments'], 1);
      expect(payload['recovery_start_period'], 37);
      expect(payload['reason'], 'Medical bills');
      expect(payload['remarks'], '');
      // The employee is always the caller: the backend sets it. Loan
      // installment choices are HR's, and the server refuses them here.
      expect(payload.containsKey('employee'), isFalse);
      expect(payload.containsKey('loan_adjustments'), isFalse);
    });

    testWidgets('a period whose payroll is approved blocks the request and '
        'offers the early payout', (tester) async {
      final repo = await _open(tester, const MyAdvanceFormModal(companyId: 7));

      await _pickPeriod(tester, 'August 2027');

      expect(find.text('August 2027 is already approved'), findsOneWidget);
      expect(find.text('Request Early Payout'), findsOneWidget);
      // Asked anyway: the answer decides whether this notice is the right one.
      expect(repo.headroomCalls, hasLength(1));
      expect(_submitEnabled(tester, 'Submit Request'), isFalse);
      expect(find.text('Max'), findsNothing);
    });

    testWidgets('an approved period whose salary cannot be paid says why '
        'instead of offering an early payout', (tester) async {
      final repo = FakeMyAdvanceRepository()
        ..headroom = {
          'scenario': 'BLOCKED',
          'reason': 'The salary for August 2027 has already been paid.',
          'headroom': null,
          'projection': <String, dynamic>{},
        };
      await _open(
        tester,
        const MyAdvanceFormModal(companyId: 7),
        repository: repo,
      );

      await _pickPeriod(tester, 'August 2027');

      expect(
        find.text('No advance is possible for this period'),
        findsOneWidget,
      );
      expect(
        find.text('The salary for August 2027 has already been paid.'),
        findsOneWidget,
      );
      expect(find.textContaining('is already approved'), findsNothing);
      expect(find.text('Request Early Payout'), findsNothing);
      expect(_submitEnabled(tester, 'Submit Request'), isFalse);
    });

    testWidgets('Request Early Payout opens My Early Payouts pre-filled with '
        'the approved run and what was typed', (tester) async {
      await _open(tester, const MyAdvanceFormModal(companyId: 7));

      await tester.enterText(_field('Reason'), ' Medical bills ');
      await tester.enterText(_field('Remarks'), 'Urgent');
      await _pickPeriod(tester, 'August 2027');
      await tester.tap(find.text('Request Early Payout'));
      await tester.pumpAndSettle();

      final route = _pushed.last;
      expect(route.name, AppRoutes.myEarlyPayouts);
      final prefill = route.arguments as EarlyPayoutPrefill;
      expect(prefill.payrollRunId, 14);
      expect(prefill.companyId, 7);
      expect(prefill.periodName, 'August 2027');
      expect(prefill.reason, 'Medical bills');
      expect(prefill.remarks, 'Urgent');
      // A self-service request has no employee to name.
      expect(prefill.employeeId, isNull);
    });

    testWidgets('a headroom that says early payout offers it with the run it '
        'reports', (tester) async {
      final repo = FakeMyAdvanceRepository()
        ..headroom = {
          'scenario': 'EARLY_PAYOUT',
          'reason': 'Payroll for this period is approved.',
          'headroom': null,
          'projection': {
            'payroll_run': {'id': 21},
          },
        };
      await _open(
        tester,
        const MyAdvanceFormModal(companyId: 7),
        repository: repo,
      );

      await _pickPeriod(tester, 'July 2027');

      expect(find.text('July 2027 is already approved'), findsOneWidget);
      expect(_submitEnabled(tester, 'Submit Request'), isFalse);
      await tester.tap(find.text('Request Early Payout'));
      await tester.pumpAndSettle();
      expect((_pushed.last.arguments as EarlyPayoutPrefill).payrollRunId, 21);
    });

    testWidgets('a period that cannot take an advance shows why and blocks '
        'submit', (tester) async {
      final repo = FakeMyAdvanceRepository()
        ..headroom = {
          'scenario': 'INVALID_PERIOD',
          'reason': 'Choose a later period.',
          'headroom': null,
        };
      await _open(
        tester,
        const MyAdvanceFormModal(companyId: 7),
        repository: repo,
      );

      await _pickPeriod(tester, 'July 2027');

      expect(find.text('This period cannot take an advance'), findsOneWidget);
      expect(find.text('Choose a later period.'), findsOneWidget);
      expect(_submitEnabled(tester, 'Submit Request'), isFalse);
      expect(find.text('Request Early Payout'), findsNothing);
    });

    testWidgets('a failed projection says so and can be retried; it does not '
        'lock the form', (tester) async {
      final repo = FakeMyAdvanceRepository()
        ..headroomError = apiError('Payroll is busy.');
      await _open(
        tester,
        const MyAdvanceFormModal(companyId: 7),
        repository: repo,
      );

      await _pickPeriod(tester, 'July 2027');

      expect(find.text('Could not work out the advance limit'), findsOneWidget);
      expect(find.text('Payroll is busy.'), findsOneWidget);
      // The server enforces the caps, so the form doesn't second-guess it.
      expect(_submitEnabled(tester, 'Submit Request'), isTrue);

      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(repo.headroomCalls, hasLength(2));
      expect(find.text('YOU CAN REQUEST'), findsOneWidget);
    });
  });

  group('edit', () {
    // Raised before advances became single-period: two installments.
    final details = SalaryAdvanceDetailModel.fromJson(myAdvanceDetailsJson());

    testWidgets('prefills the Draft and offers Save Changes', (tester) async {
      await _open(
        tester,
        MyAdvanceFormModal(companyId: 7, initialDetails: details),
      );

      expect(find.text('Edit Advance Request'), findsOneWidget);
      expect(find.text('5000'), findsOneWidget);
      expect(find.text('2026-10-12'), findsOneWidget);
      expect(find.text('Personal financial requirements'), findsOneWidget);
      // Not in the loaded options, so it is shown from the advance itself.
      expect(find.text('November 2026'), findsOneWidget);
      expect(find.text('Save Changes'), findsOneWidget);
      expect(_field('Recovery Installments'), findsNothing);
    });

    testWidgets('explains that a draft raised with installments is switched '
        'to a single period', (tester) async {
      await _open(
        tester,
        MyAdvanceFormModal(companyId: 7, initialDetails: details),
      );

      expect(find.textContaining('raised over 2 installments'), findsOneWidget);
    });

    testWidgets('asks for the headroom without the draft itself', (
      tester,
    ) async {
      final repo = await _open(
        tester,
        MyAdvanceFormModal(companyId: 7, initialDetails: details),
      );

      expect(repo.headroomCalls, [(payPeriodId: 26, excludeAdvanceId: 105)]);
      expect(find.text('up to ৳26,500.00'), findsOneWidget);
    });

    testWidgets('saves the body as a single period, with the period it already '
        'had', (tester) async {
      await _open(
        tester,
        MyAdvanceFormModal(companyId: 7, initialDetails: details),
      );

      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();

      final payload = _result(tester)!;
      expect(payload['advance_amount'], 5000);
      expect(payload['advance_date'], '2026-10-12');
      // Saving switches a legacy installment draft to one salary.
      expect(payload['recovery_installments'], 1);
      expect(payload['recovery_start_period'], 26);
      expect(payload['reason'], 'Personal financial requirements');
      expect(payload.containsKey('employee'), isFalse);
      expect(payload.containsKey('loan_adjustments'), isFalse);
    });
  });
}
