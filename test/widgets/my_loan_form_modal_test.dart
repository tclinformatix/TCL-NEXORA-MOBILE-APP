import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/loan/loan_details_models.dart';
import 'package:nexora/repositories/loanRepositories/my_loan_repository.dart';
import 'package:nexora/screens/loan/modals/my_loan_form_modal.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/loan_fixtures.dart';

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

Future<FakeMyLoanRepository> _open(
  WidgetTester tester,
  Widget modal, {
  FakeMyLoanRepository? repository,
}) async {
  // Forms are SliverLists: a field below the fold isn't built at all.
  tester.view.physicalSize = const Size(400, 4200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final repo = repository ?? FakeMyLoanRepository();
  await tester.pumpWidget(
    Provider<MyLoanRepository>.value(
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

/// Opens the loan-type dropdown and taps [name].
Future<void> _pickType(WidgetTester tester, String name) async {
  await tester.tap(find.text('Select Loan Type'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(name).last);
  await tester.pumpAndSettle();
}

const _create = 'Create Loan Request';

void main() {
  final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
  final suggested = DateFormat('yyyy-MM-dd').format(soonAfterToday);

  group('create', () {
    testWidgets('has no company or employee to pick, and loads its own '
        'company\'s loan types', (tester) async {
      final repo = await _open(tester, const MyLoanFormModal(companyId: 7));

      expect(find.text('Apply for a Loan'), findsOneWidget);
      expect(find.textContaining('Employee'), findsNothing);
      expect(find.textContaining('Company'), findsNothing);
      expect(repo.loanTypeCompanyIds, [7]);
    });

    testWidgets('defaults the loan date to today', (tester) async {
      await _open(tester, const MyLoanFormModal(companyId: 7));

      expect(_text(tester, 'Loan Date'), today);
    });

    testWidgets('picking a type shows its parameters, sets the rate and '
        'suggests when to start', (tester) async {
      final repo = await _open(tester, const MyLoanFormModal(companyId: 7));
      expect(find.text('Loan type reference'), findsNothing);

      await _pickType(tester, 'Car Loan (CAR)');

      expect(find.text('Loan type reference'), findsOneWidget);
      expect(find.text('৳100,000.00'), findsOneWidget);
      expect(find.text('24 months'), findsOneWidget);
      expect(_text(tester, 'Interest Rate (%)'), '5');
      expect(repo.suggestionCalls, [3]);
      expect(_text(tester, 'Repayment Start Date'), suggested);
    });

    testWidgets('a percentage-of-salary type says the ceiling is the '
        'server\'s to work out', (tester) async {
      await _open(tester, const MyLoanFormModal(companyId: 7));

      await _pickType(tester, 'Salary Loan (SAL)');

      expect(find.text('Based on salary'), findsOneWidget);
      // ...so a huge amount is not refused client-side.
      await tester.enterText(_field('Loan Amount'), '99999999');
      await tester.pumpAndSettle();
      expect(find.textContaining('cannot exceed'), findsNothing);
    });

    testWidgets('an amount over the ceiling is flagged and blocks the '
        'button', (tester) async {
      await _open(tester, const MyLoanFormModal(companyId: 7));
      await _pickType(tester, 'Car Loan (CAR)');

      await tester.enterText(_field('Loan Amount'), '150000');
      await tester.pumpAndSettle();

      expect(
        find.text('Loan amount cannot exceed the maximum allowed: ৳100,000.00'),
        findsOneWidget,
      );
      expect(_submitEnabled(tester, _create), isFalse);

      await tester.enterText(_field('Loan Amount'), '100000');
      await tester.pumpAndSettle();

      expect(find.textContaining('cannot exceed'), findsNothing);
      expect(_submitEnabled(tester, _create), isTrue);
    });

    testWidgets('installments over the tenure are flagged', (tester) async {
      await _open(tester, const MyLoanFormModal(companyId: 7));
      await _pickType(tester, 'Car Loan (CAR)');

      await tester.enterText(_field('Total Installments'), '30');
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Total installments cannot exceed the maximum allowed: 24 months',
        ),
        findsOneWidget,
      );
      expect(_submitEnabled(tester, _create), isFalse);
    });

    testWidgets('previews the monthly installment', (tester) async {
      await _open(tester, const MyLoanFormModal(companyId: 7));
      await _pickType(tester, 'Car Loan (CAR)');

      await tester.enterText(_field('Loan Amount'), '60000');
      await tester.enterText(_field('Total Installments'), '12');
      await tester.pumpAndSettle();

      // 60,000 + 5% interest over 12 months.
      expect(
        find.text('Estimated installment: ৳5,250.00 / month'),
        findsOneWidget,
      );
    });

    testWidgets('pops the request for the caller', (tester) async {
      await _open(tester, const MyLoanFormModal(companyId: 7));
      await _pickType(tester, 'Car Loan (CAR)');
      await tester.enterText(_field('Loan Amount'), '60000');
      await tester.enterText(_field('Total Installments'), '12');
      await tester.enterText(_field('Reason'), '  For the commute  ');
      await tester.pumpAndSettle();

      await tester.tap(find.text(_create));
      await tester.pumpAndSettle();

      expect(_result(tester), {
        'loan_type': 3,
        'loan_amount': '60000',
        'loan_date': today,
        'total_installments': 12,
        'interest_rate': 5.0,
        'reason': 'For the commute',
        'repayment_start_date': suggested,
      });
    });

    testWidgets('does not close without a reason, and spaces are not one', (
      tester,
    ) async {
      await _open(tester, const MyLoanFormModal(companyId: 7));
      await _pickType(tester, 'Car Loan (CAR)');
      await tester.enterText(_field('Loan Amount'), '60000');
      await tester.enterText(_field('Total Installments'), '12');
      await tester.enterText(_field('Reason'), '   ');
      await tester.pumpAndSettle();
      // The employee's form asks for a reason only, not for remarks too.
      expect(_field('Remarks'), findsNothing);

      await tester.tap(find.text(_create));
      await tester.pump();

      expect(find.text('Apply for a Loan'), findsOneWidget);
      expect(_result(tester), isNull);

      await tester.pump(const Duration(seconds: 10));
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('does not close while something required is missing', (
      tester,
    ) async {
      await _open(tester, const MyLoanFormModal(companyId: 7));
      await _pickType(tester, 'Car Loan (CAR)');
      await tester.enterText(_field('Loan Amount'), '60000');
      await tester.pumpAndSettle();

      // No installments yet.
      await tester.tap(find.text(_create));
      await tester.pump();

      expect(find.text('Apply for a Loan'), findsOneWidget);
      expect(_result(tester), isNull);

      // Let the warning toast expire (the toast manager is global).
      await tester.pump(const Duration(seconds: 10));
      await tester.pump(const Duration(seconds: 1));
    });
  });

  group('edit', () {
    final details = LoanDetailModel.fromJson(
      loanDetailsJson(id: 55, installments: 12, reason: 'Commute to work'),
    );

    testWidgets('opens with the saved terms', (tester) async {
      await _open(
        tester,
        MyLoanFormModal(companyId: 7, initialDetails: details),
      );

      expect(find.text('Edit Loan Request'), findsOneWidget);
      expect(_text(tester, 'Loan Amount'), '60000');
      expect(_text(tester, 'Total Installments'), '12');
      expect(_text(tester, 'Loan Date'), '2026-10-01');
      expect(_text(tester, 'Repayment Start Date'), '2026-11-01');
      expect(_text(tester, 'Interest Rate (%)'), '5');
      expect(_text(tester, 'Reason'), 'Commute to work');
      // The saved type shows even before the list says anything about it.
      expect(find.text('Car Loan (CAR)'), findsOneWidget);
    });

    testWidgets('a repayment start before the loan date is flagged', (
      tester,
    ) async {
      final backdated = LoanDetailModel.fromJson({
        ...loanDetailsJson(id: 55),
        'repayment_start_date': '2026-09-01',
      });
      await _open(
        tester,
        MyLoanFormModal(companyId: 7, initialDetails: backdated),
      );

      expect(
        find.text('Repayment start date cannot be before the loan date.'),
        findsOneWidget,
      );
      expect(_submitEnabled(tester, 'Save Changes'), isFalse);
    });

    testWidgets('does not ask for a new suggestion, and saves the changes', (
      tester,
    ) async {
      final repo = await _open(
        tester,
        MyLoanFormModal(companyId: 7, initialDetails: details),
      );

      await tester.enterText(_field('Loan Amount'), '45000');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();

      expect(repo.suggestionCalls, isEmpty);
      expect(_result(tester), {
        'loan_type': 3,
        'loan_amount': '45000',
        'loan_date': '2026-10-01',
        'total_installments': 12,
        'interest_rate': 5.0,
        'reason': 'Commute to work',
        'repayment_start_date': '2026-11-01',
      });
    });
  });
}
