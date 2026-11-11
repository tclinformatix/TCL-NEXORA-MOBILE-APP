import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/payroll/pay_period_models.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/payrollProviders/pay_period_details_provider.dart';
import 'package:nexora/providers/payrollProviders/pay_period_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;
import '../helpers/pay_period_fixtures.dart';

/// A tree with toasts and a permissions provider that denies [denied] actions,
/// and the context to run the permission checks with.
Future<BuildContext> _pumpApp(
  WidgetTester tester, {
  Set<String> denied = const {},
}) async {
  late BuildContext captured;
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
        ChangeNotifierProvider<PermissionsProvider>.value(
          value: FakePermissionsProvider(denied: denied),
        ),
      ],
      child: ToastificationWrapper(
        child: MaterialApp(
          home: Builder(
            builder: (context) {
              captured = context;
              return const SizedBox();
            },
          ),
        ),
      ),
    ),
  );
  return captured;
}

/// The toast manager is global: let any toast a test raised expire.
Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

/// A loaded list provider that holds the `update` permission.
Future<PayPeriodProvider> _loadedWithUpdate(
  WidgetTester tester,
  FakePayPeriodRepository repo,
) async {
  final context = await _pumpApp(tester);
  final provider = PayPeriodProvider(repository: repo);
  await provider.checkActionPermissions(context: context, forceRefresh: true);
  await provider.fetchUtils();
  return provider;
}

void main() {
  group('PayPeriodProvider — loading', () {
    test('selects the first company and loads its periods', () async {
      final repo = FakePayPeriodRepository();
      final provider = PayPeriodProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.loaded);
      expect(provider.selectedCompanyId, 7);
      expect(provider.statusOptions.map((s) => s.value), [
        'OPEN',
        'PROCESSING',
        'CLOSED',
        'FINALIZED',
      ]);
      expect(provider.listStatus, DataUiStatus.loaded);
      expect(provider.payPeriods.map((p) => p.id), [3, 2, 1]);
      expect(repo.listQueries.single, {
        'company_id': 7,
        'status': null,
        'search': null,
        'page': null,
        'page_size': 20,
      });
    });

    test('no periods is the empty state, not an error', () async {
      final provider = PayPeriodProvider(
        repository: FakePayPeriodRepository(periods: []),
      );
      await provider.fetchUtils();
      expect(provider.listStatus, DataUiStatus.empty);
    });

    test('a failed utils call is reported and asks for no list', () async {
      final repo = FakePayPeriodRepository()
        ..utilsError = apiError('Not allowed');
      final provider = PayPeriodProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.error);
      expect(provider.utilsError, 'Not allowed');
      expect(repo.listQueries, isEmpty);
    });

    test('a failed list call is reported', () async {
      final repo = FakePayPeriodRepository()
        ..listError = apiError('Company ID is required');
      final provider = PayPeriodProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.listStatus, DataUiStatus.error);
      expect(provider.listError, 'Company ID is required');
    });

    test('utils are fetched once unless forced', () async {
      final repo = FakePayPeriodRepository();
      final provider = PayPeriodProvider(repository: repo);

      await provider.fetchUtils();
      await provider.fetchUtils();
      expect(repo.listQueries, hasLength(1));

      await provider.fetchUtils(force: true);
      expect(repo.listQueries, hasLength(2));
    });

    test('status and search are sent', () async {
      final repo = FakePayPeriodRepository();
      final provider = PayPeriodProvider(repository: repo);
      await provider.fetchUtils();

      await provider.selectStatus('OPEN');
      await provider.handleSearch('march');

      expect(repo.listQueries.last['status'], 'OPEN');
      expect(repo.listQueries.last['search'], 'march');
      expect(provider.hasActiveFilters, isTrue);

      await provider.resetFilters();
      expect(provider.hasActiveFilters, isFalse);
      expect(repo.listQueries.last['status'], isNull);
      expect(repo.listQueries.last['search'], isNull);
    });

    test('picking the same status or search again asks for nothing', () async {
      final repo = FakePayPeriodRepository();
      final provider = PayPeriodProvider(repository: repo);
      await provider.fetchUtils();

      await provider.selectStatus('OPEN');
      await provider.selectStatus('OPEN');
      await provider.handleSearch('');
      expect(repo.listQueries, hasLength(2));
    });

    test('switching company loads that company\'s periods', () async {
      final repo = FakePayPeriodRepository();
      final provider = PayPeriodProvider(repository: repo);
      await provider.fetchUtils();

      await provider.selectCompany(8);

      expect(provider.selectedCompany?.name, 'Tanvir Textiles');
      expect(repo.listQueries.last['company_id'], 8);
    });

    test('clearing the company empties the list without asking', () async {
      final repo = FakePayPeriodRepository();
      final provider = PayPeriodProvider(repository: repo);
      await provider.fetchUtils();

      await provider.selectCompany(null);

      expect(provider.payPeriods, isEmpty);
      expect(provider.listStatus, DataUiStatus.initial);
      expect(repo.listQueries, hasLength(1));
    });

    test('pages through the list', () async {
      final repo = FakePayPeriodRepository();
      final provider = PayPeriodProvider(repository: repo);
      await provider.fetchUtils();

      await provider.changePageSize(2);
      expect(provider.totalPages, 2);
      expect(provider.payPeriods.map((p) => p.id), [3, 2]);

      await provider.goToNextPage();
      expect(provider.currentPage, 2);
      expect(provider.payPeriods.map((p) => p.id), [1]);
      expect(provider.canGoNext, isFalse);

      await provider.goToFirstPage();
      expect(provider.currentPage, 1);

      await provider.goToLastPage();
      expect(provider.currentPage, 2);

      await provider.jumpToPage(9);
      expect(provider.currentPage, 2);
    });

    test(
      'a slow answer to an earlier filter cannot overwrite a newer one',
      () async {
        final repo = FakePayPeriodRepository()..deferList = true;
        final provider = PayPeriodProvider(repository: repo);
        final loading = provider.fetchUtils();
        await Future<void>.delayed(Duration.zero);
        repo.pending.first.complete(repo.page(1, 20));
        await loading;
        expect(provider.payPeriods, hasLength(3));

        final first = provider.selectStatus('OPEN');
        final second = provider.selectStatus('CLOSED');
        await Future<void>.delayed(Duration.zero);

        // The newer request answers first, then the stale one arrives.
        repo.pending[2].complete(
          PayPeriodListResponse(
            count: 1,
            totalPages: 1,
            currentPage: 1,
            pageSize: 20,
            results: [repo.periods.firstWhere((p) => p.id == 2)],
          ),
        );
        await second;
        repo.pending[1].complete(repo.page(1, 20));
        await first;

        expect(provider.payPeriods.map((p) => p.id), [2]);
      },
    );
  });

  group('PayPeriodProvider — create, update, delete', () {
    testWidgets('create toasts, then shows the first page', (tester) async {
      await _pumpApp(tester);
      final repo = FakePayPeriodRepository();
      final provider = PayPeriodProvider(repository: repo);
      await provider.fetchUtils();
      await provider.changePageSize(2);
      await provider.goToNextPage();
      expect(provider.currentPage, 2);

      final ok = await provider.createPayPeriod({'period_name': 'April 2026'});

      expect(ok, isTrue);
      expect(repo.created.single['period_name'], 'April 2026');
      expect(repo.listQueries.last['page'], 1);
      await _settleToasts(tester);
    });

    testWidgets('a refused create reports and reloads nothing', (tester) async {
      await _pumpApp(tester);
      final repo = FakePayPeriodRepository();
      final provider = PayPeriodProvider(repository: repo);
      await provider.fetchUtils();
      repo.mutationError = apiError(
        'A pay period already exists within this date range',
      );

      final ok = await provider.createPayPeriod({'period_name': 'Dup'});

      expect(ok, isFalse);
      expect(repo.created, isEmpty);
      expect(repo.listQueries, hasLength(1));
      await _settleToasts(tester);
    });

    testWidgets('update stays on the current page', (tester) async {
      await _pumpApp(tester);
      final repo = FakePayPeriodRepository();
      final provider = PayPeriodProvider(repository: repo);
      await provider.fetchUtils();
      await provider.changePageSize(2);
      await provider.goToNextPage();

      final ok = await provider.updatePayPeriod(1, {'period_name': 'Jan'});

      expect(ok, isTrue);
      expect(repo.updated.single.id, 1);
      expect(repo.listQueries.last['page'], 2);
      await _settleToasts(tester);
    });

    testWidgets('deleting a page\'s only row steps back a page', (
      tester,
    ) async {
      await _pumpApp(tester);
      final repo = FakePayPeriodRepository();
      final provider = PayPeriodProvider(repository: repo);
      await provider.fetchUtils();
      await provider.changePageSize(2);
      await provider.goToNextPage();
      expect(provider.payPeriods.map((p) => p.id), [1]);

      final ok = await provider.deletePayPeriod(1);

      expect(ok, isTrue);
      expect(repo.deleted, [1]);
      expect(provider.currentPage, 1);
      expect(provider.payPeriods.map((p) => p.id), [3, 2]);
      await _settleToasts(tester);
    });

    testWidgets('a refused delete keeps the row', (tester) async {
      await _pumpApp(tester);
      final repo = FakePayPeriodRepository();
      final provider = PayPeriodProvider(repository: repo);
      await provider.fetchUtils();
      repo.mutationError = apiError(
        "Cannot delete pay period with status 'PROCESSING'",
      );

      final ok = await provider.deletePayPeriod(2);

      expect(ok, isFalse);
      expect(provider.payPeriods.map((p) => p.id), [3, 2, 1]);
      await _settleToasts(tester);
    });
  });

  group('PayPeriodProvider — generate periods', () {
    testWidgets('sends the company, start and count, then reloads', (
      tester,
    ) async {
      await _pumpApp(tester);
      final repo = FakePayPeriodRepository();
      final provider = PayPeriodProvider(repository: repo);
      await provider.fetchUtils();

      final ok = await provider.generatePeriods(
        startDate: '2026-04-01',
        count: 12,
      );

      expect(ok, isTrue);
      expect(repo.generated.single, {
        'company_id': 7,
        'start_date': '2026-04-01',
        'periods_count': 12,
      });
      expect(repo.listQueries.last['page'], 1);
      await _settleToasts(tester);
    });

    testWidgets('creating none (all overlapped) is still a success', (
      tester,
    ) async {
      await _pumpApp(tester);
      final repo = FakePayPeriodRepository()..generateCreates = 0;
      final provider = PayPeriodProvider(repository: repo);
      await provider.fetchUtils();

      final ok = await provider.generatePeriods(
        startDate: '2026-01-01',
        count: 3,
      );

      expect(ok, isTrue);
      await _settleToasts(tester);
    });

    testWidgets('a refusal (no payroll settings) reloads nothing', (
      tester,
    ) async {
      await _pumpApp(tester);
      final repo = FakePayPeriodRepository();
      final provider = PayPeriodProvider(repository: repo);
      await provider.fetchUtils();
      repo.mutationError = apiError(
        'No Payroll Settings exists for current company',
      );

      final ok = await provider.generatePeriods(
        startDate: '2026-04-01',
        count: 12,
      );

      expect(ok, isFalse);
      expect(repo.listQueries, hasLength(1));
      await _settleToasts(tester);
    });

    test('without a company there is nothing to generate for', () async {
      final provider = PayPeriodProvider(repository: FakePayPeriodRepository());
      expect(
        await provider.generatePeriods(startDate: '2026-04-01', count: 1),
        isFalse,
      );
    });
  });

  group('PayPeriodProvider — selection mode', () {
    testWidgets('needs the update permission', (tester) async {
      final context = await _pumpApp(tester, denied: const {'update'});
      final provider = PayPeriodProvider(repository: FakePayPeriodRepository());
      await provider.checkActionPermissions(
        context: context,
        forceRefresh: true,
      );
      await provider.fetchUtils();

      expect(provider.canBulkUpdate, isFalse);
      expect(provider.startBulkSelection(), isFalse);
      provider.startSelectionMode(provider.payPeriods.first);
      expect(provider.isSelectionMode, isFalse);
    });

    testWidgets('long-press starts it with that row ticked', (tester) async {
      final provider = await _loadedWithUpdate(
        tester,
        FakePayPeriodRepository(),
      );

      provider.startSelectionMode(provider.payPeriods[1]);

      expect(provider.isSelectionMode, isTrue);
      expect(provider.selectedIds, {2});
    });

    testWidgets('select all ticks the page, and again clears it', (
      tester,
    ) async {
      final provider = await _loadedWithUpdate(
        tester,
        FakePayPeriodRepository(),
      );
      provider.startBulkSelection();

      provider.toggleSelectAll();
      expect(provider.selectedIds, {1, 2, 3});

      provider.toggleSelectAll();
      expect(provider.selectedIds, isEmpty);
      expect(provider.isSelectionMode, isTrue);
    });

    testWidgets('an empty page has nothing to select', (tester) async {
      final provider = await _loadedWithUpdate(
        tester,
        FakePayPeriodRepository(periods: []),
      );

      expect(provider.startBulkSelection(), isFalse);
      expect(provider.isSelectionMode, isFalse);
      await _settleToasts(tester);
    });

    testWidgets('a page change drops ticks that are no longer on screen', (
      tester,
    ) async {
      final provider = await _loadedWithUpdate(
        tester,
        FakePayPeriodRepository(),
      );
      await provider.changePageSize(2);
      provider.startSelectionMode(provider.payPeriods.first); // id 3
      provider.toggleItemSelection(provider.payPeriods.last); // id 2
      expect(provider.selectedIds, {2, 3});

      await provider.goToNextPage();

      expect(provider.selectedIds, isEmpty);
      expect(provider.isSelectionMode, isTrue);
    });

    testWidgets('changing company ends selection mode', (tester) async {
      final provider = await _loadedWithUpdate(
        tester,
        FakePayPeriodRepository(),
      );
      provider.startSelectionMode(provider.payPeriods.first);

      await provider.selectCompany(8);

      expect(provider.isSelectionMode, isFalse);
      expect(provider.selectedIds, isEmpty);
    });

    testWidgets('bulk update sends the ticked ids and ends selection mode', (
      tester,
    ) async {
      final repo = FakePayPeriodRepository();
      final provider = await _loadedWithUpdate(tester, repo);
      provider.startSelectionMode(provider.payPeriods[0]);
      provider.toggleItemSelection(provider.payPeriods[2]);

      final ok = await provider.bulkUpdateStatus('CLOSED');

      expect(ok, isTrue);
      expect(repo.bulkUpdates.single.status, 'CLOSED');
      expect(repo.bulkUpdates.single.ids.toSet(), {3, 1});
      expect(provider.isSelectionMode, isFalse);
      expect(provider.selectedIds, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('a refused bulk update keeps the selection for a retry', (
      tester,
    ) async {
      final repo = FakePayPeriodRepository();
      final provider = await _loadedWithUpdate(tester, repo);
      provider.startSelectionMode(provider.payPeriods[0]);
      repo.mutationError = apiError(
        'Cannot change status of a finalized pay period.',
      );

      final ok = await provider.bulkUpdateStatus('OPEN');

      expect(ok, isFalse);
      expect(provider.isSelectionMode, isTrue);
      expect(provider.selectedIds, {3});
      await _settleToasts(tester);
    });

    testWidgets('nothing ticked sends nothing', (tester) async {
      final repo = FakePayPeriodRepository();
      final provider = await _loadedWithUpdate(tester, repo);
      provider.startBulkSelection();

      expect(await provider.bulkUpdateStatus('OPEN'), isFalse);
      expect(repo.bulkUpdates, isEmpty);
    });

    testWidgets('the ticked periods are the loaded rows, in list order', (
      tester,
    ) async {
      final provider = await _loadedWithUpdate(
        tester,
        FakePayPeriodRepository(),
      );
      provider.startSelectionMode(provider.payPeriods[2]);
      provider.toggleItemSelection(provider.payPeriods[0]);

      expect(provider.selectedPeriods.map((p) => p.periodName), [
        'March 2026',
        'January 2026',
      ]);
    });
  });

  group('PayPeriodProvider — quick view and history', () {
    test('quick view loads the full record', () async {
      final repo = FakePayPeriodRepository();
      final provider = PayPeriodProvider(repository: repo);

      await provider.fetchDetail(1);

      expect(provider.detailStatus, DataUiStatus.loaded);
      expect(provider.detail?.payrollFinalizedDate, isNotNull);
      expect(repo.detailRequests, [1]);

      provider.clearDetail();
      expect(provider.detail, isNull);
      expect(provider.detailStatus, DataUiStatus.initial);
    });

    test('a failed quick view is reported', () async {
      final repo = FakePayPeriodRepository()
        ..detailError = apiError('Pay period does not exist', statusCode: 404);
      final provider = PayPeriodProvider(repository: repo);

      await provider.fetchDetail(99);

      expect(provider.detailStatus, DataUiStatus.error);
      expect(provider.detailError, 'Pay period does not exist');
    });

    test('an answer for a sheet that was closed is dropped', () async {
      final repo = FakePayPeriodRepository();
      final provider = PayPeriodProvider(repository: repo);

      final loading = provider.fetchDetail(1);
      provider.clearDetail();
      await loading;

      expect(provider.detail, isNull);
      expect(provider.detailStatus, DataUiStatus.initial);
    });

    test('an empty history is "empty" and is asked for again', () async {
      final repo = FakePayPeriodRepository();
      final provider = PayPeriodProvider(repository: repo);

      await provider.fetchHistoryById(id: 3);
      await provider.fetchHistoryById(id: 3);

      expect(provider.historyByIdStatus, DataUiStatus.empty);
      expect(repo.historyRequests, [3, 3]);
    });
  });

  group('PayPeriodProvider — permissions and reset', () {
    testWidgets('reads the six permissions', (tester) async {
      final context = await _pumpApp(
        tester,
        denied: const {'delete', 'audit-view-model'},
      );
      final provider = PayPeriodProvider(repository: FakePayPeriodRepository());
      expect(provider.permissionStatus, DataUiStatus.initial);

      await provider.checkActionPermissions(
        context: context,
        forceRefresh: true,
      );

      expect(provider.permissionStatus, DataUiStatus.loaded);
      expect(provider.hasViewPermission, isTrue);
      expect(provider.hasCreatePermission, isTrue);
      expect(provider.hasUpdatePermission, isTrue);
      expect(provider.hasDeletePermission, isFalse);
      expect(provider.hasAuditViewPermission, isTrue);
      expect(provider.hasAuditViewModelPermission, isFalse);
    });

    testWidgets('reset forgets everything', (tester) async {
      final repo = FakePayPeriodRepository();
      final provider = await _loadedWithUpdate(tester, repo);
      await provider.selectStatus('OPEN');
      provider.startSelectionMode(provider.payPeriods.first);

      provider.resetDataAndState();

      expect(provider.permissionStatus, DataUiStatus.initial);
      expect(provider.hasViewPermission, isFalse);
      expect(provider.payPeriods, isEmpty);
      expect(provider.selectedCompanyId, isNull);
      expect(provider.selectedStatus, isNull);
      expect(provider.isSelectionMode, isFalse);
      expect(provider.listStatus, DataUiStatus.initial);
    });
  });

  group('PayPeriodDetailsProvider', () {
    test('loads the dashboard of its own period', () async {
      final repo = FakePayPeriodRepository();
      final provider = PayPeriodDetailsProvider(repository: repo, periodId: 3);

      await provider.fetchDashboard();

      expect(provider.dashboardStatus, DataUiStatus.loaded);
      expect(provider.dashboard?.period.name, 'March 2026');
      expect(repo.dashboardRequests, [3]);
    });

    test('a failed first load is an error with nothing to show', () async {
      final repo = FakePayPeriodRepository()
        ..dashboardError = apiError(
          "Pay period '3' does not exist.",
          statusCode: 404,
        );
      final provider = PayPeriodDetailsProvider(repository: repo, periodId: 3);

      await provider.fetchDashboard();

      expect(provider.dashboardStatus, DataUiStatus.error);
      expect(provider.dashboardError, "Pay period '3' does not exist.");
      expect(provider.dashboard, isNull);
    });

    test('a failed refresh keeps the page that is on screen', () async {
      final repo = FakePayPeriodRepository();
      final provider = PayPeriodDetailsProvider(repository: repo, periodId: 3);
      await provider.fetchDashboard();
      repo.dashboardError = apiError('Network down');

      await provider.fetchDashboard(silent: true);

      expect(provider.dashboardStatus, DataUiStatus.loaded);
      expect(provider.dashboard, isNotNull);
      expect(provider.dashboardError, 'Network down');

      // The next good answer clears the complaint.
      repo.dashboardError = null;
      await provider.fetchDashboard(silent: true);
      expect(provider.dashboardError, isNull);
    });

    test('a silent refresh does not flash the loading state', () async {
      final repo = FakePayPeriodRepository();
      final provider = PayPeriodDetailsProvider(repository: repo, periodId: 3);
      await provider.fetchDashboard();

      final seen = <DataUiStatus>[];
      provider.addListener(() => seen.add(provider.dashboardStatus));
      await provider.fetchDashboard(silent: true);

      expect(seen, isNot(contains(DataUiStatus.loading)));
    });

    testWidgets('reads view and create', (tester) async {
      final context = await _pumpApp(tester, denied: const {'create'});
      final provider = PayPeriodDetailsProvider(
        repository: FakePayPeriodRepository(),
        periodId: 3,
      );
      expect(provider.permissionStatus, DataUiStatus.initial);

      await provider.checkPermissions(context: context, forceRefresh: true);

      expect(provider.permissionStatus, DataUiStatus.loaded);
      expect(provider.hasViewPermission, isTrue);
      expect(provider.hasCreatePermission, isFalse);
    });
  });
}
