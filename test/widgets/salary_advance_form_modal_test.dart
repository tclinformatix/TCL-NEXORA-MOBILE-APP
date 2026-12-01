import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/salaryAdvance/emergency_advance_payout_models.dart';
import 'package:nexora/models/salaryAdvance/salary_advance_details_models.dart';
import 'package:nexora/models/salaryAdvance/salary_advance_management_models.dart';
import 'package:nexora/models/utils_paginated_list_model.dart';
import 'package:nexora/providers/salaryAdvanceProviders/salary_advance_management_provider.dart';
import 'package:nexora/repositories/salaryAdvanceRepositories/salary_advance_management_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/salaryAdvance/modals/salary_advance_form_modal.dart';
import 'package:nexora/screens/salaryAdvance/utils/early_payout_prefill.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

final _company = SalaryAdvanceCompanyModel(id: 1, name: 'Test Company');

final _employee = SalaryAdvanceEmployeeOptionModel(
  employeeId: 'TCL10126',
  firstName: 'Syed',
  middleName: 'Saurav',
  lastName: 'Niloy',
);

/// The carried-forward deductions the fake employee starts the period with.
const _arrears = [
  {
    'run': 21,
    'key': 'Outstanding Advance Recovery',
    'source': 'ADVANCE:12',
    'amount': 1500.0,
    'period_name': 'May 2027',
  },
  {
    'run': 22,
    'key': 'Outstanding Monthly Tax Deduction',
    'source': '',
    'amount': 800.0,
    'period_name': 'June 2027',
  },
];

/// What `advance-headroom/` answers for a pay period, given the installment
/// choices the form sent (`[{loan, amount}]`) and the outstandings it left out
/// (`[{run, key, source}]`). With [withOutstandings] the answer lists [_arrears].
Map<String, dynamic> _headroomJson(
  int periodId,
  List<Map<String, dynamic>>? adjustments, {
  List<Map<String, dynamic>>? skips,
  bool withOutstandings = false,
}) {
  if (periodId == 39) {
    return {
      'scenario': 'INVALID_PERIOD',
      'reason': 'Choose a later period.',
      'headroom': null,
    };
  }
  final skipsCarLoan = (adjustments ?? const []).any(
    (a) => a['loan'] == 7 && a['amount'] == 0,
  );
  bool isSkipped(Map<String, dynamic> item) => (skips ?? const []).any(
    (s) => s['run'] == item['run'] && s['key'] == item['key'],
  );
  final skippedTotal = [
    for (final item in _arrears)
      if (withOutstandings && isSkipped(item)) item['amount'] as double,
  ].fold<double>(0, (a, b) => a + b);
  return {
    'scenario': 'NORMAL',
    'reason': null,
    'headroom': {
      if (withOutstandings)
        'outstandings': [
          for (final item in _arrears) {...item, 'skipped': isSkipped(item)},
        ],
      'basic_cap': 40000.0,
      'same_period_advances': 10000.0,
      'basic_headroom': 30000.0,
      'projected_net': skipsCarLoan ? 33000.0 : 28500.0,
      'pending_same_period_advances': 2000.0,
      'carried_forward': 0.0,
      'net_cap': skipsCarLoan ? 31000.0 : 26500.0,
      // Skipping the car loan's installment frees up the salary.
      'max_requestable': (skipsCarLoan ? 30000.0 : 26500.0) + skippedTotal,
      'binding_constraint': skipsCarLoan ? 'BASIC' : 'NET',
      'loans': [
        {
          'id': 7,
          'name': 'Car Loan',
          'scheduled_amount': 3000.0,
          'remaining_balance': 12000.0,
          'adjusted_amount': skipsCarLoan ? 0.0 : null,
          'other_adjustment': null,
        },
      ],
    },
    'projection': {'assumptions': <dynamic>[], 'warnings': <dynamic>[]},
  };
}

class _FakeRepository implements SalaryAdvanceManagementRepository {
  /// The employee ids the pay periods were requested for (null = company-wide).
  final List<String?> payPeriodEmployeeIds = [];

  /// Every `advance-headroom/` request the form made.
  final List<Map<String, dynamic>> headroomCalls = [];

  /// Fail the next headroom request with this message.
  String? failNextHeadroom;

  /// The headroom lists the employee's carried-forward deductions.
  bool withOutstandings = false;

  /// The approved period's headroom answers `BLOCKED` instead of `EARLY_PAYOUT`.
  bool approvedPeriodBlocked = false;

  @override
  Future<SalaryAdvanceUtilsResponse> fetchUtils({
    bool static_ = false,
    int? companyId,
    bool employee = false,
    String? employeeSearch,
    Map<String, dynamic>? employeePageParams,
    bool payPeriod = false,
    String? payPeriodSearch,
    String? employeeId,
    Map<String, dynamic>? payPeriodPageParams,
    bool allPayPeriods = false,
  }) async {
    if (payPeriod) payPeriodEmployeeIds.add(employeeId);
    return SalaryAdvanceUtilsResponse(
      companies: static_ ? [_company] : const [],
      status: const {},
      employees: employee
          ? UtilsPaginatedList(count: 1, next: null, results: [_employee])
          : null,
      payPeriods: payPeriod
          ? UtilsPaginatedList(
              count: 3,
              next: null,
              results: [
                SalaryAdvancePayPeriodModel(id: 37, periodName: 'July 2027'),
                SalaryAdvancePayPeriodModel(
                  id: 38,
                  periodName: 'August 2027',
                  // Only judged per employee: this one's payroll is approved.
                  approvedPayrollRunId: employeeId == null ? null : 14,
                ),
                SalaryAdvancePayPeriodModel(
                  id: 39,
                  periodName: 'September 2027',
                ),
              ],
            )
          : null,
    );
  }

  @override
  Future<EmergencyAdvanceHeadroomEvaluation> fetchAdvanceHeadroom({
    required String employeeId,
    required int payPeriodId,
    int? excludeAdvanceId,
    List<Map<String, dynamic>>? loanAdjustments,
    List<Map<String, dynamic>>? outstandingSkips,
  }) async {
    headroomCalls.add({
      'employeeId': employeeId,
      'payPeriodId': payPeriodId,
      'excludeAdvanceId': excludeAdvanceId,
      'loanAdjustments': loanAdjustments,
      'outstandingSkips': outstandingSkips,
    });
    final failure = failNextHeadroom;
    if (failure != null) {
      failNextHeadroom = null;
      throw ApiException(statusCode: 400, message: failure);
    }
    // The approved period: an early payout is the way, unless the salary has
    // already been paid (or nothing is left of it), which the server calls BLOCKED.
    if (payPeriodId == 38) {
      return EmergencyAdvanceHeadroomEvaluation.tryParse({
        'scenario': approvedPeriodBlocked ? 'BLOCKED' : 'EARLY_PAYOUT',
        'reason': approvedPeriodBlocked
            ? 'The salary for August 2027 has already been paid.'
            : 'Payroll for August 2027 is approved.',
        'headroom': null,
        'projection': {
          'payroll_run': {'id': 14, 'name': 'HO August 2027'},
        },
      })!;
    }
    return EmergencyAdvanceHeadroomEvaluation.tryParse(
      _headroomJson(
        payPeriodId,
        loanAdjustments,
        skips: outstandingSkips,
        withOutstandings: withOutstandings,
      ),
    )!;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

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

/// Every route the form pushed (name and arguments): the early payout one.
final List<RouteSettings> _pushed = [];

Future<_FakeRepository> _open(
  WidgetTester tester,
  Widget modal, {
  _FakeRepository? repository,
}) async {
  _pushed.clear();
  tester.view.physicalSize = const Size(400, 4200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final repo = repository ?? _FakeRepository();
  final provider = SalaryAdvanceManagementProvider(repository: repo);
  await provider.fetchUtils();

  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: provider,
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

Finder get _submitButton =>
    find.widgetWithText(ElevatedButton, 'Create Salary Advance');

bool _submitEnabled(WidgetTester tester, [Finder? button]) =>
    tester.widget<ElevatedButton>(button ?? _submitButton).onPressed != null;

/// Picks the employee, then the pay period, the way a user would.
Future<void> _pick(WidgetTester tester, {required String period}) async {
  await tester.tap(find.text('Select Employee'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Syed Saurav Niloy (TCL10126)'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Select Pay Period'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(period));
  await tester.pumpAndSettle();
}

/// Lets a debounced installment choice be projected.
Future<void> _settleAdjustments(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 450));
  await tester.pumpAndSettle();
}

void main() {
  group('create', () {
    testWidgets('defaults the advance date to today and says it can\'t be '
        'in the future', (tester) async {
      await _open(tester, const SalaryAdvanceFormModal(defaultCompanyId: 1));

      expect(find.text('Create Salary Advance'), findsWidgets);
      final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
      expect(find.text(today), findsOneWidget);
      expect(
        find.text('Advance date cannot be in the future.'),
        findsOneWidget,
      );
    });

    testWidgets('has no emergency import and no installment count — an advance '
        'is repaid from one salary', (tester) async {
      await _open(tester, const SalaryAdvanceFormModal(defaultCompanyId: 1));

      expect(find.byType(Switch), findsNothing);
      expect(find.textContaining('Import from Emergency'), findsNothing);
      expect(_field('Recovery Installments'), findsNothing);
      expect(
        find.textContaining('Repaid From (Pay Period)', findRichText: true),
        findsOneWidget,
      );
    });

    testWidgets('asks to choose the employee and period before it shows a '
        'limit', (tester) async {
      final repo = await _open(
        tester,
        const SalaryAdvanceFormModal(defaultCompanyId: 1),
      );

      expect(
        find.textContaining('Choose the employee and the pay period'),
        findsOneWidget,
      );
      expect(repo.headroomCalls, isEmpty);
    });

    testWidgets('picking the employee and period asks for the headroom and '
        'shows the limit', (tester) async {
      final repo = await _open(
        tester,
        const SalaryAdvanceFormModal(defaultCompanyId: 1),
      );

      await _pick(tester, period: 'July 2027');

      expect(repo.headroomCalls, hasLength(1));
      expect(repo.headroomCalls.single, {
        'employeeId': 'TCL10126',
        'payPeriodId': 37,
        'excludeAdvanceId': null,
        // Always sent, so a stale choice can never be priced in.
        'loanAdjustments': <Map<String, dynamic>>[],
        'outstandingSkips': <Map<String, dynamic>>[],
      });
      expect(find.text('YOU CAN REQUEST'), findsOneWidget);
      // The limit is also on the amount field, with the projected net as the
      // tighter of the two caps.
      expect(find.text('up to ৳26,500.00'), findsOneWidget);
      expect(find.textContaining('limited by net pay'), findsOneWidget);
      // Other advances repaid from the same period, not everything owed.
      expect(find.text('Other advances repaid from July 2027'), findsOneWidget);
    });

    testWidgets('an amount over the limit is flagged and blocks submit', (
      tester,
    ) async {
      await _open(tester, const SalaryAdvanceFormModal(defaultCompanyId: 1));
      await _pick(tester, period: 'July 2027');

      await tester.enterText(_field('Advance Amount'), '30000');
      await tester.enterText(_field('Reason'), 'Medical');
      await tester.pumpAndSettle();

      expect(
        find.textContaining('limited by projected net pay'),
        findsOneWidget,
      );
      expect(_submitEnabled(tester), isFalse);

      await tester.enterText(_field('Advance Amount'), '26500');
      await tester.pumpAndSettle();

      expect(find.textContaining('limited by projected net pay'), findsNothing);
      expect(_submitEnabled(tester), isTrue);
    });

    testWidgets('Max fills the limit and submit sends one installment', (
      tester,
    ) async {
      await _open(tester, const SalaryAdvanceFormModal(defaultCompanyId: 1));
      await _pick(tester, period: 'July 2027');

      await tester.tap(find.text('Max'));
      await tester.pumpAndSettle();
      expect(_text(tester, 'Advance Amount'), '26500');

      await tester.enterText(_field('Reason'), ' Medical ');
      await tester.pumpAndSettle();
      await tester.tap(_submitButton);
      await tester.pumpAndSettle();

      final payload = _result(tester)!;
      expect(payload['employee'], 'TCL10126');
      expect(payload['recovery_start_period'], 37);
      expect(payload['advance_amount'], 26500);
      expect(payload['recovery_installments'], 1);
      expect(payload['reason'], 'Medical');
      expect(payload['loan_adjustments'], isEmpty);
      expect(payload.containsKey('source_emergency_record'), isFalse);
    });

    testWidgets('skipping a loan installment re-projects the limit and is '
        'sent with the advance', (tester) async {
      final repo = await _open(
        tester,
        const SalaryAdvanceFormModal(defaultCompanyId: 1),
      );
      await _pick(tester, period: 'July 2027');

      expect(find.text('Loan installments in July 2027'), findsOneWidget);
      expect(find.text('Car Loan'), findsOneWidget);

      await tester.tap(find.text('Skip'));
      await tester.pump();
      // Held back until the choice has been projected.
      await tester.enterText(_field('Reason'), 'Medical');
      await tester.enterText(_field('Advance Amount'), '1000');
      await tester.pump();
      expect(_submitEnabled(tester), isFalse);

      await _settleAdjustments(tester);

      expect(repo.headroomCalls, hasLength(2));
      expect(repo.headroomCalls.last['loanAdjustments'], [
        {'loan': 7, 'amount': 0},
      ]);
      expect(find.text('up to ৳30,000.00'), findsOneWidget);
      expect(find.text('Car Loan: installment adjusted by HR'), findsOneWidget);
      expect(_submitEnabled(tester), isTrue);

      await tester.tap(_submitButton);
      await tester.pumpAndSettle();
      expect(_result(tester)!['loan_adjustments'], [
        {'loan': 7, 'amount': 0},
      ]);
    });

    testWidgets('skipping an outstanding deduction raises the limit, shows '
        'it on the ledger and is sent with the advance', (tester) async {
      final repo = await _open(
        tester,
        const SalaryAdvanceFormModal(defaultCompanyId: 1),
        repository: _FakeRepository()..withOutstandings = true,
      );
      await _pick(tester, period: 'July 2027');

      expect(find.text('Outstanding deductions in July 2027'), findsOneWidget);
      // Grouped by category, each item naming where it came from.
      expect(find.text('Outstanding Advance Recovery'), findsOneWidget);
      expect(find.text('Outstanding Monthly Tax Deduction'), findsOneWidget);
      expect(find.text('from May 2027 · Advance #12'), findsOneWidget);
      expect(find.text('from June 2027'), findsOneWidget);
      expect(find.text('Outstanding not counted in this limit'), findsNothing);

      // Skip the advance arrear (the first "Skip" is the car loan's).
      await tester.tap(find.text('Skip').at(1));
      await tester.pump();
      await tester.enterText(_field('Reason'), 'Medical');
      await tester.enterText(_field('Advance Amount'), '1000');
      await tester.pump();
      // Held back until the choice has been projected.
      expect(_submitEnabled(tester), isFalse);

      await _settleAdjustments(tester);

      expect(repo.headroomCalls, hasLength(2));
      expect(repo.headroomCalls.first['outstandingSkips'], isEmpty);
      expect(repo.headroomCalls.last['outstandingSkips'], [
        {
          'run': 21,
          'key': 'Outstanding Advance Recovery',
          'source': 'ADVANCE:12',
        },
      ]);
      expect(find.text('up to ৳28,000.00'), findsOneWidget);
      expect(
        find.text('Outstanding not counted in this limit'),
        findsOneWidget,
      );
      expect(_submitEnabled(tester), isTrue);

      await tester.tap(_submitButton);
      await tester.pumpAndSettle();
      expect(_result(tester)!['outstanding_skips'], [
        {
          'run': 21,
          'key': 'Outstanding Advance Recovery',
          'source': 'ADVANCE:12',
        },
      ]);
    });

    testWidgets('a deduction skipped and included again sends nothing', (
      tester,
    ) async {
      final repo = await _open(
        tester,
        const SalaryAdvanceFormModal(defaultCompanyId: 1),
        repository: _FakeRepository()..withOutstandings = true,
      );
      await _pick(tester, period: 'July 2027');

      await tester.tap(find.text('Skip').at(1));
      await tester.pump();
      await tester.tap(find.text('Include').first);
      await tester.pump();
      await _settleAdjustments(tester);

      // Back where the headroom was last asked: nothing new to project.
      expect(repo.headroomCalls, hasLength(1));
    });

    testWidgets('a custom installment above what is owed is flagged', (
      tester,
    ) async {
      await _open(tester, const SalaryAdvanceFormModal(defaultCompanyId: 1));
      await _pick(tester, period: 'July 2027');

      await tester.tap(find.text('Custom'));
      await tester.pumpAndSettle();
      await tester.enterText(_field('Deduct'), '13000');
      await tester.pump();

      expect(
        find.textContaining('Cannot exceed what is still owed (৳12,000.00)'),
        findsOneWidget,
      );
      // Let the debounced projection run so no timer outlives the test.
      await _settleAdjustments(tester);
    });

    testWidgets('a period whose payroll is approved is locked and points to an '
        'early payout', (tester) async {
      final repo = await _open(
        tester,
        const SalaryAdvanceFormModal(defaultCompanyId: 1),
      );

      await _pick(tester, period: 'August 2027');

      expect(find.text('August 2027 is already approved'), findsOneWidget);
      expect(find.text('Request Early Payout'), findsOneWidget);
      // Asked anyway: the answer decides whether this card is the right one.
      expect(repo.headroomCalls, hasLength(1));
      expect(find.text('Max'), findsNothing);
      expect(_submitEnabled(tester), isFalse);
      expect(tester.widget<TextField>(_field('Advance Amount')).enabled, false);
    });

    testWidgets('an approved period whose salary cannot be paid says why '
        'instead of offering an early payout', (tester) async {
      final repo = await _open(
        tester,
        const SalaryAdvanceFormModal(defaultCompanyId: 1),
        repository: _FakeRepository()..approvedPeriodBlocked = true,
      );

      await _pick(tester, period: 'August 2027');

      expect(repo.headroomCalls, hasLength(1));
      expect(
        find.text('No advance is possible for this period'),
        findsOneWidget,
      );
      expect(
        find.text('The salary for August 2027 has already been paid.'),
        findsOneWidget,
      );
      expect(find.text('August 2027 is already approved'), findsNothing);
      expect(find.text('Request Early Payout'), findsNothing);
      expect(_submitEnabled(tester), isFalse);
    });

    testWidgets('a locked period offers Request Early Payout, pre-filled for '
        'HR with the employee, the run and what was typed', (tester) async {
      await _open(tester, const SalaryAdvanceFormModal(defaultCompanyId: 1));

      await tester.enterText(_field('Reason'), ' Medical ');
      await tester.enterText(_field('Remarks'), 'Urgent');
      await _pick(tester, period: 'August 2027');
      await tester.tap(find.text('Request Early Payout'));
      await tester.pumpAndSettle();

      final route = _pushed.last;
      expect(route.name, AppRoutes.employeeEarlyPayouts);
      final prefill = route.arguments as EarlyPayoutPrefill;
      expect(prefill.payrollRunId, 14);
      expect(prefill.companyId, 1);
      expect(prefill.employeeId, 'TCL10126');
      expect(prefill.employeeName, 'Syed Saurav Niloy');
      expect(prefill.periodName, 'August 2027');
      expect(prefill.reason, 'Medical');
      expect(prefill.remarks, 'Urgent');
    });

    testWidgets('a period that is not locked has no early payout action', (
      tester,
    ) async {
      await _open(tester, const SalaryAdvanceFormModal(defaultCompanyId: 1));

      await _pick(tester, period: 'July 2027');

      expect(find.text('Request Early Payout'), findsNothing);
    });

    testWidgets('a period that cannot take an advance shows why and blocks '
        'submit', (tester) async {
      await _open(tester, const SalaryAdvanceFormModal(defaultCompanyId: 1));

      await _pick(tester, period: 'September 2027');

      expect(find.text('This period cannot take an advance'), findsOneWidget);
      expect(find.text('Choose a later period.'), findsOneWidget);
      expect(_submitEnabled(tester), isFalse);
    });

    testWidgets('a failed projection says so and can be retried; it does not '
        'lock the form', (tester) async {
      final repo = _FakeRepository()..failNextHeadroom = 'Payroll is busy.';
      await _open(
        tester,
        const SalaryAdvanceFormModal(defaultCompanyId: 1),
        repository: repo,
      );

      await _pick(tester, period: 'July 2027');

      expect(find.text('Could not work out the advance limit'), findsOneWidget);
      expect(find.text('Payroll is busy.'), findsOneWidget);
      // The server enforces the caps, so the form doesn't second-guess it.
      expect(_submitEnabled(tester), isTrue);

      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(repo.headroomCalls, hasLength(2));
      expect(find.text('YOU CAN REQUEST'), findsOneWidget);
    });
  });

  group('edit', () {
    final details = SalaryAdvanceDetailModel.fromJson({
      'id': 105,
      'employee': 'TCL10125',
      'employee_name': 'Ahsanul',
      'employee_full_name': 'Ahsanul Amin Shanto',
      'advance_amount': '5000.00',
      'advance_date': '2026-10-12',
      'recovery_start_period': 37,
      'recovery_period_name': 'July 2027',
      // Raised before advances became single-period.
      'recovery_installments': 2,
      'reason': 'test reason 2',
      'remarks': 'note',
      'status': 'DRAFT',
      'can_edit': true,
      'loan_adjustments': [
        {
          'loan': 7,
          'loan_name': 'Car Loan',
          'scheduled_amount': '3000.00',
          'amount': '0.00',
        },
      ],
    });

    testWidgets('prefills the advance, hides the company and fixes the '
        'employee', (tester) async {
      final repo = await _open(
        tester,
        SalaryAdvanceFormModal(defaultCompanyId: 1, initialDetails: details),
      );

      expect(find.text('Edit Salary Advance'), findsOneWidget);
      expect(find.text('5000'), findsOneWidget);
      expect(find.text('2026-10-12'), findsOneWidget);
      expect(find.text('test reason 2'), findsOneWidget);
      expect(find.text('note'), findsOneWidget);
      expect(find.byType(Switch), findsNothing);
      expect(find.text('Update Salary Advance'), findsOneWidget);
      // Pay periods are judged against the advance's own employee.
      expect(repo.payPeriodEmployeeIds.last, 'TCL10125');
    });

    testWidgets('explains that a draft raised with installments is switched '
        'to a single period', (tester) async {
      await _open(
        tester,
        SalaryAdvanceFormModal(defaultCompanyId: 1, initialDetails: details),
      );

      expect(find.textContaining('raised over 2 installments'), findsOneWidget);
    });

    testWidgets('asks for the headroom without the draft itself and with the '
        'installment choices already saved on it', (tester) async {
      final repo = await _open(
        tester,
        SalaryAdvanceFormModal(defaultCompanyId: 1, initialDetails: details),
      );

      expect(repo.headroomCalls, hasLength(1));
      final call = repo.headroomCalls.single;
      expect(call['employeeId'], 'TCL10125');
      expect(call['payPeriodId'], 37);
      expect(call['excludeAdvanceId'], 105);
      expect(call['loanAdjustments'], [
        {'loan': 7, 'amount': 0},
      ]);
      // The saved skip is shown as chosen.
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Skip'))
            .selected,
        isTrue,
      );
    });

    testWidgets('submits a single period with the installment choices, '
        'without a source record', (tester) async {
      await _open(
        tester,
        SalaryAdvanceFormModal(defaultCompanyId: 1, initialDetails: details),
      );

      final update = find.widgetWithText(
        ElevatedButton,
        'Update Salary Advance',
      );
      await tester.tap(update);
      await tester.pumpAndSettle();

      final payload = _result(tester)!;
      expect(payload['employee'], 'TCL10125');
      expect(payload['advance_amount'], 5000);
      expect(payload['advance_date'], '2026-10-12');
      expect(payload['recovery_installments'], 1);
      expect(payload['recovery_start_period'], 37);
      expect(payload['reason'], 'test reason 2');
      expect(payload['loan_adjustments'], [
        {'loan': 7, 'amount': 0},
      ]);
      expect(payload.containsKey('source_emergency_record'), isFalse);
    });

    testWidgets('the skipped outstandings saved on the draft are asked about '
        'again, shown as chosen and sent back on update', (tester) async {
      final withSkips = SalaryAdvanceDetailModel.fromJson({
        'id': 106,
        'employee': 'TCL10125',
        'employee_name': 'Ahsanul',
        'employee_full_name': 'Ahsanul Amin Shanto',
        'advance_amount': '5000.00',
        'advance_date': '2026-10-12',
        'recovery_start_period': 37,
        'recovery_period_name': 'July 2027',
        'recovery_installments': 1,
        'reason': 'r',
        'status': 'DRAFT',
        'can_edit': true,
        'outstanding_skips': [
          {'run': 22, 'key': 'Outstanding Monthly Tax Deduction', 'source': ''},
        ],
      });
      final repo = await _open(
        tester,
        SalaryAdvanceFormModal(defaultCompanyId: 1, initialDetails: withSkips),
        repository: _FakeRepository()..withOutstandings = true,
      );

      expect(repo.headroomCalls.single['outstandingSkips'], [
        {'run': 22, 'key': 'Outstanding Monthly Tax Deduction', 'source': ''},
      ]);
      expect(
        find.text('Outstanding not counted in this limit'),
        findsOneWidget,
      );

      await tester.tap(
        find.widgetWithText(ElevatedButton, 'Update Salary Advance'),
      );
      await tester.pumpAndSettle();
      expect(_result(tester)!['outstanding_skips'], [
        {'run': 22, 'key': 'Outstanding Monthly Tax Deduction', 'source': ''},
      ]);
    });

    testWidgets('Reset sends an empty list, which is what clears the saved '
        'choices', (tester) async {
      await _open(
        tester,
        SalaryAdvanceFormModal(defaultCompanyId: 1, initialDetails: details),
      );

      await tester.tap(find.text('Reset'));
      await tester.pump();
      await _settleAdjustments(tester);
      await tester.tap(
        find.widgetWithText(ElevatedButton, 'Update Salary Advance'),
      );
      await tester.pumpAndSettle();

      expect(_result(tester)!['loan_adjustments'], isEmpty);
    });
  });
}
