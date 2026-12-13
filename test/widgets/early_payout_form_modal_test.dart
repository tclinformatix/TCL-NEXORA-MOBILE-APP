import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/salaryAdvance/employee_early_payout_models.dart';
import 'package:nexora/models/salaryAdvance/my_early_payout_models.dart';
import 'package:nexora/models/utils_paginated_list_model.dart';
import 'package:nexora/providers/salaryAdvanceProviders/employee_early_payouts_provider.dart';
import 'package:nexora/providers/salaryAdvanceProviders/my_early_payouts_provider.dart';
import 'package:nexora/repositories/salaryAdvanceRepositories/employee_early_payout_repository.dart';
import 'package:nexora/repositories/salaryAdvanceRepositories/my_early_payout_repository.dart';
import 'package:nexora/screens/salaryAdvance/modals/early_payout_form_modal.dart';
import 'package:nexora/screens/salaryAdvance/utils/early_payout_prefill.dart';
import 'package:toastification/toastification.dart';

const _run = MyEarlyPayoutRunOptionModel(
  id: 337,
  runName: 'payout test 4',
  periodName: 'November 2026',
);

class _FakeMyRepository implements MyEarlyPayoutRepository {
  final List<int> runCompanyIds = [];

  @override
  Future<UtilsPaginatedList<MyEarlyPayoutRunOptionModel>> fetchPayrollRuns({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    runCompanyIds.add(companyId);
    return const UtilsPaginatedList(count: 1, next: null, results: [_run]);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeEmployeeRepository implements EmployeeEarlyPayoutRepository {
  final List<({int companyId, int runId})> employeeCalls = [];

  @override
  Future<UtilsPaginatedList<MyEarlyPayoutRunOptionModel>> fetchPayrollRuns({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    return const UtilsPaginatedList(count: 1, next: null, results: [_run]);
  }

  @override
  Future<UtilsPaginatedList<EarlyPayoutEmployeeOptionModel>> fetchEmployees({
    required int companyId,
    required int payrollRunId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    employeeCalls.add((companyId: companyId, runId: payrollRunId));
    return const UtilsPaginatedList(
      count: 1,
      next: null,
      results: [
        EarlyPayoutEmployeeOptionModel(
          employeeId: 'TCL99999',
          firstName: 'TCL',
          middleName: 'Informatix',
          lastName: 'Ltd Admin',
        ),
      ],
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

MyEarlyPayoutDetailModel _details({String reason = 'Medical emergency'}) {
  return MyEarlyPayoutDetailModel.fromJson({
    'id': 2,
    'employee_id': 'TCL99999',
    'employee_name': 'TCL Informatix Ltd Admin',
    'payroll_run': 334,
    'payroll_run_name': 'payout test',
    'pay_period_name': 'September 2026',
    'reason': reason,
    'remarks': 'bring forward',
    'status': 'DRAFT',
  });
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
  EarlyPayoutFormResult? result;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ElevatedButton(
          onPressed: () async {
            final popped = await showModalBottomSheet<EarlyPayoutFormResult>(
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

Future<void> _open(WidgetTester tester, Widget modal) async {
  tester.view.physicalSize = const Size(400, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ToastificationWrapper(
      child: MaterialApp(home: _Host(modal: modal)),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}

EarlyPayoutFormResult? _result(WidgetTester tester) =>
    tester.state<_HostState>(find.byType(_Host)).result;

void main() {
  group('edit', () {
    testWidgets('prefills the reason and remarks and shows the fixed run', (
      tester,
    ) async {
      await _open(
        tester,
        EarlyPayoutFormModal.edit(initialDetails: _details()),
      );

      expect(find.text('Edit Early Payout Request'), findsOneWidget);
      expect(find.text('Medical emergency'), findsOneWidget);
      expect(find.text('bring forward'), findsOneWidget);
      expect(
        find.textContaining('Period: September 2026', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.textContaining('Run: payout test', findRichText: true),
        findsOneWidget,
      );
      // The run can't change, so there is nothing to pick.
      expect(find.text('Select Payroll Run'), findsNothing);
      expect(find.text('Save Changes'), findsOneWidget);
      // Self-service: it is always the signed-in employee's own request.
      expect(find.text('TCL Informatix Ltd Admin (TCL99999)'), findsNothing);
    });

    testWidgets('says whose request it is for the employee-facing feature', (
      tester,
    ) async {
      await _open(
        tester,
        EarlyPayoutFormModal.edit(
          initialDetails: MyEarlyPayoutDetailModel.fromJson({
            'id': 2,
            'employee_details': {
              'employee_id': 'TCL99999',
              'employee_full_name': 'TCL Informatix Ltd Admin',
            },
            'payroll_run': 334,
            'reason': 'x',
          }),
          showEmployee: true,
        ),
      );

      expect(find.text('TCL Informatix Ltd Admin (TCL99999)'), findsOneWidget);
    });

    testWidgets('refuses an empty reason and keeps the sheet open', (
      tester,
    ) async {
      await _open(
        tester,
        EarlyPayoutFormModal.edit(initialDetails: _details()),
      );

      await tester.enterText(find.text('Medical emergency'), '   ');
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();

      expect(find.text('Edit Early Payout Request'), findsOneWidget);
    });

    testWidgets('returns the trimmed reason and remarks, never a run', (
      tester,
    ) async {
      await _open(
        tester,
        EarlyPayoutFormModal.edit(initialDetails: _details()),
      );

      await tester.enterText(find.text('Medical emergency'), '  New reason ');
      await tester.enterText(find.text('bring forward'), '');
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();

      expect(find.text('Edit Early Payout Request'), findsNothing);
      final result = _result(tester)!;
      expect(result.payrollRunId, isNull);
      expect(result.employeeId, isNull);
      expect(result.companyId, isNull);
      expect(result.reason, 'New reason');
      expect(result.remarks, '');
    });
  });

  group('create (self-service)', () {
    testWidgets('loads the default company\'s runs and needs a run to submit', (
      tester,
    ) async {
      final repository = _FakeMyRepository();
      final provider = MyEarlyPayoutsProvider(repository: repository);
      await _open(
        tester,
        EarlyPayoutFormModal.create(provider: provider, defaultCompanyId: 7),
      );

      expect(find.text('Request Early Payout'), findsOneWidget);
      expect(repository.runCompanyIds, [7]);
      expect(find.text('Select Payroll Run'), findsOneWidget);
      // No employee to pick: a request is always the signed-in employee's own.
      expect(find.text('Select Employee'), findsNothing);

      await tester.enterText(find.byType(TextField).first, 'Medical emergency');
      await tester.tap(find.text('Create Request'));
      await tester.pumpAndSettle();

      // No run was picked: the sheet stays open.
      expect(find.text('Request Early Payout'), findsOneWidget);
      expect(_result(tester), isNull);
    });

    testWidgets('does not look up runs without a company', (tester) async {
      final repository = _FakeMyRepository();
      final provider = MyEarlyPayoutsProvider(repository: repository);
      await _open(tester, EarlyPayoutFormModal.create(provider: provider));

      expect(repository.runCompanyIds, isEmpty);
    });
  });

  group('create (employee-facing)', () {
    late _FakeEmployeeRepository repository;
    late EmployeeEarlyPayoutsProvider provider;

    setUp(() {
      repository = _FakeEmployeeRepository();
      provider = EmployeeEarlyPayoutsProvider(repository: repository);
    });

    Future<void> openForm(WidgetTester tester) => _open(
      tester,
      EarlyPayoutFormModal.create(
        provider: provider,
        employeeSource: provider,
        defaultCompanyId: 1,
      ),
    );

    testWidgets('the employee is scoped on the run: none are loaded until one '
        'is picked', (tester) async {
      await openForm(tester);

      expect(find.text('Select Employee'), findsOneWidget);
      expect(repository.employeeCalls, isEmpty);

      await tester.tap(find.text('Select Payroll Run'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('November 2026 — payout test 4'));
      await tester.pumpAndSettle();

      expect(repository.employeeCalls.single, (companyId: 1, runId: 337));
      expect(provider.formEmployees.single.employeeId, 'TCL99999');
    });

    testWidgets('needs an employee as well as a run to submit', (tester) async {
      await openForm(tester);

      await tester.tap(find.text('Select Payroll Run'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('November 2026 — payout test 4'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Medical emergency');
      await tester.tap(find.text('Create Request'));
      await tester.pumpAndSettle();

      // A run but no employee: the sheet stays open.
      expect(find.text('Request Early Payout'), findsOneWidget);
      expect(_result(tester), isNull);
    });

    testWidgets('returns the company, run and employee with the reason', (
      tester,
    ) async {
      await openForm(tester);

      await tester.tap(find.text('Select Payroll Run'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('November 2026 — payout test 4'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Select Employee'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('TCL Informatix Ltd Admin (TCL99999)'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextField).first,
        '  Medical emergency ',
      );
      await tester.tap(find.text('Create Request'));
      await tester.pumpAndSettle();

      expect(find.text('Request Early Payout'), findsNothing);
      final result = _result(tester)!;
      expect(result.companyId, 1);
      expect(result.payrollRunId, 337);
      expect(result.employeeId, 'TCL99999');
      expect(result.reason, 'Medical emergency');
    });
  });

  group('create with a prefill', () {
    testWidgets('self-service: opens with the run and the text chosen and '
        'returns them untouched', (tester) async {
      final repository = _FakeMyRepository();
      final provider = MyEarlyPayoutsProvider(repository: repository);
      await _open(
        tester,
        EarlyPayoutFormModal.create(
          provider: provider,
          defaultCompanyId: 1,
          prefill: const EarlyPayoutPrefill(
            payrollRunId: 337,
            companyId: 7,
            reason: 'Medical emergency',
            remarks: 'Urgent',
          ),
        ),
      );

      // The prefill's company wins over the list's, and the run is chosen.
      expect(repository.runCompanyIds, [7]);
      expect(find.text('Select Payroll Run'), findsNothing);
      expect(find.text('November 2026 — payout test 4'), findsOneWidget);
      expect(find.text('Medical emergency'), findsOneWidget);
      expect(find.text('Urgent'), findsOneWidget);

      await tester.tap(find.text('Create Request'));
      await tester.pumpAndSettle();

      final result = _result(tester)!;
      expect(result.companyId, 7);
      expect(result.payrollRunId, 337);
      expect(result.reason, 'Medical emergency');
      expect(result.remarks, 'Urgent');
      // Nothing to name: a self-service request is always the caller's own.
      expect(result.employeeId, isNull);
    });

    testWidgets('a run that is not on the loaded page is shown from the '
        'prefill', (tester) async {
      final provider = MyEarlyPayoutsProvider(repository: _FakeMyRepository());
      await _open(
        tester,
        EarlyPayoutFormModal.create(
          provider: provider,
          defaultCompanyId: 7,
          prefill: const EarlyPayoutPrefill(
            payrollRunId: 999,
            periodName: 'August 2027',
            reason: 'Medical emergency',
          ),
        ),
      );

      expect(find.text('Select Payroll Run'), findsNothing);
      expect(find.text('August 2027'), findsOneWidget);

      await tester.tap(find.text('Create Request'));
      await tester.pumpAndSettle();

      expect(_result(tester)!.payrollRunId, 999);
    });

    testWidgets('employee-facing: the run and the employee are chosen, and the '
        'employees are loaded for that run', (tester) async {
      final repository = _FakeEmployeeRepository();
      final provider = EmployeeEarlyPayoutsProvider(repository: repository);
      await _open(
        tester,
        EarlyPayoutFormModal.create(
          provider: provider,
          employeeSource: provider,
          defaultCompanyId: 1,
          prefill: const EarlyPayoutPrefill(
            payrollRunId: 337,
            companyId: 1,
            employeeId: 'TCL99999',
            reason: 'Medical emergency',
          ),
        ),
      );

      expect(repository.employeeCalls.single, (companyId: 1, runId: 337));
      expect(find.text('Select Payroll Run'), findsNothing);
      expect(find.text('Select Employee'), findsNothing);
      expect(find.text('TCL Informatix Ltd Admin (TCL99999)'), findsOneWidget);

      await tester.tap(find.text('Create Request'));
      await tester.pumpAndSettle();

      final result = _result(tester)!;
      expect(result.companyId, 1);
      expect(result.payrollRunId, 337);
      expect(result.employeeId, 'TCL99999');
    });

    testWidgets('an employee that is not on the loaded page is shown by the '
        'name the prefill carries', (tester) async {
      final provider = EmployeeEarlyPayoutsProvider(
        repository: _FakeEmployeeRepository(),
      );
      await _open(
        tester,
        EarlyPayoutFormModal.create(
          provider: provider,
          employeeSource: provider,
          defaultCompanyId: 1,
          prefill: const EarlyPayoutPrefill(
            payrollRunId: 337,
            employeeId: 'TCL12345',
            employeeName: 'Jane Doe',
            reason: 'Medical emergency',
          ),
        ),
      );

      expect(find.text('Jane Doe (TCL12345)'), findsOneWidget);

      await tester.tap(find.text('Create Request'));
      await tester.pumpAndSettle();

      expect(_result(tester)!.employeeId, 'TCL12345');
    });

    testWidgets('self-service ignores an employee in the prefill', (
      tester,
    ) async {
      final provider = MyEarlyPayoutsProvider(repository: _FakeMyRepository());
      await _open(
        tester,
        EarlyPayoutFormModal.create(
          provider: provider,
          defaultCompanyId: 7,
          prefill: const EarlyPayoutPrefill(
            payrollRunId: 337,
            employeeId: 'TCL99999',
            reason: 'Medical emergency',
          ),
        ),
      );

      await tester.tap(find.text('Create Request'));
      await tester.pumpAndSettle();

      expect(_result(tester)!.employeeId, isNull);
    });
  });
}
