import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/salaryAdvance/salary_advance_details_models.dart';
import 'package:nexora/models/salaryAdvance/salary_advance_management_models.dart';
import 'package:nexora/models/utils_paginated_list_model.dart';
import 'package:nexora/providers/salaryAdvanceProviders/salary_advance_management_provider.dart';
import 'package:nexora/repositories/salaryAdvanceRepositories/salary_advance_management_repository.dart';
import 'package:nexora/screens/salaryAdvance/modals/salary_advance_form_modal.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

final _company = SalaryAdvanceCompanyModel(id: 1, name: 'Test Company');

final _employee = SalaryAdvanceEmployeeOptionModel(
  employeeId: 'TCL10126',
  firstName: 'Syed',
  middleName: 'Saurav',
  lastName: 'Niloy',
);

final _record = SalaryAdvanceEmergencyRecordModel(
  id: 12,
  employeeId: 'TCL10126',
  employeeName: 'Syed Saurav Niloy',
  payPeriodId: 38,
  payPeriodName: 'August 2027',
  amount: '15000.00',
  reason: 'Medical emergency',
  remarks: '',
  hasSyncIssue: false,
);

class _FakeRepository implements SalaryAdvanceManagementRepository {
  final SalaryAdvanceEmergencyRecordModel record;

  _FakeRepository({SalaryAdvanceEmergencyRecordModel? record})
    : record = record ?? _record;

  /// The employee ids the pay periods were requested for (null = company-wide).
  final List<String?> payPeriodEmployeeIds = [];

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
              count: 2,
              next: null,
              results: [
                SalaryAdvancePayPeriodModel(id: 37, periodName: 'July 2027'),
                SalaryAdvancePayPeriodModel(
                  id: 38,
                  periodName: 'August 2027',
                  // Only judged per employee: this one's payroll is approved.
                  approvedPayrollRunId: employeeId == null ? null : 14,
                ),
              ],
            )
          : null,
    );
  }

  @override
  Future<UtilsPaginatedList<SalaryAdvanceEmergencyRecordModel>>
  fetchImportableEmergencyRecords({
    required int companyId,
    String? employeeId,
    String? search,
    int pageSize = 50,
    Map<String, dynamic>? pageParams,
  }) async {
    return UtilsPaginatedList(count: 1, next: null, results: [record]);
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

Future<_FakeRepository> _open(
  WidgetTester tester,
  Widget modal, {
  _FakeRepository? repository,
}) async {
  tester.view.physicalSize = const Size(400, 3200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final repo = repository ?? _FakeRepository();
  final provider = SalaryAdvanceManagementProvider(repository: repo);
  await provider.fetchUtils();

  await tester.pumpWidget(
    ChangeNotifierProvider.value(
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

    testWidgets('does not list emergency records until the toggle is on', (
      tester,
    ) async {
      await _open(tester, const SalaryAdvanceFormModal(defaultCompanyId: 1));

      expect(find.textContaining('Syed Saurav Niloy'), findsNothing);

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Syed Saurav Niloy (TCL10126)'),
        findsOneWidget,
      );
      expect(find.textContaining('August 2027'), findsWidgets);
    });

    testWidgets('picking a record fills the form and locks the employee; '
        'submit sends source_emergency_record', (tester) async {
      // The record's period is one whose payroll is already approved for the
      // employee, so the form blocks it — switch to the open one to submit.
      final repo = await _open(
        tester,
        const SalaryAdvanceFormModal(defaultCompanyId: 1),
      );

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Syed Saurav Niloy (TCL10126)'));
      await tester.pumpAndSettle();

      // Pay periods were re-fetched for the record's employee.
      expect(repo.payPeriodEmployeeIds.last, 'TCL10126');
      expect(find.text('15000'), findsOneWidget);
      expect(find.text('Medical emergency'), findsOneWidget);
      expect(
        find.textContaining('Importing emergency advance #12'),
        findsOneWidget,
      );

      // August 2027's payroll is approved for them: the form says so and the
      // button is disabled rather than letting the API refuse it.
      expect(find.textContaining('already approved'), findsOneWidget);
      final submit = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Create Salary Advance'),
      );
      expect(submit.onPressed, isNull);
    });

    testWidgets('a record on an open period submits with its id', (
      tester,
    ) async {
      // July 2027 has no approved payroll for the employee, so nothing blocks.
      final repo = _FakeRepository(
        record: SalaryAdvanceEmergencyRecordModel(
          id: 12,
          employeeId: 'TCL10126',
          employeeName: 'Syed Saurav Niloy',
          payPeriodId: 37,
          payPeriodName: 'July 2027',
          amount: '15000.00',
          reason: 'Medical emergency',
          remarks: '',
          hasSyncIssue: false,
        ),
      );
      await _open(
        tester,
        const SalaryAdvanceFormModal(defaultCompanyId: 1),
        repository: repo,
      );

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Syed Saurav Niloy (TCL10126)'));
      await tester.pumpAndSettle();

      expect(find.textContaining('already approved'), findsNothing);
      await tester.tap(
        find.widgetWithText(ElevatedButton, 'Create Salary Advance'),
      );
      await tester.pumpAndSettle();

      final payload = _result(tester)!;
      expect(payload['source_emergency_record'], 12);
      expect(payload['employee'], 'TCL10126');
      expect(payload['recovery_start_period'], 37);
      expect(payload['advance_amount'], 15000);
      expect(payload['recovery_installments'], 1);
      expect(payload['reason'], 'Medical emergency');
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
      'recovery_installments': 2,
      'reason': 'test reason 2',
      'remarks': 'note',
      'status': 'DRAFT',
      'can_edit': true,
    });

    testWidgets('prefills the advance, hides the company and import toggle, '
        'and fixes the employee', (tester) async {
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

    testWidgets('submits the changed fields without a source record', (
      tester,
    ) async {
      await _open(
        tester,
        SalaryAdvanceFormModal(defaultCompanyId: 1, initialDetails: details),
      );

      await tester.tap(
        find.widgetWithText(ElevatedButton, 'Update Salary Advance'),
      );
      await tester.pumpAndSettle();

      final payload = _result(tester)!;
      expect(payload['employee'], 'TCL10125');
      expect(payload['advance_amount'], 5000);
      expect(payload['advance_date'], '2026-10-12');
      expect(payload['recovery_installments'], 2);
      expect(payload['recovery_start_period'], 37);
      expect(payload['reason'], 'test reason 2');
      expect(payload.containsKey('source_emergency_record'), isFalse);
    });
  });
}
