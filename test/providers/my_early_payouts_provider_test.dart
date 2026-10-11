import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/salaryAdvance/my_early_payout_models.dart';
import 'package:nexora/models/utils_paginated_list_model.dart';
import 'package:nexora/providers/salaryAdvanceProviders/my_early_payouts_provider.dart';
import 'package:nexora/repositories/salaryAdvanceRepositories/my_early_payout_repository.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:toastification/toastification.dart';

MyEarlyPayoutListResponse _page({int page = 1, int totalPages = 1}) {
  return MyEarlyPayoutListResponse(
    count: 1,
    totalPages: totalPages,
    currentPage: page,
    pageSize: 10,
    next: null,
    previous: null,
    results: [
      MyEarlyPayoutListItemModel(
        id: 3,
        employeeId: 'TCL99999',
        employeeName: 'TCL Informatix Ltd Admin',
        payrollRunId: 336,
        payrollRunName: 'payout test 3',
        payPeriodName: 'February 2027',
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

UtilsPaginatedList<MyEarlyPayoutRunOptionModel> _runs(
  List<int> ids, {
  String? next,
}) {
  return UtilsPaginatedList(
    count: ids.length,
    next: next,
    results: [
      for (final id in ids)
        MyEarlyPayoutRunOptionModel(
          id: id,
          runName: 'run $id',
          periodName: 'period $id',
        ),
    ],
  );
}

/// Records every call and serves canned responses.
class _FakeRepository implements MyEarlyPayoutRepository {
  final List<Map<String, dynamic>> listCalls = [];
  final List<Map<String, dynamic>> runCalls = [];
  final List<Map<String, dynamic>> createCalls = [];
  List<MyEarlyPayoutCompanyModel> companies = const [
    MyEarlyPayoutCompanyModel(id: 1, name: 'Tanvir Constructions Limited'),
    MyEarlyPayoutCompanyModel(id: 2, name: 'Second Company'),
  ];
  Object? createError;
  Object? runsError;

  @override
  Future<MyEarlyPayoutUtilsResponse> fetchStaticUtils() async {
    return MyEarlyPayoutUtilsResponse(
      companies: companies,
      statuses: const {'DRAFT': 'Draft', 'PENDING': 'Pending Approval'},
    );
  }

  @override
  Future<UtilsPaginatedList<MyEarlyPayoutRunOptionModel>> fetchPayrollRuns({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    runCalls.add({
      'companyId': companyId,
      'search': search,
      'pageParams': pageParams,
    });
    final error = runsError;
    if (error != null) throw error;
    if (pageParams != null) return _runs([336]);
    return _runs([
      337,
    ], next: 'http://x/utils/?company_id=$companyId&payroll_run=true&page=2');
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
  }) async {
    listCalls.add({
      'companyId': companyId,
      'payrollRunId': payrollRunId,
      'status': status,
      'search': search,
      'page': page,
      'pageSize': pageSize,
    });
    return _page(page: page ?? 1, totalPages: 3);
  }

  @override
  Future<MyEarlyPayoutDetailModel> createRequest({
    required int payrollRunId,
    required String reason,
    String remarks = '',
  }) async {
    createCalls.add({
      'run': payrollRunId,
      'reason': reason,
      'remarks': remarks,
    });
    final error = createError;
    if (error != null) throw error;
    return MyEarlyPayoutDetailModel.fromJson(const {'id': 42});
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _FakeRepository repository;
  late MyEarlyPayoutsProvider provider;

  setUp(() {
    repository = _FakeRepository();
    provider = MyEarlyPayoutsProvider(repository: repository);
  });

  test(
    'fetchUtils auto-selects the first company, then loads runs and list',
    () async {
      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.loaded);
      expect(provider.selectedCompanyId, 1);
      expect(provider.statuses.keys, ['DRAFT', 'PENDING']);
      expect(provider.filterRuns.single.id, 337);
      expect(provider.filterRunsHasMore, isTrue);
      expect(provider.listStatus, DataUiStatus.loaded);
      expect(provider.items.single.id, 3);
      expect(repository.runCalls.single['companyId'], 1);
      expect(repository.listCalls.single, {
        'companyId': 1,
        'payrollRunId': null,
        'status': null,
        'search': '',
        'page': 1,
        'pageSize': 20,
      });
    },
  );

  test('an account with no company still gets an unscoped list', () async {
    repository.companies = const [];

    await provider.fetchUtils();

    expect(provider.selectedCompanyId, isNull);
    expect(repository.runCalls, isEmpty);
    expect(repository.listCalls.single['companyId'], isNull);
    expect(provider.listStatus, DataUiStatus.loaded);
  });

  test('changing company clears the run filter and reloads both', () async {
    await provider.fetchUtils();
    await provider.selectRun(337);
    expect(provider.hasActiveFilters, isTrue);

    await provider.selectCompany(2);

    expect(provider.selectedCompanyId, 2);
    expect(provider.selectedRunId, isNull);
    expect(repository.runCalls.last['companyId'], 2);
    expect(repository.listCalls.last['companyId'], 2);
    expect(repository.listCalls.last['payrollRunId'], isNull);
    expect(repository.listCalls.last['page'], 1);
  });

  test(
    'run, status and search filters reload the list from page one',
    () async {
      await provider.fetchUtils();
      await provider.goToNextPage();

      await provider.selectRun(337);
      expect(repository.listCalls.last['payrollRunId'], 337);
      expect(repository.listCalls.last['page'], 1);

      await provider.selectStatus('DRAFT');
      expect(repository.listCalls.last['status'], 'DRAFT');

      await provider.handleSearch('  medical ');
      expect(repository.listCalls.last['search'], 'medical');
      expect(provider.searchQuery, 'medical');

      await provider.clearSearch();
      expect(repository.listCalls.last['search'], '');
    },
  );

  test(
    'the run filter pages through "next" without hardcoding a param name',
    () async {
      await provider.fetchUtils();

      await provider.loadMoreFilterRuns();

      expect(repository.runCalls.last['pageParams'], {
        'company_id': '1',
        'payroll_run': 'true',
        'page': '2',
      });
      expect(provider.filterRuns.map((run) => run.id), [337, 336]);
      expect(provider.filterRunsHasMore, isFalse);
    },
  );

  test('a failing run lookup is non-fatal', () async {
    repository.runsError = ApiException(message: 'boom');

    await provider.fetchUtils();

    expect(provider.utilsStatus, DataUiStatus.loaded);
    expect(provider.filterRuns, isEmpty);
    expect(provider.listStatus, DataUiStatus.loaded);
  });

  test(
    'resetFilters keeps the page size and returns to the first company',
    () async {
      await provider.fetchUtils();
      await provider.selectCompany(2);
      await provider.selectStatus('DRAFT');
      await provider.handleSearch('x');
      await provider.changePageSize(50);

      await provider.resetFilters();

      expect(provider.selectedCompanyId, 1);
      expect(provider.hasActiveFilters, isFalse);
      expect(repository.listCalls.last, {
        'companyId': 1,
        'payrollRunId': null,
        'status': null,
        'search': '',
        'page': 1,
        'pageSize': 50,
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
    'the create form has its own run list, independent of the filter',
    () async {
      await provider.fetchUtils();
      final filterRuns = provider.filterRuns;

      await provider.loadFormRuns(companyId: 2);

      expect(repository.runCalls.last['companyId'], 2);
      expect(provider.formRuns.single.id, 337);
      expect(provider.formRunsHasMore, isTrue);
      expect(provider.formRunsLoading, isFalse);
      expect(provider.filterRuns, filterRuns);
      expect(provider.selectedCompanyId, 1);

      await provider.searchFormRuns(companyId: 2, query: 'test 4');
      expect(repository.runCalls.last['search'], 'test 4');

      provider.clearFormRuns();
      expect(provider.formRuns, isEmpty);
    },
  );

  // Creating toasts its outcome, which needs a mounted ToastificationWrapper.
  Future<void> pumpToastHost(WidgetTester tester) async {
    await tester.pumpWidget(
      const ToastificationWrapper(child: MaterialApp(home: SizedBox())),
    );
  }

  testWidgets('createRequest returns the new id and refreshes the list', (
    tester,
  ) async {
    await pumpToastHost(tester);
    await provider.fetchUtils();
    final listCalls = repository.listCalls.length;

    final id = await provider.createRequest(
      payrollRunId: 337,
      reason: 'Medical expense',
      remarks: 'urgent',
    );
    await tester.pump(const Duration(seconds: 10));

    expect(id, 42);
    expect(repository.createCalls.single, {
      'run': 337,
      'reason': 'Medical expense',
      'remarks': 'urgent',
    });
    expect(repository.listCalls.length, listCalls + 1);
    expect(provider.createStatus, DataUiStatus.loaded);
  });

  testWidgets('createRequest returns null when the API rejects it', (
    tester,
  ) async {
    await pumpToastHost(tester);
    repository.createError = ApiException(message: 'Run is not approved');
    await provider.fetchUtils();
    final listCalls = repository.listCalls.length;

    final id = await provider.createRequest(
      payrollRunId: 337,
      reason: 'Medical expense',
    );
    await tester.pump(const Duration(seconds: 10));

    expect(id, isNull);
    expect(provider.createStatus, DataUiStatus.error);
    // Nothing changed server-side, so nothing is refetched.
    expect(repository.listCalls.length, listCalls);
  });
}
