import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/requisitionManagement/requisition_details_screen.dart';
import 'package:nexora/screens/requisitionManagement/requisition_item_history_screen.dart';
import 'package:nexora/utils/api_endpoints.dart';

import '../helpers/requisition_fixtures.dart';
import '../helpers/requisition_test_app.dart';

const _screen = RequisitionItemHistoryScreen(
  itemId: 'i-1',
  itemName: 'Portland Cement',
  projectCode: 'RMP',
);

Map<String, dynamic> _rowsQuery(FakeRequisitionApi api) =>
    api.callsTo(ApiEndpoints.requisitionItemHistory).last.query;

Future<void> _filterByStatus(WidgetTester tester) async {
  await tap(tester, find.byTooltip('History Filters'));
  await tap(tester, find.text('All').first);
  await tap(tester, find.text('Approved').last);
}

void main() {
  testWidgets('is reached from a line item\'s menu', (tester) async {
    final api = FakeRequisitionApi();
    await openRequisitionPage(
      tester,
      api,
      const RequisitionDetailsScreen(requisitionId: 'r-1'),
    );
    await openTab(tester, 'Line Items');

    await tap(tester, find.byTooltip('Line item actions'));
    await tap(tester, find.text('Item History'));

    expect(find.byType(RequisitionItemHistoryScreen), findsOneWidget);
    expect(_rowsQuery(api)['item_id'], 'i-1');
    expect(_rowsQuery(api)['project_code'], 'RMP');
  });

  testWidgets('shows the totals and every requisition of the item', (
    tester,
  ) async {
    await openRequisitionPage(tester, FakeRequisitionApi(), _screen);

    expect(find.text('Item History'), findsOneWidget);
    expect(find.text('Portland Cement'), findsOneWidget);
    expect(find.text('35 bag'), findsOneWidget);
    expect(find.text('17,000'), findsOneWidget);
    expect(find.text('By Status'), findsOneWidget);
    expect(find.text('Approved (1)'), findsOneWidget);
    expect(find.text('By Project Work'), findsOneWidget);
    expect(find.text('Foundation (1)'), findsOneWidget);
    expect(find.text('REQ-2026-009'), findsOneWidget);
    expect(find.text('Civil BOQ · Cement Budget'), findsOneWidget);
    expect(find.text('25 bag × 480'), findsOneWidget);
  });

  testWidgets('tapping a row opens that requisition', (tester) async {
    await openRequisitionPage(tester, FakeRequisitionApi(), _screen);

    await tap(tester, find.text('REQ-2026-009'));

    expect(
      find.text('opened ${AppRoutes.requisitionDetails} r-9'),
      findsOneWidget,
    );
  });

  testWidgets('says when the item was never asked for', (tester) async {
    await openRequisitionPage(
      tester,
      FakeRequisitionApi(itemHistory: []),
      _screen,
    );

    expect(
      find.text('This item has not been requisitioned before.'),
      findsOneWidget,
    );
  });

  testWidgets('the rows can be retried', (tester) async {
    final api = FakeRequisitionApi()
      ..failures[ApiEndpoints.requisitionItemHistory] = 'History is down';
    await openRequisitionPage(tester, api, _screen);
    expect(find.text('History is down'), findsOneWidget);

    api.failures.clear();
    await tap(tester, find.text('Retry'));

    expect(find.text('REQ-2026-009'), findsOneWidget);
  });

  testWidgets('the totals can be retried on their own', (tester) async {
    final api = FakeRequisitionApi()
      ..failures[ApiEndpoints.requisitionItemHistorySummary] = 'No totals';
    await openRequisitionPage(tester, api, _screen);
    expect(find.text('No totals'), findsOneWidget);
    expect(find.text('REQ-2026-009'), findsOneWidget);

    api.failures.clear();
    await tap(tester, find.text('Retry'));

    expect(find.text('35 bag'), findsOneWidget);
  });

  testWidgets('filters the rows and the totals together, and resets', (
    tester,
  ) async {
    final api = FakeRequisitionApi();
    await openRequisitionPage(tester, api, _screen);

    await _filterByStatus(tester);
    expect(_rowsQuery(api)['status'], 'APPROVED');
    expect(
      api
          .callsTo(ApiEndpoints.requisitionItemHistorySummary)
          .last
          .query['status'],
      'APPROVED',
    );

    await tap(tester, find.text('Reset Filters'));
    expect(_rowsQuery(api).containsKey('status'), isFalse);
  });

  testWidgets('says when the filters match nothing', (tester) async {
    final api = FakeRequisitionApi();
    await openRequisitionPage(tester, api, _screen);

    api.itemHistory = [];
    await _filterByStatus(tester);

    expect(find.text('No requisitions match these filters.'), findsOneWidget);
  });

  testWidgets('reads the next page as the rows run short of the screen', (
    tester,
  ) async {
    final api = FakeRequisitionApi()..totalPages = 3;
    await openRequisitionPage(tester, api, _screen);

    expect(_rowsQuery(api)['page'], greaterThanOrEqualTo(2));
  });

  for (final (label, kind, extension) in [
    ('Export PDF', 'pdf', '.pdf'),
    ('Export Excel', 'excel', '.xlsx'),
  ]) {
    testWidgets('$label downloads what is filtered', (tester) async {
      final downloads = FakeDownloadManager();
      await openRequisitionPage(
        tester,
        FakeRequisitionApi(),
        _screen,
        downloads: downloads,
      );

      await tap(tester, find.byTooltip('Export History'));
      await tap(tester, find.text(label));

      final download = downloads.downloads.single;
      expect(download.url, contains('item-requisition-history-export/$kind/'));
      expect(download.url, contains('item_id=i-1'));
      expect(download.url, contains('project_code=RMP'));
      expect(download.fileName, endsWith(extension));
      await settleToasts(tester);
    });
  }
}
