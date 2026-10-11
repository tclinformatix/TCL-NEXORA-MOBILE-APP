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
      expect(find.text('September 2026 • payout test'), findsOneWidget);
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
}
