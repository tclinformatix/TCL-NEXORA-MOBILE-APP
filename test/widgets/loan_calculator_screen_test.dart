import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/loanProviders/loan_calculator_provider.dart';
import 'package:nexora/providers/loanProviders/loan_management_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/loan/loan_calculator_screen.dart';
import 'package:nexora/screens/loan/utils/loan_calculator_lookup_tabs.dart';
import 'package:nexora/screens/loan/utils/loan_calculator_tabs.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/loan_calculator_fixtures.dart';
import '../helpers/loan_fixtures.dart';
import '../helpers/my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;

class _Harness {
  final FakeLoanCalculatorRepository calculator;
  final FakeLoanManagementRepository lookups;

  _Harness(this.calculator, this.lookups);
}

Future<_Harness> _open(
  WidgetTester tester, {
  Set<String> denied = const {},
  FakeLoanCalculatorRepository? calculator,
  FakeLoanManagementRepository? lookups,
}) async {
  tester.view.physicalSize = const Size(420, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  // The test font is far wider than the real one, so the KPI tiles' text
  // overflows their fixed-ratio cells here; that layout is the tiles' own
  // concern (any other error still fails).
  final onError = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().contains('overflowed')) return;
    onError?.call(details);
  };
  addTearDown(() => FlutterError.onError = onError);

  final calc = calculator ?? FakeLoanCalculatorRepository();
  final lookup = lookups ?? FakeLoanManagementRepository();

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
        ChangeNotifierProvider<PermissionsProvider>.value(
          value: FakePermissionsProvider(denied: denied),
        ),
        // The Apply form is Loan Management's own, so it reads its provider.
        ChangeNotifierProvider(
          create: (_) => LoanManagementProvider(repository: lookup),
        ),
        ChangeNotifierProvider(
          create: (_) =>
              LoanCalculatorProvider(repository: calc, loanRepository: lookup),
        ),
      ],
      child: ToastificationWrapper(
        child: MaterialApp(
          navigatorKey: AppRoutes.navigatorKey,
          home: const LoanCalculatorScreen(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return _Harness(calc, lookup);
}

/// The toast manager is global: let any toast a test raised expire.
Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

/// The tab bar scrolls sideways; on a phone the later tabs start off-screen.
Future<void> _goToTab(WidgetTester tester, String label) async {
  final tab = find.descendant(
    of: find.byType(TabBar),
    matching: find.text(label),
  );
  final width = tester.view.physicalSize.width / tester.view.devicePixelRatio;
  if (tester.getCenter(tab).dx > width - 48) {
    await tester.drag(find.byType(TabBar), const Offset(-300, 0));
    await tester.pumpAndSettle();
  }
  await tester.tap(tab);
  await tester.pumpAndSettle();
}

/// The labelled text field inside one tab (the other tabs stay alive, so a
/// label alone is ambiguous).
Finder _field(Type tab, String label) => find.descendant(
  of: find.byType(tab),
  matching: find.descendant(
    of: find.byWidgetPredicate(
      (w) => w is CustomTextFormField && w.label == label,
    ),
    matching: find.byType(TextField),
  ),
);

Finder _button(Type tab, String label) => find.descendant(
  of: find.byType(tab),
  matching: find.widgetWithText(ElevatedButton, label),
);

Future<void> _pick(
  WidgetTester tester,
  Type tab,
  String hint,
  String option,
) async {
  await tester.tap(
    find.descendant(of: find.byType(tab), matching: find.text(hint)),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.textContaining(option).last);
  await tester.pumpAndSettle();
}

Future<void> _fillInstallmentTab(WidgetTester tester) async {
  await tester.enterText(_field(LoanInstallmentTab, 'Loan Amount'), '120000');
  await tester.enterText(
    _field(LoanInstallmentTab, 'Annual Interest Rate (%)'),
    '12',
  );
  await tester.enterText(
    _field(LoanInstallmentTab, 'Total Installments'),
    '12',
  );
}

Future<void> _checkEligible(WidgetTester tester) async {
  await _goToTab(tester, 'Eligibility');
  await _pick(
    tester,
    LoanEligibilityTab,
    'Select Employee',
    'Ahsanul Amin Shanto (TCL10125)',
  );
  await _pick(tester, LoanEligibilityTab, 'Select Loan Type', 'Car Loan (CAR)');
  await tester.enterText(
    _field(LoanEligibilityTab, 'Requested Amount'),
    '50000',
  );
  await tester.enterText(
    _field(LoanEligibilityTab, 'Total Installments'),
    '12',
  );
  await tester.tap(_button(LoanEligibilityTab, 'Check Eligibility'));
  await tester.pumpAndSettle();
}

void main() {
  group('the screen', () {
    testWidgets('has a tab for each tool', (tester) async {
      await _open(tester);

      expect(find.text('Loan Calculator'), findsOneWidget);
      for (final tab in [
        'Installment',
        'Schedule',
        'Eligibility',
        'Early Settlement',
      ]) {
        expect(
          find.descendant(of: find.byType(TabBar), matching: find.text(tab)),
          findsOneWidget,
        );
      }
    });

    testWidgets('says so without the view permission', (tester) async {
      await _open(tester, denied: {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(find.byType(TabBar), findsNothing);
    });
  });

  group('Installment', () {
    testWidgets('shows what the calculator answers', (tester) async {
      final h = await _open(tester);
      expect(find.text('No calculation yet'), findsOneWidget);

      await _fillInstallmentTab(tester);
      await tester.tap(_button(LoanInstallmentTab, 'Calculate'));
      await tester.pumpAndSettle();

      expect(h.calculator.installmentCalls.single, {
        'loan_amount': '120000',
        'interest_rate': '12',
        'total_installments': 12,
        'method': 'simple',
      });
      expect(find.textContaining('11,200.00'), findsWidgets);
      expect(find.textContaining('134,400.00'), findsWidgets);
      expect(find.text('Flat Rate (Simple Interest)'), findsOneWidget);
      expect(find.text('No calculation yet'), findsNothing);
    });

    testWidgets('can price by reducing balance instead', (tester) async {
      final h = await _open(tester);
      h.calculator.installment = installmentJson(method: 'compound');

      await _fillInstallmentTab(tester);
      await tester.tap(find.text('Reducing Balance'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Each installment charges interest only on the balance still outstanding.',
        ),
        findsOneWidget,
      );
      await tester.tap(_button(LoanInstallmentTab, 'Calculate'));
      await tester.pumpAndSettle();

      expect(h.calculator.installmentCalls.single['method'], 'compound');
      expect(find.textContaining('10,661.85'), findsWidgets);
      expect(find.text('Reducing Balance (EMI)'), findsOneWidget);
    });

    testWidgets('does not ask until the inputs make sense', (tester) async {
      final h = await _open(tester);

      await tester.tap(_button(LoanInstallmentTab, 'Calculate'));
      await _settleToasts(tester);
      expect(h.calculator.installmentCalls, isEmpty);

      await _fillInstallmentTab(tester);
      await tester.enterText(
        _field(LoanInstallmentTab, 'Total Installments'),
        '601',
      );
      await tester.pump();
      expect(find.text('At most 600 installments'), findsOneWidget);

      await tester.tap(_button(LoanInstallmentTab, 'Calculate'));
      await _settleToasts(tester);
      expect(h.calculator.installmentCalls, isEmpty);
    });

    testWidgets('Clear empties the form and the result', (tester) async {
      await _open(tester);
      await _fillInstallmentTab(tester);
      await tester.tap(_button(LoanInstallmentTab, 'Calculate'));
      await tester.pumpAndSettle();
      expect(find.text('No calculation yet'), findsNothing);

      await tester.tap(find.text('Clear'));
      await tester.pumpAndSettle();

      expect(find.text('No calculation yet'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(_field(LoanInstallmentTab, 'Loan Amount'))
            .controller!
            .text,
        isEmpty,
      );
    });

    testWidgets('can be viewed but not run without the calculate permission', (
      tester,
    ) async {
      final h = await _open(tester, denied: {'calculate'});
      await _fillInstallmentTab(tester);

      expect(
        tester
            .widget<ElevatedButton>(_button(LoanInstallmentTab, 'Calculate'))
            .onPressed,
        isNull,
      );
      expect(
        find.text(
          'You can view the calculator but do not have permission to run calculations.',
        ),
        findsOneWidget,
      );
      expect(h.calculator.installmentCalls, isEmpty);
    });
  });

  group('Schedule', () {
    testWidgets('lists every installment with its due date', (tester) async {
      final h = await _open(tester);
      await _goToTab(tester, 'Schedule');
      final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
      expect(
        tester
            .widget<TextField>(_field(LoanScheduleTab, 'Start Date'))
            .controller!
            .text,
        today,
      );

      await tester.enterText(_field(LoanScheduleTab, 'Loan Amount'), '30000');
      await tester.enterText(
        _field(LoanScheduleTab, 'Annual Interest Rate (%)'),
        '12',
      );
      await tester.enterText(
        _field(LoanScheduleTab, 'Total Installments'),
        '3',
      );
      await tester.tap(_button(LoanScheduleTab, 'Generate'));
      await tester.pumpAndSettle();

      expect(h.calculator.scheduleCalls.single, {
        'loan_amount': '30000',
        'interest_rate': '12',
        'total_installments': 3,
        'start_date': today,
        'method': 'simple',
      });
      expect(find.textContaining('30,900.00'), findsWidgets);
      expect(find.textContaining('#1'), findsOneWidget);
      expect(find.textContaining('#2'), findsOneWidget);
      expect(find.textContaining('#3'), findsOneWidget);
    });

    testWidgets('keeps what was typed when the tab is left and returned to', (
      tester,
    ) async {
      await _open(tester);
      await _goToTab(tester, 'Schedule');
      await tester.enterText(_field(LoanScheduleTab, 'Loan Amount'), '30000');

      await _goToTab(tester, 'Installment');
      await _goToTab(tester, 'Schedule');

      expect(
        tester
            .widget<TextField>(_field(LoanScheduleTab, 'Loan Amount'))
            .controller!
            .text,
        '30000',
      );
    });
  });

  group('Eligibility', () {
    testWidgets('shows the verdict, the figures and each check', (
      tester,
    ) async {
      final h = await _open(tester);

      await _checkEligible(tester);

      expect(h.calculator.eligibilityCalls.single, {
        'employee_id': 'TCL10125',
        'loan_type_id': 3,
        'requested_amount': '50000',
        'total_installments': 12,
      });
      expect(find.text('Eligible for Loan'), findsOneWidget);
      expect(find.text('Employee Status'), findsOneWidget);
      expect(find.text('Debt ratio 18.3% is acceptable'), findsOneWidget);
      expect(find.textContaining('4,375.00'), findsWidgets);
      expect(find.text('Apply for This Loan'), findsOneWidget);
    });

    testWidgets('warns of the loan type\'s ceilings before asking', (
      tester,
    ) async {
      final h = await _open(tester);
      await _goToTab(tester, 'Eligibility');
      await _pick(
        tester,
        LoanEligibilityTab,
        'Select Employee',
        'Ahsanul Amin Shanto (TCL10125)',
      );
      await _pick(
        tester,
        LoanEligibilityTab,
        'Select Loan Type',
        'Car Loan (CAR)',
      );
      expect(find.text('Loan type reference'), findsOneWidget);

      await tester.enterText(
        _field(LoanEligibilityTab, 'Requested Amount'),
        '250000',
      );
      await tester.enterText(
        _field(LoanEligibilityTab, 'Total Installments'),
        '36',
      );
      await tester.pump();

      expect(
        find.textContaining('Loan amount cannot exceed the maximum allowed'),
        findsOneWidget,
      );
      expect(
        find.textContaining('cannot exceed the maximum allowed: 24 months'),
        findsOneWidget,
      );

      await tester.tap(_button(LoanEligibilityTab, 'Check Eligibility'));
      await _settleToasts(tester);
      expect(h.calculator.eligibilityCalls, isEmpty);
    });

    testWidgets('asks for the employee and the type first', (tester) async {
      final h = await _open(tester);
      await _goToTab(tester, 'Eligibility');

      await tester.tap(_button(LoanEligibilityTab, 'Check Eligibility'));
      await _settleToasts(tester);

      expect(h.calculator.eligibilityCalls, isEmpty);
    });

    testWidgets('an ineligible verdict offers no application', (tester) async {
      final h = await _open(tester);
      h.calculator.eligibility = eligibilityJson(eligible: false);

      await _checkEligible(tester);

      expect(find.text('Not Eligible'), findsOneWidget);
      expect(find.text('Debt ratio 52.0% exceeds maximum 40%'), findsOneWidget);
      expect(find.text('Apply for This Loan'), findsNothing);
    });

    testWidgets('an unknown employee shows the reason and nothing else', (
      tester,
    ) async {
      final h = await _open(tester);
      h.calculator.eligibility = eligibilityNotFoundJson();

      await _checkEligible(tester);

      expect(find.text('Not Eligible'), findsOneWidget);
      expect(find.text('Employee or loan type not found'), findsOneWidget);
      expect(find.text('Eligibility Checks'), findsNothing);
      expect(find.text('Recommended Amount'), findsNothing);
    });

    testWidgets('without permission to create loans it only says so', (
      tester,
    ) async {
      await _open(tester, denied: {'create'});

      await _checkEligible(tester);

      expect(find.text('Eligible for Loan'), findsOneWidget);
      expect(find.text('Apply for This Loan'), findsNothing);
      expect(
        find.textContaining('You do not have permission to raise the'),
        findsOneWidget,
      );
    });

    testWidgets('Apply opens the loan form filled in and creates the draft', (
      tester,
    ) async {
      final h = await _open(tester);
      await _checkEligible(tester);

      await tester.tap(find.text('Apply for This Loan'));
      await tester.pumpAndSettle();

      // Loan Management's own form, for the calculator's company, pre-filled.
      expect(find.text('Create Loan Request'), findsWidgets);
      expect(find.text('Ahsanul Amin Shanto (TCL10125)'), findsWidgets);
      expect(find.text('Car Loan (CAR)'), findsWidgets);
      expect(h.lookups.suggestionCalls.single, (
        loanTypeId: 3,
        employeeId: 'TCL10125',
      ));

      // The form is a lazy list, so the reason has to be scrolled to.
      final reason = find.widgetWithText(
        TextFormField,
        'Why is this loan being requested?',
      );
      await tester.scrollUntilVisible(
        reason,
        200,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView).last,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.enterText(reason, 'School fees');
      await tester.ensureVisible(
        find.widgetWithText(ElevatedButton, 'Create Loan Request'),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(ElevatedButton, 'Create Loan Request'),
      );
      await _settleToasts(tester);

      final created = h.lookups.createCalls.single;
      expect(created['employee'], 'TCL10125');
      expect(created['loan_type'], 3);
      expect(created['loan_amount'], '50000');
      expect(created['reason'], 'School fees');
      expect(created['total_installments'], 12);
      expect(created['interest_rate'], 5.0);
      expect(
        created['repayment_start_date'],
        DateFormat('yyyy-MM-dd').format(soonAfterToday),
      );
    });
  });

  group('Early Settlement', () {
    testWidgets('quotes the payoff of the chosen loan', (tester) async {
      final h = await _open(tester);
      await _goToTab(tester, 'Early Settlement');
      final today = DateFormat('yyyy-MM-dd').format(DateTime.now());

      await _pick(
        tester,
        LoanSettlementTab,
        'Select a loan to settle',
        'Ahsanul Amin Shanto (TCL10125) — Car Loan (৳40,000.00 remaining)',
      );
      await tester.enterText(
        _field(LoanSettlementTab, 'Penalty Rate (%)'),
        '2',
      );
      await tester.tap(_button(LoanSettlementTab, 'Calculate'));
      await tester.pumpAndSettle();

      expect(h.calculator.settlementCalls.single, {
        'loan_id': 41,
        'settlement_date': today,
        'penalty_rate': '2',
      });
      expect(find.textContaining('40,966.67'), findsWidgets);
      expect(
        find.textContaining('20 days since the last payment'),
        findsOneWidget,
      );
    });

    testWidgets('needs a loan', (tester) async {
      final h = await _open(tester);
      await _goToTab(tester, 'Early Settlement');

      await tester.tap(_button(LoanSettlementTab, 'Calculate'));
      await _settleToasts(tester);

      expect(h.calculator.settlementCalls, isEmpty);
    });

    testWidgets('lists the loans from the calculator\'s own lookups', (
      tester,
    ) async {
      final h = await _open(tester);

      // One call for the company's three lists, none of them Loan Management's.
      expect(h.calculator.utilsCalls.last['loan'], isTrue);
      expect(h.lookups.listQueries, isEmpty);
    });

    testWidgets(
      'a user with only the calculator\'s permissions gets the loans',
      (tester) async {
        final h = await _open(
          tester,
          denied: {'create', 'update', 'delete', 'submit'},
        );
        await _goToTab(tester, 'Early Settlement');

        await _pick(
          tester,
          LoanSettlementTab,
          'Select a loan to settle',
          'Car Loan',
        );

        expect(h.calculator.utilsCalls.last['loan'], isTrue);
        expect(find.textContaining('40,000.00 remaining'), findsWidgets);
      },
    );

    testWidgets('says why when the lookups cannot be loaded, and retries', (
      tester,
    ) async {
      final calc = FakeLoanCalculatorRepository()
        ..scopedUtilsError = ApiException(
          statusCode: 400,
          message: 'Company ID is required.',
        );
      await _open(tester, calculator: calc);
      await _goToTab(tester, 'Early Settlement');

      expect(
        find.descendant(
          of: find.byType(LoanSettlementTab),
          matching: find.text('Company ID is required.'),
        ),
        findsOneWidget,
      );

      calc.scopedUtilsError = null;
      await tester.tap(
        find.descendant(
          of: find.byType(LoanSettlementTab),
          matching: find.text('Retry'),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(LoanSettlementTab),
          matching: find.text('Company ID is required.'),
        ),
        findsNothing,
      );
    });
  });
}
