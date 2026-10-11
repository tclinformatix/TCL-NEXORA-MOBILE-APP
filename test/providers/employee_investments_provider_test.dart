import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/investmentManagement/investment_models.dart';
import 'package:nexora/models/utils_paginated_list_model.dart';
import 'package:nexora/providers/investmentManagementProviders/employee_investments_provider.dart';
import 'package:nexora/repositories/investmentManagementRepositories/employee_investment_repository.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:toastification/toastification.dart';

InvestmentListResponse _page() {
  return InvestmentListResponse.fromJson({
    'count': 1,
    'total_pages': 1,
    'current_page': 1,
    'page_size': 20,
    'results': [
      {
        'id': 5,
        'employee_details': {
          'employee_id': 'TCL8016',
          'employee_full_name': 'Md. Uzzal Hossain',
        },
        'fiscal_year': '2026',
        'investment_type': 'Stocks',
        'investment_amount': '1000.00',
        'declaration_status': 'Draft',
      },
    ],
  });
}

const _employee = InvestmentEmployeeOptionModel(
  employeeId: 'TCL99999',
  firstName: 'TCL',
  lastName: 'Admin',
);

/// Records every call and serves canned responses.
class _FakeRepository implements EmployeeInvestmentRepository {
  final List<Map<String, dynamic>> listCalls = [];
  final List<Map<String, dynamic>> employeeCalls = [];
  final List<InvestmentFormData> createCalls = [];

  @override
  Future<InvestmentUtilsResponse> fetchStaticUtils() async {
    return InvestmentUtilsResponse.fromJson({
      'companies': [
        {'id': 1, 'name': 'Tanvir Constructions Limited'},
        {'id': 2, 'name': 'Second Company'},
      ],
      'investment_type': {'Stocks': 'Stocks (Equities)'},
      'declaration_status': {'Draft': 'Draft', 'Pending': 'Pending'},
    });
  }

  @override
  Future<UtilsPaginatedList<InvestmentEmployeeOptionModel>> fetchEmployees({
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
      next: pageParams == null
          ? 'http://x/utils/?company_id=$companyId&employee=true&employees_page=2'
          : null,
      results: const [_employee],
    );
  }

  @override
  Future<InvestmentListResponse> fetchInvestments({
    int? companyId,
    String? employeeId,
    String? investmentType,
    String? fiscalYear,
    String? status,
    String? search,
    int? page,
    int pageSize = 20,
  }) async {
    listCalls.add({
      'companyId': companyId,
      'employeeId': employeeId,
      'investmentType': investmentType,
      'fiscalYear': fiscalYear,
      'status': status,
      'search': search,
      'page': page,
    });
    return _page();
  }

  @override
  Future<InvestmentDetailModel> createInvestment(
    InvestmentFormData data,
  ) async {
    createCalls.add(data);
    return InvestmentDetailModel.fromJson(const {'id': 42});
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _FakeRepository repository;
  late EmployeeInvestmentsProvider provider;

  setUp(() {
    repository = _FakeRepository();
    provider = EmployeeInvestmentsProvider(repository: repository);
  });

  test(
    'the first company is selected, and scopes the list and the employees',
    () async {
      await provider.fetchUtils();

      expect(provider.selectedCompanyId, 1);
      expect(provider.selectedCompany?.name, 'Tanvir Constructions Limited');
      expect(provider.investmentTypes, {'Stocks': 'Stocks (Equities)'});
      expect(provider.statuses.keys, ['Draft', 'Pending']);
      expect(repository.listCalls.single['companyId'], 1);
      expect(repository.listCalls.single['employeeId'], isNull);
      expect(repository.employeeCalls.single['companyId'], 1);
      expect(provider.filterEmployees.single.employeeId, 'TCL99999');
      expect(provider.listStatus, DataUiStatus.loaded);
      expect(provider.hasActiveFilters, isFalse);
    },
  );

  test('picking an employee, year, type and status narrows the list', () async {
    await provider.fetchUtils();

    await provider.selectEmployee('TCL99999');
    await provider.selectFiscalYear('2026');
    await provider.selectInvestmentType('Stocks');
    await provider.selectStatus('Draft');

    final call = repository.listCalls.last;
    expect(call['companyId'], 1);
    expect(call['employeeId'], 'TCL99999');
    expect(call['fiscalYear'], '2026');
    expect(call['investmentType'], 'Stocks');
    expect(call['status'], 'Draft');
    expect(call['page'], 1);
    expect(provider.hasActiveFilters, isTrue);
  });

  test(
    'changing the company drops the employee pick and reloads its employees',
    () async {
      await provider.fetchUtils();
      await provider.selectEmployee('TCL99999');

      await provider.selectCompany(2);

      expect(provider.selectedEmployeeId, isNull);
      expect(repository.employeeCalls.last['companyId'], 2);
      expect(repository.listCalls.last['companyId'], 2);
      expect(repository.listCalls.last['employeeId'], isNull);
    },
  );

  test(
    'resetFilters returns to the first company with nothing narrowed',
    () async {
      await provider.fetchUtils();
      await provider.selectCompany(2);
      await provider.selectEmployee('TCL99999');
      await provider.selectFiscalYear('2026');
      await provider.selectStatus('Draft');
      await provider.handleSearch('stocks');

      await provider.resetFilters();

      expect(provider.selectedCompanyId, 1);
      expect(provider.selectedEmployeeId, isNull);
      expect(provider.selectedFiscalYear, isNull);
      expect(provider.selectedStatus, isNull);
      expect(provider.searchQuery, isEmpty);
      expect(provider.hasActiveFilters, isFalse);
      expect(repository.listCalls.last['companyId'], 1);
      expect(repository.listCalls.last['fiscalYear'], isNull);
      expect(repository.employeeCalls.last['companyId'], 1);
    },
  );

  test('the employee filter pages through "next"', () async {
    await provider.fetchUtils();
    expect(provider.filterEmployeesHasMore, isTrue);

    await provider.loadMoreFilterEmployees();

    expect(repository.employeeCalls.last['pageParams'], {
      'company_id': '1',
      'employee': 'true',
      'employees_page': '2',
    });
    expect(provider.filterEmployees, hasLength(2));
    expect(provider.filterEmployeesHasMore, isFalse);
  });

  test('the create form looks employees up for its own company', () async {
    await provider.fetchUtils();

    await provider.loadFormEmployees(companyId: 2);

    expect(repository.employeeCalls.last['companyId'], 2);
    expect(provider.formEmployees.single.employeeId, 'TCL99999');
    expect(provider.formEmployeesLoading, isFalse);
    // The filter drawer's state is untouched.
    expect(provider.selectedCompanyId, 1);

    await provider.searchFormEmployees(companyId: 2, query: 'admin');
    expect(repository.employeeCalls.last['search'], 'admin');

    provider.clearFormEmployees();
    expect(provider.formEmployees, isEmpty);
  });

  test('changing the page size goes back to page one', () async {
    await provider.fetchUtils();

    await provider.changePageSize(50);

    expect(provider.pageSize, 50);
    expect(repository.listCalls.last['page'], 1);
  });

  testWidgets('createInvestment sends the form data and returns the new id', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ToastificationWrapper(child: MaterialApp(home: SizedBox())),
    );
    await provider.fetchUtils();
    final listCalls = repository.listCalls.length;
    final data = InvestmentFormData(
      employeeId: 'TCL99999',
      fiscalYear: '2026',
      investmentType: 'Stocks',
      amount: 1500,
      investmentDate: DateTime(2026, 9, 15),
    );

    final id = await provider.createInvestment(data);
    await tester.pump(const Duration(seconds: 10));

    expect(id, 42);
    expect(repository.createCalls.single, same(data));
    expect(provider.createStatus, DataUiStatus.loaded);
    expect(repository.listCalls.length, listCalls + 1);
  });
}
