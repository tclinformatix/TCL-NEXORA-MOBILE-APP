import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/requisitionManagement/requisition_utils_models.dart';
import 'package:nexora/providers/requisitionManagementProviders/requisition_list_provider.dart';
import 'package:nexora/repositories/requisitionManagementRepositories/requisition_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/requisitionManagement/approved_requisition_list_screen.dart';
import 'package:nexora/screens/requisitionManagement/modals/requisition_action_modals.dart';
import 'package:nexora/screens/requisitionManagement/modals/requisition_form_modal.dart';
import 'package:nexora/screens/requisitionManagement/requisition_analytics_modal.dart';
import 'package:nexora/screens/requisitionManagement/requisition_list_screen.dart';
import 'package:nexora/screens/requisitionManagement/utils/requisition_widgets.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/widgets/general/no_permission.dart';

import '../helpers/requisition_fixtures.dart';
import '../helpers/requisition_test_app.dart';
import 'package:nexora/widgets/erp/erp_date_field.dart';

const _list = RequisitionListScreen();
const _approved = ApprovedRequisitionListScreen();

/// The query of the latest list request.
Map<String, dynamic> _lastQuery(FakeRequisitionApi api) =>
    api.callsTo(ApiEndpoints.requisitionsFetch).last.query;

Future<void> _openFilters(WidgetTester tester) =>
    tap(tester, find.byTooltip('Requisition Filters'));

Future<void> _cardAction(WidgetTester tester, String label) async {
  await tap(tester, find.byTooltip('Requisition actions'));
  await tap(tester, find.text(label));
}

FakeRequisitionApi _approvedApi() => FakeRequisitionApi(
  list: [requisitionJson(status: 'APPROVED', canRaise: true)],
  lines: [
    requisitionLineJson(),
    requisitionLineJson(id: 'l-2', number: 2, name: 'Steel Rod'),
  ],
);

void main() {
  group('utils', () {
    test('reads a paged block and a bare array alike', () {
      const rows = [
        {'id': 'u-1', 'name': 'Bag', 'symbol': 'bag'},
      ];
      final paged = requisitionUtilsPage({
        'count': 40,
        'next': 'http://erp/utils/?unit=true&unit_page=2',
        'results': rows,
      }, RequisitionOption.unit);
      final bare = requisitionUtilsPage(rows, RequisitionOption.unit);

      expect(paged.results.single.label, 'Bag (bag)');
      expect(paged.hasMore, isTrue);
      expect(bare.results.single.label, 'Bag (bag)');
      expect(bare.hasMore, isFalse);
    });

    test('asks for one list with its flag and search', () async {
      final api = FakeRequisitionApi();
      await RequisitionRepository(apiService: api).fetchUtilsPage(
        companyId: 'co-1',
        key: 'projects',
        parse: RequisitionOption.project,
        search: 'ram',
      );

      expect(api.calls.single.query, {
        'company_id': 'co-1',
        'projects': 'true',
        'projects_search': 'ram',
      });
    });

    test('searches a bare array itself', () async {
      final page =
          await RequisitionRepository(
            apiService: FakeRequisitionApi(legacy: true),
          ).fetchUtilsPage(
            companyId: 'co-1',
            key: 'projects',
            parse: RequisitionOption.project,
            search: 'gul',
          );

      expect(page.results.map((p) => p.label), ['Gulshan']);
    });
  });

  group('list', () {
    testWidgets('shows the requisitions of the user\'s company', (
      tester,
    ) async {
      final api = FakeRequisitionApi();
      await openRequisitionPage(tester, api, _list);

      expect(find.text('REQ-2026-001'), findsOneWidget);
      expect(find.text('Rampura Residential Tower'), findsOneWidget);
      expect(find.text('Tanvir Ltd'), findsOneWidget);
      expect(
        find.text('Creator: Rahim Uddin', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('Items: 1', findRichText: true), findsOneWidget);
      expect(find.text('Total: 5,000', findRichText: true), findsOneWidget);
      expect(_lastQuery(api).containsKey('status'), isFalse);
    });

    testWidgets('cards use the compact type scale', (tester) async {
      await openRequisitionPage(tester, FakeRequisitionApi(), _list);
      final theme = Theme.of(tester.element(find.byType(RequisitionCard)));

      double? size(String text) =>
          tester.widget<Text>(find.text(text)).style?.fontSize;

      expect(size('REQ-2026-001'), theme.textTheme.bodySmall?.fontSize);
      expect(
        size('Rampura Residential Tower'),
        theme.textTheme.labelLarge?.fontSize,
      );
      // The details are rich text: the title's span carries the style.
      final creator = tester.widget<RichText>(
        find.text('Creator: Rahim Uddin', findRichText: true),
      );
      expect(
        (creator.text as TextSpan).children!.first.style?.fontSize,
        theme.textTheme.labelLarge?.fontSize,
      );
    });

    testWidgets('a card shows its purchase orders and fulfilment', (
      tester,
    ) async {
      final api = FakeRequisitionApi(
        list: [
          {
            ...requisitionJson(status: 'APPROVED'),
            'raised_for_purchase_order': true,
            'purchase_order_nos': ['PO-1', 'PO-2'],
            'fulfilment_status': 'PARTIALLY_FULFILLED',
          },
        ],
      );
      await openRequisitionPage(tester, api, _list);

      expect(find.text('PO: PO-1, PO-2', findRichText: true), findsOneWidget);
      expect(find.text('Raised for PO'), findsOneWidget);
      expect(find.text('Partly Fulfilled'), findsOneWidget);
    });

    testWidgets('works against an ERP that sends bare arrays', (tester) async {
      await openRequisitionPage(
        tester,
        FakeRequisitionApi(legacy: true),
        _list,
      );

      expect(find.text('REQ-2026-001'), findsOneWidget);
    });

    testWidgets('tapping a card opens that requisition', (tester) async {
      await openRequisitionPage(tester, FakeRequisitionApi(), _list);

      await tap(tester, find.text('REQ-2026-001'));

      expect(
        find.text('opened ${AppRoutes.requisitionDetails} r-1'),
        findsOneWidget,
      );
    });

    testWidgets('says so when there is nothing yet', (tester) async {
      await openRequisitionPage(tester, FakeRequisitionApi(list: []), _list);

      expect(find.text('There are no requisitions yet.'), findsOneWidget);
    });

    testWidgets('shows the server\'s message when the list fails', (
      tester,
    ) async {
      final api = FakeRequisitionApi()
        ..failures[ApiEndpoints.requisitionsFetch] = 'User company not found';
      await openRequisitionPage(tester, api, _list);

      expect(find.text('User company not found'), findsOneWidget);
    });

    testWidgets('without view permission asks for it', (tester) async {
      final api = FakeRequisitionApi();
      await openRequisitionPage(tester, api, _list, denied: {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(api.calls, isEmpty);
    });

    testWidgets('searches on the server once typing stops', (tester) async {
      final api = FakeRequisitionApi();
      await openRequisitionPage(tester, api, _list);

      await tester.enterText(find.byType(TextFormField).first, 'cement');
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pumpAndSettle();
      expect(_lastQuery(api)['search'], 'cement');

      await tap(tester, find.byTooltip('Clear search'));
      expect(_lastQuery(api).containsKey('search'), isFalse);
    });

    testWidgets('filters by status and resets', (tester) async {
      final api = FakeRequisitionApi();
      await openRequisitionPage(tester, api, _list);
      await _openFilters(tester);
      expect(find.byType(ErpDateField), findsNWidgets(2));

      await tap(tester, find.text('All Statuses'));
      await tap(tester, find.text('Approved').last);
      expect(_lastQuery(api)['status'], 'APPROVED');

      await tap(tester, find.text('Reset Filters'));
      expect(_lastQuery(api).containsKey('status'), isFalse);
    });

    testWidgets('filters by project, priority and who created it', (
      tester,
    ) async {
      final api = FakeRequisitionApi();
      await openRequisitionPage(tester, api, _list);
      await _openFilters(tester);

      await tap(tester, find.text('All Projects'));
      await tap(tester, find.text('Rampura (RMP)').last);
      await tap(tester, find.text('All Priorities'));
      await tap(tester, find.text('High').last);
      await tap(tester, find.text('Anyone'));
      await tap(tester, find.text('Rahim Uddin (101)').last);

      expect(_lastQuery(api)['project'], 'RMP');
      expect(_lastQuery(api)['priority'], 'HIGH');
      expect(_lastQuery(api)['created_by'], '101');
    });

    testWidgets('filters by the dates it was created between', (tester) async {
      final api = FakeRequisitionApi();
      await openRequisitionPage(tester, api, _list);
      await _openFilters(tester);

      for (var field = 0; field < 2; field++) {
        await tap(tester, find.byType(ErpDateField).at(field));
        await tap(tester, find.text('OK'));
      }

      final today = requisitionApiDate(DateTime.now());
      expect(_lastQuery(api)['date_from'], today);
      expect(_lastQuery(api)['date_to'], today);
    });

    test('brings its filters back after back navigation', () async {
      final api = FakeRequisitionApi();
      final repository = RequisitionRepository(apiService: api);
      final left = RequisitionListProvider(repository: repository);
      await left.selectProject('RMP');
      await left.selectPriority('HIGH');
      await left.handleSearch('cement');

      final returned = RequisitionListProvider(repository: repository)
        ..restoreNavigationState(left.captureNavigationState()!);
      await returned.fetchRequisitions();

      expect(_lastQuery(api), containsPair('project', 'RMP'));
      expect(_lastQuery(api), containsPair('priority', 'HIGH'));
      expect(_lastQuery(api), containsPair('search', 'cement'));
      expect(_lastQuery(api), containsPair('page', 1));
    });

    test('reads on to the pages there are and stops at the last', () async {
      final api = FakeRequisitionApi()..totalPages = 3;
      final provider = RequisitionListProvider(
        repository: RequisitionRepository(apiService: api),
      );
      await provider.fetchRequisitions();
      expect(_lastQuery(api)['page'], 1);

      await provider.list.loadMore();
      expect(_lastQuery(api)['page'], 2);
      await provider.list.loadMore();
      expect(_lastQuery(api)['page'], 3);

      final calls = api.calls.length;
      await provider.list.loadMore();
      expect(api.calls, hasLength(calls));
      expect(provider.list.hasMore, isFalse);
    });

    testWidgets('shows why a delete was refused', (tester) async {
      final api = FakeRequisitionApi()
        ..failures[ApiEndpoints.requisitionDelete('r-1')] =
            'Only drafts can be deleted';
      await openRequisitionPage(tester, api, _list);

      await _cardAction(tester, 'Delete');
      await tester.tap(
        find.descendant(of: find.byType(Dialog), matching: find.text('Delete')),
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(find.text('Only drafts can be deleted'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('reads the next page as the list is scrolled', (tester) async {
      final api = FakeRequisitionApi()..totalPages = 3;
      await openRequisitionPage(tester, api, _list);

      // A page too short to fill the screen brings the next one by itself.
      expect(
        api.callsTo(ApiEndpoints.requisitionsFetch).map((c) => c.query['page']),
        containsAllInOrder([1, 2]),
      );
    });

    testWidgets('the create form loads its pickers', (tester) async {
      final api = FakeRequisitionApi();
      await openRequisitionPage(tester, api, _list);

      await tapFabAction(tester, 'Create Requisition');

      expect(find.byType(RequisitionFormModal), findsOneWidget);
      expect(
        api.calls.any((c) => c.query['company_warehouse'] == 'true'),
        isTrue,
      );
    });

    testWidgets('offers no create without the permission', (tester) async {
      await openRequisitionPage(
        tester,
        FakeRequisitionApi(),
        _list,
        denied: {'create'},
      );

      expect(find.byTooltip('Create Requisition'), findsNothing);
    });

    testWidgets('deletes a draft after confirming', (tester) async {
      final api = FakeRequisitionApi();
      await openRequisitionPage(tester, api, _list);

      await _cardAction(tester, 'Delete');
      await tap(
        tester,
        find.descendant(of: find.byType(Dialog), matching: find.text('Delete')),
      );

      expect(
        api.callsTo(ApiEndpoints.requisitionDelete('r-1')).single.method,
        'DELETE',
      );
      await settleToasts(tester);
    });

    testWidgets('only a draft can be deleted', (tester) async {
      await openRequisitionPage(
        tester,
        FakeRequisitionApi(list: [requisitionJson(status: 'APPROVED')]),
        _list,
      );

      await tap(tester, find.byTooltip('Requisition actions'));

      expect(find.text('View History'), findsOneWidget);
      expect(find.text('Delete'), findsNothing);
    });

    testWidgets('opens a record\'s history', (tester) async {
      final api = FakeRequisitionApi();
      await openRequisitionPage(tester, api, _list);

      await _cardAction(tester, 'View History');

      expect(find.text('Requisition History'), findsOneWidget);
      expect(
        api.callsTo(ApiEndpoints.requisitionHistoryById('r-1')),
        hasLength(1),
      );
    });

    testWidgets('opens the analytics summary', (tester) async {
      await openRequisitionPage(tester, FakeRequisitionApi(), _list);

      await tap(tester, find.byTooltip('Requisition Analytics'));

      expect(find.byType(RequisitionAnalyticsModal), findsOneWidget);
    });
  });

  group('approved', () {
    testWidgets('asks for approved ones, without a status filter', (
      tester,
    ) async {
      final api = _approvedApi();
      await openRequisitionPage(tester, api, _approved);

      expect(_lastQuery(api)['status'], 'APPROVED');
      await _openFilters(tester);
      expect(find.text('All Statuses'), findsNothing);
    });

    testWidgets('filters by whether a PO was raised', (tester) async {
      final api = _approvedApi();
      await openRequisitionPage(tester, api, _approved);
      await _openFilters(tester);

      await tap(
        tester,
        find.descendant(
          of: find.byType(CupertinoSlidingSegmentedControl<String>),
          matching: find.text('Not Raised'),
        ),
      );

      expect(_lastQuery(api)['raised_for_po'], 'false');
    });

    testWidgets('filters by the dates it was approved between', (tester) async {
      final api = _approvedApi();
      await openRequisitionPage(tester, api, _approved);
      await _openFilters(tester);

      for (var field = 0; field < 2; field++) {
        await tap(tester, find.byType(ErpDateField).at(field));
        await tap(tester, find.text('OK'));
      }

      final today = requisitionApiDate(DateTime.now());
      expect(_lastQuery(api)['approval_date_from'], today);
      expect(_lastQuery(api)['approval_date_to'], today);
    });

    testWidgets('raises every line for a PO', (tester) async {
      final api = _approvedApi();
      await openRequisitionPage(tester, api, _approved);

      await _cardAction(tester, 'Raise for PO');
      expect(find.byType(RequisitionLinePickerModal), findsOneWidget);
      await tap(tester, find.text('Continue with 2'));
      await tap(tester, find.text('Raise'));

      expect(api.callsTo(ApiEndpoints.requisitionRaiseForPo).single.data, {
        'requisition_id': 'r-1',
        'raise_entire': true,
        'line_item_ids': <String>[],
        'remarks': '',
      });
      await settleToasts(tester);
    });

    testWidgets('goes on to the raised requisition', (tester) async {
      final api = _approvedApi();
      await openRequisitionPage(tester, api, _approved);

      await _cardAction(tester, 'Raise for PO');
      await tap(tester, find.text('Continue with 2'));
      await tap(tester, find.text('Raise'));

      expect(
        find.textContaining('opened ${AppRoutes.raisedRequisitionDetails}'),
        findsOneWidget,
      );
      expect(find.textContaining('id: raised-9'), findsOneWidget);
    });

    testWidgets('raises only the lines left ticked', (tester) async {
      final api = _approvedApi();
      await openRequisitionPage(tester, api, _approved);

      await _cardAction(tester, 'Raise for PO');
      await tap(tester, find.text('2. Steel Rod'));
      await tap(tester, find.text('Continue with 1'));
      await tester.enterText(find.byType(TextFormField).last, 'Urgent');
      await tap(tester, find.text('Raise'));

      final data = api.callsTo(ApiEndpoints.requisitionRaiseForPo).single.data!;
      expect(data['raise_entire'], isFalse);
      expect(data['line_item_ids'], ['l-1']);
      expect(data['remarks'], 'Urgent');
      await settleToasts(tester);
    });

    testWidgets('the line picker can retry', (tester) async {
      final api = _approvedApi();
      final lines = ApiEndpoints.requisitionLinesFetchByRequisition('r-1');
      api.failures[lines] = 'Down';
      await openRequisitionPage(tester, api, _approved);

      await _cardAction(tester, 'Raise for PO');
      api.failures.clear();
      await tap(tester, find.text('Failed to load the items. Retry'));

      expect(find.text('Continue with 2'), findsOneWidget);
    });

    testWidgets('offers no Raise for PO without the permission', (
      tester,
    ) async {
      await openRequisitionPage(
        tester,
        _approvedApi(),
        _approved,
        denied: {'raised-requisitions-for-purchase:create'},
      );

      await tap(tester, find.byTooltip('Requisition actions'));

      expect(find.text('Raise for PO'), findsNothing);
    });

    testWidgets('says so when there is nothing approved', (tester) async {
      await openRequisitionPage(
        tester,
        FakeRequisitionApi(list: []),
        _approved,
      );

      expect(
        find.text('There are no approved requisitions yet.'),
        findsOneWidget,
      );
    });
  });
}
