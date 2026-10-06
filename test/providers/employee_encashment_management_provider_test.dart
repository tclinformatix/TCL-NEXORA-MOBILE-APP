import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toastification/toastification.dart';
import 'package:nexora/models/leaveManagement/employee_encashment_management_models.dart';
import 'package:nexora/models/leaveManagement/employee_leave_management_models.dart';
import 'package:nexora/models/leaveManagement/my_encashment_request_models.dart';
import 'package:nexora/models/utils_paginated_list_model.dart';
import 'package:nexora/providers/leaveManagementProviders/employee_encashment_management_provider.dart';
import 'package:nexora/repositories/leaveManagementRepositories/employee_encashment_management_repository.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/utils/common_primitives.dart';

EmployeeLeaveEmployeeOptionModel _employee(String id) {
  return EmployeeLeaveEmployeeOptionModel(
    employeeId: id,
    firstName: 'First',
    middleName: '',
    lastName: id,
    departmentName: 'Top Management',
    designationTitle: 'Director',
  );
}

MyEncashmentListResponse _page({int page = 1, int totalPages = 1}) {
  return MyEncashmentListResponse(
    count: 1,
    totalPages: totalPages,
    currentPage: page,
    pageSize: 20,
    next: null,
    previous: null,
    results: [
      MyEncashmentListItemModel(
        id: 6,
        employee: const MyEncashmentEmployeeModel(
          employeeId: 'TCL10002',
          fullName: 'Md. Masudur Rahman',
          status: 'Active',
          department: 'Top Management',
          designation: 'Director',
        ),
        numberOfDaysRequested: 1,
        totalAmountEncashed: 0,
        status: 'Draft',
        statusDisplay: 'Draft',
        createdByHr: true,
        createdAt: DateTime(2026, 10, 5),
        canEdit: true,
        canCancel: true,
      ),
    ],
  );
}

/// Records every call and serves canned responses.
class _FakeRepository implements EmployeeEncashmentManagementRepository {
  final List<Map<String, dynamic>> listCalls = [];
  final List<Map<String, dynamic>> employeeCalls = [];
  final List<Map<String, dynamic>> createCalls = [];
  final List<Map<String, dynamic>> encashableCalls = [];
  List<EmployeeLeaveCompanyModel> companies = const [
    EmployeeLeaveCompanyModel(id: 1, name: 'Tanvir', shortName: 'TCL'),
    EmployeeLeaveCompanyModel(id: 2, name: 'Other', shortName: 'OTH'),
  ];
  Object? staticError;
  Object? createError;
  bool hasMoreEmployees = false;

  @override
  Future<EmployeeEncashmentUtilsResponse> fetchStaticUtils() async {
    final error = staticError;
    if (error != null) throw error;
    return EmployeeEncashmentUtilsResponse(
      companies: companies,
      statuses: const {'Draft': 'Draft', 'Pending': 'Pending'},
    );
  }

  @override
  Future<UtilsPaginatedList<EmployeeLeaveEmployeeOptionModel>> fetchEmployees({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    employeeCalls.add({
      'companyId': companyId,
      'search': search,
      'pageParams': pageParams,
    });
    return UtilsPaginatedList(
      count: 2,
      next: hasMoreEmployees && pageParams == null
          ? 'http://x/utils/?employee=true&employees_page=2&company_id=$companyId'
          : null,
      results: [_employee('TCL$companyId${pageParams == null ? 'A' : 'B'}')],
    );
  }

  @override
  Future<MyEncashableModel> fetchEncashable({
    required String employeeId,
    int? companyId,
    int? year,
    int? encashmentId,
  }) async {
    encashableCalls.add({'employeeId': employeeId, 'companyId': companyId});
    return const MyEncashableModel(
      year: 2026,
      leaveType: 'Earned Leave',
      eligibilityMonthsRequired: 12,
      monthsOfService: 24,
      earnedLeaveBalance: 13,
      pendingLeaveDays: 0,
      usableBalance: 13,
      encashmentPercentage: 10,
      maxEncashableDays: 1,
      requestsAllowedPerYear: 2,
      requestsUsedThisYear: 0,
      requestsRemaining: 2,
      salaryPerDay: 4000,
      estimatedMaxAmount: 4000,
      canEncash: true,
      reasons: [],
    );
  }

  @override
  Future<MyEncashmentListResponse> fetchRequests({
    int? companyId,
    String? employeeId,
    String? status,
    int? year,
    int? page,
    int pageSize = 20,
    String? search,
  }) async {
    listCalls.add({
      'companyId': companyId,
      'employeeId': employeeId,
      'status': status,
      'year': year,
      'page': page,
      'pageSize': pageSize,
      'search': search,
    });
    return _page(page: page ?? 1, totalPages: 3);
  }

  @override
  Future<MyEncashmentDetailModel> createRequest({
    required String employeeId,
    required int numberOfDays,
    required String employeeComments,
  }) async {
    createCalls.add({
      'employeeId': employeeId,
      'days': numberOfDays,
      'comments': employeeComments,
    });
    final error = createError;
    if (error != null) throw error;
    return MyEncashmentDetailModel.fromJson(const {'id': 42});
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _FakeRepository repository;
  late EmployeeEncashmentManagementProvider provider;

  setUp(() {
    repository = _FakeRepository();
    provider = EmployeeEncashmentManagementProvider(repository: repository);
  });

  test(
    'fetchUtils selects the first company, loads its employees, then the list',
    () async {
      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.loaded);
      expect(provider.selectedCompanyId, 1);
      expect(provider.selectedCompany?.name, 'Tanvir');
      expect(provider.statuses.keys, ['Draft', 'Pending']);
      expect(provider.filterEmployees.single.employeeId, 'TCL1A');
      expect(repository.employeeCalls.single['companyId'], 1);
      expect(provider.listStatus, DataUiStatus.loaded);
      expect(provider.items.single.id, 6);
      expect(provider.totalPages, 3);
      // company_id is always sent; nothing else narrows the first load.
      expect(repository.listCalls.single, {
        'companyId': 1,
        'employeeId': null,
        'status': null,
        'year': null,
        'page': 1,
        'pageSize': 20,
        'search': null,
      });
      expect(provider.hasActiveFilters, isFalse);
    },
  );

  test('no companies leaves the list unloaded', () async {
    repository.companies = const [];

    await provider.fetchUtils();

    expect(provider.utilsStatus, DataUiStatus.loaded);
    expect(provider.selectedCompany, isNull);
    expect(repository.listCalls, isEmpty);
    expect(provider.listStatus, DataUiStatus.initial);
  });

  test(
    'a failed static load puts the screen into the utils-error state',
    () async {
      repository.staticError = ApiException(message: 'Server unavailable');

      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.error);
      expect(provider.utilsError, 'Server unavailable');
      expect(repository.listCalls, isEmpty);
    },
  );

  test(
    'changing company clears the employee, reloads its employees and the list',
    () async {
      await provider.fetchUtils();
      await provider.selectEmployee('TCL1A');
      expect(repository.listCalls.last['employeeId'], 'TCL1A');

      await provider.selectCompany(2);

      expect(provider.selectedCompanyId, 2);
      expect(provider.selectedEmployeeId, isNull);
      expect(provider.filterEmployees.single.employeeId, 'TCL2A');
      expect(repository.employeeCalls.last['companyId'], 2);
      expect(repository.listCalls.last['companyId'], 2);
      expect(repository.listCalls.last['employeeId'], isNull);
      expect(repository.listCalls.last['page'], 1);
    },
  );

  test(
    'employee, status and year filters each reload the list from page 1',
    () async {
      await provider.fetchUtils();
      await provider.goToNextPage();

      await provider.selectEmployee('TCL1A');
      expect(repository.listCalls.last['employeeId'], 'TCL1A');
      expect(repository.listCalls.last['page'], 1);

      await provider.selectStatus('Draft');
      expect(repository.listCalls.last['status'], 'Draft');

      await provider.selectYear(2025);
      expect(repository.listCalls.last['year'], 2025);
      expect(repository.listCalls.last['employeeId'], 'TCL1A');
      expect(provider.hasActiveFilters, isTrue);
    },
  );

  test('search is trimmed, sent, and cleared', () async {
    await provider.fetchUtils();

    await provider.handleSearch('  masud ');
    expect(repository.listCalls.last['search'], 'masud');
    expect(repository.listCalls.last['page'], 1);
    expect(provider.hasActiveFilters, isTrue);

    await provider.clearSearch();
    expect(repository.listCalls.last['search'], isNull);
    expect(provider.hasActiveFilters, isFalse);
  });

  test('the employee filter searches server-side and loads more', () async {
    repository.hasMoreEmployees = true;
    await provider.fetchUtils();
    expect(provider.filterEmployeesHasMore, isTrue);

    await provider.loadMoreFilterEmployees();
    expect(repository.employeeCalls.last['pageParams'], {
      'employee': 'true',
      'employees_page': '2',
      'company_id': '1',
    });
    expect(provider.filterEmployees.map((e) => e.employeeId), [
      'TCL1A',
      'TCL1B',
    ]);

    await provider.searchFilterEmployees('rahman');
    expect(repository.employeeCalls.last['search'], 'rahman');
    expect(repository.employeeCalls.last['pageParams'], isNull);
  });

  test(
    'resetFilters returns to the first company and clears everything but the page size',
    () async {
      await provider.fetchUtils();
      await provider.selectCompany(2);
      await provider.selectEmployee('TCL2A');
      await provider.selectStatus('Draft');
      await provider.selectYear(2025);
      await provider.handleSearch('x');
      await provider.changePageSize(50);

      await provider.resetFilters();

      expect(provider.selectedCompanyId, 1);
      expect(provider.hasActiveFilters, isFalse);
      expect(repository.listCalls.last, {
        'companyId': 1,
        'employeeId': null,
        'status': null,
        'year': null,
        'page': 1,
        'pageSize': 50,
        'search': null,
      });
    },
  );

  test('pagination moves between pages and respects the bounds', () async {
    await provider.fetchUtils();

    await provider.goToNextPage();
    expect(repository.listCalls.last['page'], 2);

    await provider.goToLastPage();
    expect(repository.listCalls.last['page'], 3);
    expect(provider.canGoNext, isFalse);

    final callsBefore = repository.listCalls.length;
    await provider.goToNextPage();
    await provider.jumpToPage(9);
    expect(repository.listCalls.length, callsBefore);

    await provider.goToPreviousPage();
    expect(repository.listCalls.last['page'], 2);
  });

  test(
    'form employees are scoped to the form company, independent of the filter',
    () async {
      await provider.fetchUtils();
      final filterBefore = provider.filterEmployees.single.employeeId;

      await provider.loadFormEmployees(companyId: 2);

      expect(provider.formEmployees.single.employeeId, 'TCL2A');
      expect(provider.filterEmployees.single.employeeId, filterBefore);
      expect(repository.employeeCalls.last['companyId'], 2);

      await provider.searchFormEmployees(companyId: 2, query: 'abc');
      expect(repository.employeeCalls.last['search'], 'abc');
    },
  );

  test('the create form loads the picked employee’s summary', () async {
    final summary = await provider.fetchEncashableForCreate(
      employeeId: 'TCL10002',
      companyId: 1,
    );

    expect(summary.canEncash, isTrue);
    expect(repository.encashableCalls.single, {
      'employeeId': 'TCL10002',
      'companyId': 1,
    });
  });

  // Creating toasts its outcome, which needs a mounted ToastificationWrapper.
  Future<void> pumpToastHost(WidgetTester tester) async {
    await tester.pumpWidget(
      const ToastificationWrapper(child: MaterialApp(home: SizedBox())),
    );
  }

  testWidgets(
    'createRequest sends the employee, returns the new id and refreshes the list',
    (tester) async {
      await pumpToastHost(tester);
      await provider.fetchUtils();
      final listCalls = repository.listCalls.length;

      final id = await provider.createRequest(
        employeeId: 'TCL10002',
        numberOfDays: 1,
        employeeComments: 'Medical expense',
      );
      await tester.pump(const Duration(seconds: 10));

      expect(id, 42);
      expect(repository.createCalls.single, {
        'employeeId': 'TCL10002',
        'days': 1,
        'comments': 'Medical expense',
      });
      expect(repository.listCalls.length, listCalls + 1);
      expect(repository.listCalls.last['page'], 1);
      expect(provider.createStatus, DataUiStatus.loaded);
    },
  );

  testWidgets('createRequest returns null when the API rejects it', (
    tester,
  ) async {
    await pumpToastHost(tester);
    repository.createError = ApiException(message: 'Limit exceeded');
    await provider.fetchUtils();
    final listCalls = repository.listCalls.length;

    final id = await provider.createRequest(
      employeeId: 'TCL10002',
      numberOfDays: 5,
      employeeComments: '',
    );
    await tester.pump(const Duration(seconds: 10));

    expect(id, isNull);
    expect(provider.createStatus, DataUiStatus.error);
    // Nothing changed server-side, so nothing is refetched.
    expect(repository.listCalls.length, listCalls);
  });
}
