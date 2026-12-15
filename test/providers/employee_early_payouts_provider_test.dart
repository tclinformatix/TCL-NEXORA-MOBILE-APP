import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/salaryAdvance/employee_early_payout_models.dart';
import 'package:nexora/models/salaryAdvance/my_early_payout_models.dart';
import 'package:nexora/models/utils_paginated_list_model.dart';
import 'package:nexora/providers/salaryAdvanceProviders/employee_early_payouts_provider.dart';
import 'package:nexora/repositories/salaryAdvanceRepositories/employee_early_payout_repository.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:toastification/toastification.dart';

MyEarlyPayoutListResponse _page() {
  return MyEarlyPayoutListResponse(
    count: 1,
    totalPages: 1,
    currentPage: 1,
    pageSize: 20,
    next: null,
    previous: null,
    results: [
      MyEarlyPayoutListItemModel(
        id: 3,
        employeeId: 'TCL99999',
        employeeName: 'TCL Informatix Ltd Admin',
        payrollRunId: 337,
        payrollRunName: 'payout test 4',
        payPeriodName: 'November 2026',
        amount: 0,
        status: 'DRAFT',
        reason: 'reason',
        canEdit: true,
        canDelete: true,
        canSubmit: true,
        canExport: true,
        createdAt: DateTime(2026, 9, 8),
        updatedAt: DateTime(2026, 9, 8),
      ),
    ],
  );
}

const _employee = EarlyPayoutEmployeeOptionModel(
  employeeId: 'TCL99999',
  firstName: 'TCL',
  middleName: 'Informatix',
  lastName: 'Ltd Admin',
);

/// Records every call and serves canned responses.
class _FakeRepository implements EmployeeEarlyPayoutRepository {
  final List<Map<String, dynamic>> listCalls = [];
  final List<Map<String, dynamic>> employeeCalls = [];
  final List<Map<String, dynamic>> createCalls = [];

  @override
  Future<MyEarlyPayoutUtilsResponse> fetchStaticUtils() async {
    return const MyEarlyPayoutUtilsResponse(
      companies: [
        MyEarlyPayoutCompanyModel(id: 1, name: 'Tanvir Constructions Limited'),
        MyEarlyPayoutCompanyModel(id: 2, name: 'Second Company'),
      ],
      statuses: {'DRAFT': 'Draft'},
    );
  }

  @override
  Future<UtilsPaginatedList<MyEarlyPayoutRunOptionModel>> fetchPayrollRuns({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    return const UtilsPaginatedList(
      count: 1,
      next: null,
      results: [
        MyEarlyPayoutRunOptionModel(
          id: 337,
          runName: 'payout test 4',
          periodName: 'November 2026',
        ),
      ],
    );
  }

  @override
  Future<UtilsPaginatedList<EarlyPayoutEmployeeOptionModel>> fetchEmployees({
    required int companyId,
    required int payrollRunId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    employeeCalls.add({
      'companyId': companyId,
      'runId': payrollRunId,
      'search': search,
      'pageParams': pageParams,
    });
    return UtilsPaginatedList(
      count: 2,
      next: pageParams == null
          ? 'http://x/utils/?company_id=$companyId&payroll_run_id=$payrollRunId&employee=true&page=2'
          : null,
      results: const [_employee],
    );
  }

  @override
  Future<MyEarlyPayoutListResponse> fetchRequests({
    int? companyId,
    int? payrollRunId,
    String? employeeId,
    String? status,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) async {
    listCalls.add({
      'companyId': companyId,
      'payrollRunId': payrollRunId,
      'employeeId': employeeId,
      'status': status,
      'page': page,
    });
    return _page();
  }

  @override
  Future<MyEarlyPayoutDetailModel> createRequest({
    required int companyId,
    required String employeeId,
    required int payrollRunId,
    required String reason,
    String remarks = '',
  }) async {
    createCalls.add({
      'companyId': companyId,
      'employeeId': employeeId,
      'payrollRunId': payrollRunId,
      'reason': reason,
      'remarks': remarks,
    });
    return MyEarlyPayoutDetailModel.fromJson(const {'id': 42});
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _FakeRepository repository;
  late EmployeeEarlyPayoutsProvider provider;

  setUp(() {
    repository = _FakeRepository();
    provider = EmployeeEarlyPayoutsProvider(repository: repository);
  });

  test(
    'the employee filter stays unavailable until a payroll run is chosen',
    () async {
      await provider.fetchUtils();

      expect(provider.canFilterByEmployee, isFalse);
      expect(provider.filterEmployees, isEmpty);
      expect(repository.employeeCalls, isEmpty);
      expect(repository.listCalls.single['employeeId'], isNull);
    },
  );

  test('choosing a run loads its employees and narrows the list', () async {
    await provider.fetchUtils();

    await provider.selectRun(337);

    expect(provider.canFilterByEmployee, isTrue);
    expect(repository.employeeCalls.single['companyId'], 1);
    expect(repository.employeeCalls.single['runId'], 337);
    expect(provider.filterEmployees.single.employeeId, 'TCL99999');
    expect(repository.listCalls.last['payrollRunId'], 337);
  });

  test(
    'picking an employee sends employee_id and counts as a filter',
    () async {
      await provider.fetchUtils();
      await provider.selectRun(337);

      await provider.selectEmployee('TCL99999');

      expect(repository.listCalls.last['employeeId'], 'TCL99999');
      expect(repository.listCalls.last['page'], 1);
      expect(provider.selectedEmployeeId, 'TCL99999');
      expect(provider.hasActiveFilters, isTrue);
    },
  );

  test('changing or clearing the run drops the employee pick', () async {
    await provider.fetchUtils();
    await provider.selectRun(337);
    await provider.selectEmployee('TCL99999');

    await provider.selectRun(null);

    expect(provider.selectedEmployeeId, isNull);
    expect(provider.filterEmployees, isEmpty);
    expect(provider.canFilterByEmployee, isFalse);
    expect(repository.listCalls.last['employeeId'], isNull);
    // Nothing to look up without a run.
    expect(repository.employeeCalls, hasLength(1));
  });

  test('changing the company clears the run and the employee', () async {
    await provider.fetchUtils();
    await provider.selectRun(337);
    await provider.selectEmployee('TCL99999');

    await provider.selectCompany(2);

    expect(provider.selectedRunId, isNull);
    expect(provider.selectedEmployeeId, isNull);
    expect(provider.filterEmployees, isEmpty);
    expect(repository.listCalls.last['companyId'], 2);
    expect(repository.listCalls.last['employeeId'], isNull);
  });

  test('resetFilters clears the employee too', () async {
    await provider.fetchUtils();
    await provider.selectRun(337);
    await provider.selectEmployee('TCL99999');

    await provider.resetFilters();

    expect(provider.selectedEmployeeId, isNull);
    expect(provider.hasActiveFilters, isFalse);
    expect(repository.listCalls.last['employeeId'], isNull);
    expect(repository.listCalls.last['payrollRunId'], isNull);
  });

  test('the employee filter pages through "next"', () async {
    await provider.fetchUtils();
    await provider.selectRun(337);
    expect(provider.filterEmployeesHasMore, isTrue);

    await provider.loadMoreFilterEmployees();

    expect(repository.employeeCalls.last['pageParams'], {
      'company_id': '1',
      'payroll_run_id': '337',
      'employee': 'true',
      'page': '2',
    });
    expect(provider.filterEmployees, hasLength(2));
    expect(provider.filterEmployeesHasMore, isFalse);
  });

  test('searching employees without a run does nothing', () async {
    await provider.fetchUtils();

    await provider.searchFilterEmployees('admin');

    expect(repository.employeeCalls, isEmpty);
  });

  test(
    'the create form looks employees up for its own company and run',
    () async {
      await provider.fetchUtils();

      await provider.loadFormEmployees(companyId: 2, payrollRunId: 500);

      expect(repository.employeeCalls.last['companyId'], 2);
      expect(repository.employeeCalls.last['runId'], 500);
      expect(provider.formEmployees.single.employeeId, 'TCL99999');
      expect(provider.formEmployeesHasMore, isTrue);
      expect(provider.formEmployeesLoading, isFalse);
      // The filter drawer's state is untouched.
      expect(provider.filterEmployees, isEmpty);
      expect(provider.selectedRunId, isNull);

      await provider.searchFormEmployees(
        companyId: 2,
        payrollRunId: 500,
        query: 'admin',
      );
      expect(repository.employeeCalls.last['search'], 'admin');

      provider.clearFormEmployees();
      expect(provider.formEmployees, isEmpty);
    },
  );

  testWidgets('createRequest sends the company, employee and run', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ToastificationWrapper(child: MaterialApp(home: SizedBox())),
    );
    await provider.fetchUtils();
    final listCalls = repository.listCalls.length;

    final id = await provider.createRequest(
      companyId: 1,
      employeeId: 'TCL99999',
      payrollRunId: 337,
      reason: 'Medical expense',
      remarks: 'urgent',
    );
    await tester.pump(const Duration(seconds: 10));

    expect(id, 42);
    expect(repository.createCalls.single, {
      'companyId': 1,
      'employeeId': 'TCL99999',
      'payrollRunId': 337,
      'reason': 'Medical expense',
      'remarks': 'urgent',
    });
    expect(provider.createStatus, DataUiStatus.loaded);
    expect(repository.listCalls.length, listCalls + 1);
  });
}
