import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toastification/toastification.dart';
import 'package:nexora/models/leaveManagement/my_encashment_request_models.dart';
import 'package:nexora/providers/leaveManagementProviders/my_encashment_requests_provider.dart';
import 'package:nexora/repositories/leaveManagementRepositories/my_encashment_request_repository.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/utils/common_primitives.dart';

MyEncashableModel _encashable({int year = 2026, int? openRequestId}) {
  return MyEncashableModel(
    year: year,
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
    openRequestId: openRequestId,
    salaryPerDay: 4000,
    estimatedMaxAmount: 4000,
    canEncash: true,
    reasons: const [],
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
        createdByHr: false,
        createdAt: DateTime(2026, 10, 5),
        canEdit: true,
        canCancel: true,
      ),
    ],
  );
}

/// Records every call and serves canned responses.
class _FakeRepository implements MyEncashmentRequestRepository {
  final List<Map<String, dynamic>> listCalls = [];
  final List<int?> summaryYears = [];
  final List<Map<String, dynamic>> createCalls = [];
  Object? summaryError;
  Object? createError;

  @override
  Future<MyEncashmentUtilsResponse> fetchStaticUtils() async {
    return const MyEncashmentUtilsResponse(
      statuses: {'Draft': 'Draft', 'Pending': 'Pending'},
    );
  }

  @override
  Future<MyEncashableModel> fetchEncashable({
    int? year,
    int? encashmentId,
  }) async {
    summaryYears.add(year);
    final error = summaryError;
    if (error != null) throw error;
    return _encashable(year: year ?? 2026);
  }

  @override
  Future<MyEncashmentListResponse> fetchRequests({
    String? status,
    int? year,
    int? page,
    int pageSize = 20,
  }) async {
    listCalls.add({
      'status': status,
      'year': year,
      'page': page,
      'pageSize': pageSize,
    });
    return _page(page: page ?? 1, totalPages: 3);
  }

  @override
  Future<MyEncashmentDetailModel> createRequest({
    required int numberOfDays,
    required String employeeComments,
  }) async {
    createCalls.add({'days': numberOfDays, 'comments': employeeComments});
    final error = createError;
    if (error != null) throw error;
    return MyEncashmentDetailModel.fromJson(const {'id': 42});
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _FakeRepository repository;
  late MyEncashmentRequestsProvider provider;

  setUp(() {
    repository = _FakeRepository();
    provider = MyEncashmentRequestsProvider(repository: repository);
  });

  test(
    'fetchUtils loads statuses, then the summary and the first page',
    () async {
      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.loaded);
      expect(provider.statuses.keys, ['Draft', 'Pending']);
      expect(provider.summaryStatus, DataUiStatus.loaded);
      expect(provider.encashable?.year, 2026);
      expect(provider.listStatus, DataUiStatus.loaded);
      expect(provider.items.single.id, 6);
      expect(provider.totalPages, 3);
      // No year selected: the backend default applies to both requests.
      expect(repository.summaryYears, [null]);
      expect(repository.listCalls.single, {
        'status': null,
        'year': null,
        'page': 1,
        'pageSize': 20,
      });
    },
  );

  test('a failed summary does not block the list', () async {
    repository.summaryError = ApiException(message: 'No earned leave policy');

    await provider.fetchUtils();

    expect(provider.summaryStatus, DataUiStatus.error);
    expect(provider.summaryError, 'No earned leave policy');
    expect(provider.encashable, isNull);
    expect(provider.utilsStatus, DataUiStatus.loaded);
    expect(provider.listStatus, DataUiStatus.loaded);
  });

  test('the year filter drives both the summary and the list', () async {
    await provider.fetchUtils();

    await provider.selectYear(2025);

    expect(repository.summaryYears.last, 2025);
    expect(repository.listCalls.last['year'], 2025);
    expect(repository.listCalls.last['page'], 1);
    expect(provider.encashable?.year, 2025);
    expect(provider.hasActiveFilters, isTrue);
  });

  test('the status filter only reloads the list', () async {
    await provider.fetchUtils();
    final summaryCalls = repository.summaryYears.length;

    await provider.selectStatus('Draft');

    expect(repository.listCalls.last['status'], 'Draft');
    expect(repository.summaryYears.length, summaryCalls);
  });

  test('resetFilters clears both filters but keeps the page size', () async {
    await provider.fetchUtils();
    await provider.selectStatus('Draft');
    await provider.selectYear(2025);
    await provider.changePageSize(50);

    await provider.resetFilters();

    expect(provider.hasActiveFilters, isFalse);
    expect(repository.listCalls.last, {
      'status': null,
      'year': null,
      'page': 1,
      'pageSize': 50,
    });
    expect(repository.summaryYears.last, isNull);
  });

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

  // Creating toasts its outcome, which needs a mounted ToastificationWrapper.
  Future<void> pumpToastHost(WidgetTester tester) async {
    await tester.pumpWidget(
      const ToastificationWrapper(child: MaterialApp(home: SizedBox())),
    );
  }

  testWidgets(
    'createRequest returns the new id and refreshes summary and list',
    (tester) async {
      await pumpToastHost(tester);
      await provider.fetchUtils();
      final summaryCalls = repository.summaryYears.length;
      final listCalls = repository.listCalls.length;

      final id = await provider.createRequest(
        numberOfDays: 1,
        employeeComments: 'Medical expense',
      );
      await tester.pump(const Duration(seconds: 10));

      expect(id, 42);
      expect(repository.createCalls.single, {
        'days': 1,
        'comments': 'Medical expense',
      });
      expect(repository.summaryYears.length, summaryCalls + 1);
      expect(repository.listCalls.length, listCalls + 1);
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
