import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/loan/loan_details_models.dart';
import 'package:nexora/providers/loanProviders/loan_management_provider.dart';
import 'package:nexora/screens/loan/modals/loan_form_modal.dart';
import 'package:nexora/screens/loan/utils/loan_utils.dart';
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

Future<FakeLoanManagementRepository> _open(
  WidgetTester tester,
  Widget modal, {
  FakeLoanManagementRepository? repository,
}) async {
  tester.view.physicalSize = const Size(400, 4200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final repo = repository ?? FakeLoanManagementRepository();
  // The form reads its companies from the list screen's provider, which has
  // loaded them by the time anyone can press "create".
  final provider = LoanManagementProvider(repository: repo);
  await provider.fetchUtils();

  await tester.pumpWidget(
    ChangeNotifierProvider<LoanManagementProvider>.value(
      value: provider,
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

Future<void> _pick(WidgetTester tester, String hint, String option) async {
  await tester.tap(find.text(hint));
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

const _create = 'Create Loan Request';

void main() {
  final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
  final suggested = DateFormat('yyyy-MM-dd').format(soonAfterToday);

  group('create', () {
    testWidgets('asks for the company, the employee and the loan type', (
      tester,
    ) async {
      await _open(tester, const LoanFormModal(defaultCompanyId: 7));

      expect(find.text('Create Loan Request'), findsWidgets);
      expect(find.text('Tanvir Constructions'), findsOneWidget);
      expect(find.text('Select Employee'), findsOneWidget);
      expect(find.text('Select Loan Type'), findsOneWidget);
      expect(_text(tester, 'Loan Date'), today);
    });

    testWidgets('an employee and a type together ask when repayment could '
        'start', (tester) async {
      final repo = await _open(
        tester,
        const LoanFormModal(defaultCompanyId: 7),
      );

      await _pick(tester, 'Select Employee', 'Ahsanul Amin Shanto (TCL10125)');
      // One of the two is not enough to ask.
      expect(repo.suggestionCalls, isEmpty);

      await _pick(tester, 'Select Loan Type', 'Car Loan (CAR)');

      expect(repo.suggestionCalls.single, (
        loanTypeId: 3,
        employeeId: 'TCL10125',
      ));
      expect(_text(tester, 'Repayment Start Date'), suggested);
      expect(_text(tester, 'Interest Rate (%)'), '5');
      expect(find.text('Loan type reference'), findsOneWidget);
    });

    testWidgets('pops the request, with the employee and the type\'s rate', (
      tester,
    ) async {
      await _open(tester, const LoanFormModal(defaultCompanyId: 7));
      await _pick(tester, 'Select Employee', 'Ahsanul Amin Shanto (TCL10125)');
      await _pick(tester, 'Select Loan Type', 'Car Loan (CAR)');
      await tester.enterText(_field('Loan Amount'), '60000');
      await tester.enterText(_field('Total Installments'), '12');
      await tester.enterText(_field('Reason'), '  School fees  ');
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(ElevatedButton, _create));
      await tester.pumpAndSettle();

      expect(_result(tester), {
        'employee': 'TCL10125',
        'loan_type': 3,
        'loan_amount': '60000',
        'loan_date': today,
        'total_installments': 12,
        'interest_rate': 5.0,
        'reason': 'School fees',
        'remarks': '',
        'repayment_start_date': suggested,
      });
    });

    testWidgets('does not close without a reason; remarks are not one', (
      tester,
    ) async {
      await _open(tester, const LoanFormModal(defaultCompanyId: 7));
      await _pick(tester, 'Select Employee', 'Ahsanul Amin Shanto (TCL10125)');
      await _pick(tester, 'Select Loan Type', 'Car Loan (CAR)');
      await tester.enterText(_field('Loan Amount'), '60000');
      await tester.enterText(_field('Total Installments'), '12');
      await tester.enterText(_field('Remarks'), 'Urgent');
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(ElevatedButton, _create));
      await tester.pump();

      expect(_result(tester), isNull);
      expect(find.text('Select Employee'), findsNothing);

      await tester.pump(const Duration(seconds: 10));
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('warns about the type\'s ceiling before the server would', (
      tester,
    ) async {
      await _open(tester, const LoanFormModal(defaultCompanyId: 7));
      await _pick(tester, 'Select Loan Type', 'Car Loan (CAR)');

      await tester.enterText(_field('Loan Amount'), '250000');
      await tester.pumpAndSettle();

      expect(find.textContaining('cannot exceed the maximum'), findsOneWidget);
      expect(_submitEnabled(tester, _create), isFalse);
    });

    testWidgets('does not close while the employee is missing', (tester) async {
      await _open(tester, const LoanFormModal(defaultCompanyId: 7));
      await _pick(tester, 'Select Loan Type', 'Car Loan (CAR)');
      await tester.enterText(_field('Loan Amount'), '60000');
      await tester.enterText(_field('Total Installments'), '12');
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(ElevatedButton, _create));
      await tester.pump();

      expect(_result(tester), isNull);
      expect(find.text('Select Employee'), findsOneWidget);

      await tester.pump(const Duration(seconds: 10));
      await tester.pump(const Duration(seconds: 1));
    });
  });

  group('edit', () {
    final details = LoanDetailModel.fromJson(
      loanDetailsJson(id: 41, reason: 'Commute to work'),
    );

    testWidgets('keeps the employee fixed and opens with the saved terms', (
      tester,
    ) async {
      final repo = await _open(
        tester,
        LoanFormModal(defaultCompanyId: 7, initialDetails: details),
      );

      expect(find.text('Edit Loan Request'), findsOneWidget);
      // No company to choose when editing.
      expect(find.text('Tanvir Constructions'), findsNothing);
      expect(find.text('Ahsanul Amin Shanto (TCL10125)'), findsOneWidget);
      expect(_text(tester, 'Loan Amount'), '60000');
      expect(_text(tester, 'Total Installments'), '12');
      expect(_text(tester, 'Repayment Start Date'), '2026-11-01');
      expect(_text(tester, 'Reason'), 'Commute to work');
      expect(_text(tester, 'Remarks'), 'For the commute');
      expect(repo.suggestionCalls, isEmpty);
    });

    testWidgets('a draft saved without a reason needs one to be saved again', (
      tester,
    ) async {
      await _open(
        tester,
        LoanFormModal(
          defaultCompanyId: 7,
          initialDetails: LoanDetailModel.fromJson(loanDetailsJson(id: 41)),
        ),
      );
      final update = find.widgetWithText(ElevatedButton, 'Update Loan Request');

      await tester.tap(update);
      await tester.pump();
      expect(_result(tester), isNull);
      await tester.pump(const Duration(seconds: 10));
      await tester.pump(const Duration(seconds: 1));

      await tester.enterText(_field('Reason'), 'Commute to work');
      await tester.pumpAndSettle();
      await tester.tap(update);
      await tester.pumpAndSettle();

      expect(_result(tester)!['reason'], 'Commute to work');
    });

    testWidgets('saves the loan type and terms, not the employee or the '
        'rate', (tester) async {
      final repo = await _open(
        tester,
        LoanFormModal(defaultCompanyId: 7, initialDetails: details),
      );

      await tester.enterText(_field('Loan Amount'), '45000');
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(ElevatedButton, 'Update Loan Request'),
      );
      await tester.pumpAndSettle();

      expect(_result(tester), {
        'loan_type': 3,
        'loan_amount': '45000',
        'loan_date': '2026-10-01',
        'total_installments': 12,
        'reason': 'Commute to work',
        'remarks': 'For the commute',
        'repayment_start_date': '2026-11-01',
      });
      expect(repo.suggestionCalls, isEmpty);
    });
  });

  group('seeded from the calculator', () {
    const seed = LoanFormSeed(
      employeeId: 'TCL10125',
      employeeName: 'Ahsanul Amin Shanto',
      loanTypeId: 3,
      amount: '50000',
      installments: 12,
    );

    testWidgets('opens filled in, without asking for the company', (
      tester,
    ) async {
      final repo = await _open(
        tester,
        const LoanFormModal(defaultCompanyId: 7, seed: seed),
      );

      expect(find.text('Tanvir Constructions'), findsNothing);
      expect(find.text('Ahsanul Amin Shanto (TCL10125)'), findsOneWidget);
      expect(find.text('Car Loan (CAR)'), findsOneWidget);
      expect(_text(tester, 'Loan Amount'), '50000');
      expect(_text(tester, 'Total Installments'), '12');
      // What picking the type and the employee by hand would have filled in.
      expect(_text(tester, 'Interest Rate (%)'), '5');
      expect(_text(tester, 'Repayment Start Date'), suggested);
      expect(repo.suggestionCalls.single, (
        loanTypeId: 3,
        employeeId: 'TCL10125',
      ));
    });

    testWidgets('pops the request like any create', (tester) async {
      await _open(tester, const LoanFormModal(defaultCompanyId: 7, seed: seed));
      // The calculator has no reason to carry over, so it is still to be typed.
      await tester.enterText(_field('Reason'), 'School fees');
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(ElevatedButton, _create));
      await tester.pumpAndSettle();

      final result = _result(tester)!;
      expect(result['employee'], 'TCL10125');
      expect(result['loan_type'], 3);
      expect(result['loan_amount'], '50000');
      expect(result['total_installments'], 12);
      expect(result['interest_rate'], 5.0);
      expect(result['repayment_start_date'], suggested);
    });
  });
}
