import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/requisitionManagementProviders/requisition_details_provider.dart';
import 'package:nexora/repositories/requisitionManagementRepositories/requisition_repository.dart';
import 'package:nexora/screens/requisitionManagement/details/requisition_details_common.dart';
import 'package:nexora/screens/requisitionManagement/modals/requisition_action_modals.dart';
import 'package:nexora/screens/requisitionManagement/modals/requisition_form_modal.dart';
import 'package:nexora/screens/requisitionManagement/modals/requisition_line_form_modal.dart';
import 'package:nexora/screens/requisitionManagement/requisition_details_screen.dart';
import 'package:nexora/screens/requisitionManagement/utils/requisition_line_card.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:nexora/widgets/general/selection_mode_widgets.dart';

import '../helpers/collapsing_header.dart';
import '../helpers/requisition_fixtures.dart';
import '../helpers/requisition_test_app.dart';

const _screen = RequisitionDetailsScreen(requisitionId: 'r-1');

/// Two lines; the second is already on today's summary.
List<Map<String, dynamic>> _twoLines() => [
  requisitionLineJson(),
  requisitionLineJson(
    id: 'l-2',
    number: 2,
    name: 'Steel Rod',
    sku: 'STL-12',
    inSummary: true,
  ),
];

FakeRequisitionApi _approved({List<Map<String, dynamic>>? lines}) =>
    FakeRequisitionApi(
      detail: requisitionDetailJson(status: 'APPROVED', canRaise: true),
      lines: lines ?? _twoLines(),
    );

Future<void> _openLines(
  WidgetTester tester,
  FakeRequisitionApi api, {
  Set<String> denied = const {},
}) async {
  await openRequisitionPage(tester, api, _screen, denied: denied);
  await openTab(tester, 'Line Items');
}

Future<void> _lineAction(
  WidgetTester tester,
  String label, {
  int line = 0,
}) async {
  await tap(tester, find.byTooltip('Line item actions').at(line));
  await tap(tester, find.text(label));
}

Finder _inDialog(String text) =>
    find.descendant(of: find.byType(Dialog), matching: find.text(text));

/// The bulk bar's button whose label starts with [label].
ButtonStyleButton _bulkButton(WidgetTester tester, String label) =>
    tester.widget<ButtonStyleButton>(
      find.ancestor(
        of: find.textContaining(label),
        matching: find.bySubtype<ButtonStyleButton>(),
      ),
    );

void main() {
  group('page', () {
    testWidgets('folds its app bar away on scrolling', (tester) async {
      await openRequisitionPage(tester, _approved(), _screen);

      await expectAppBarCollapsesOnEveryTab(tester);
    });

    testWidgets('has a tab for each list', (tester) async {
      await openRequisitionPage(tester, FakeRequisitionApi(), _screen);

      for (final tab in [
        'Overview',
        'Line Items',
        'Purchase Orders',
        'Material Issues',
        'Stock Transfers',
      ]) {
        expect(
          find.descendant(of: find.byType(TabBar), matching: find.text(tab)),
          findsOneWidget,
        );
      }
      expect(find.text('REQ-2026-001'), findsOneWidget);
    });

    testWidgets('loads the record and every list at once', (tester) async {
      final api = FakeRequisitionApi();
      await openRequisitionPage(tester, api, _screen);

      for (final endpoint in [
        ApiEndpoints.requisitionFetchById('r-1'),
        ApiEndpoints.requisitionLinesFetchByRequisition('r-1'),
        ApiEndpoints.requisitionPurchaseOrders('r-1'),
        ApiEndpoints.requisitionMaterialIssues('r-1'),
        ApiEndpoints.requisitionStockTransfers('r-1'),
      ]) {
        expect(api.callsTo(endpoint), hasLength(1), reason: endpoint);
      }
    });

    testWidgets('without view permission asks for it', (tester) async {
      final api = FakeRequisitionApi();
      await openRequisitionPage(tester, api, _screen, denied: {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(api.calls, isEmpty);
    });

    testWidgets('a failed load can be retried', (tester) async {
      final api = FakeRequisitionApi()
        ..failures[ApiEndpoints.requisitionFetchById('r-1')] = 'Not found';
      await openRequisitionPage(tester, api, _screen);
      expect(find.text('Not found'), findsOneWidget);

      api.failures.clear();
      await tap(tester, find.text('Retry'));

      expect(find.text('Rampura Residential Tower'), findsOneWidget);
    });
  });

  group('overview', () {
    testWidgets('shows the record, its totals and its warnings', (
      tester,
    ) async {
      await openRequisitionPage(
        tester,
        FakeRequisitionApi(
          detail: {
            ...requisitionDetailJson(),
            'project_short_name': 'RRT',
            'to_store_type': 'Site',
            'requested_by_id': 'EMP-7',
          },
        ),
        _screen,
      );

      expect(find.text('Rampura Residential Tower'), findsOneWidget);
      expect(find.text('RMP · RRT'), findsOneWidget);
      expect(find.text('Vendor purchase (no store)'), findsOneWidget);
      expect(find.text('Site Store (SITE)\nSite'), findsOneWidget);
      expect(find.text('Rahim Uddin (EMP-7)'), findsOneWidget);
      expect(find.text('5,000'), findsOneWidget);
      expect(find.text('Total Quantity'), findsOneWidget);
      expect(find.text('1 item(s) without a budget'), findsOneWidget);
      expect(find.text('Progress'), findsOneWidget);
    });

    testWidgets('says why it was rejected', (tester) async {
      await openRequisitionPage(
        tester,
        FakeRequisitionApi(
          detail: {
            ...requisitionDetailJson(status: 'REJECTED'),
            'rejected_by_name': 'Karim Ahmed',
            'rejection_reason': 'Too much cement',
          },
        ),
        _screen,
      );

      expect(
        find.text('Rejected by Karim Ahmed: Too much cement'),
        findsOneWidget,
      );
    });

    testWidgets('submits after confirming', (tester) async {
      final api = FakeRequisitionApi();
      await openRequisitionPage(tester, api, _screen);

      await tapFabAction(tester, 'Submit for Approval');
      await tap(tester, find.text('Submit'));

      expect(
        api.callsTo(ApiEndpoints.requisitionSubmit('r-1')).single.method,
        'POST',
      );
      await settleToasts(tester);
    });

    testWidgets('reopens a rejected one', (tester) async {
      final api = FakeRequisitionApi(
        detail: {
          ...requisitionDetailJson(status: 'REJECTED'),
          'can_reopen': true,
        },
      );
      await openRequisitionPage(tester, api, _screen);

      await tapFabAction(tester, 'Reopen as Draft');
      await tap(tester, find.text('Reopen'));

      expect(api.callsTo(ApiEndpoints.requisitionReopen('r-1')), hasLength(1));
      await settleToasts(tester);
    });

    testWidgets('saving the header keeps what was not touched', (tester) async {
      final api = FakeRequisitionApi();
      await openRequisitionPage(tester, api, _screen);

      await tapFabAction(tester, 'Edit Requisition');
      expect(find.byType(RequisitionFormModal), findsOneWidget);
      await tap(tester, find.text('Save Changes'));

      final update = api.callsTo(ApiEndpoints.requisitionUpdate('r-1')).single;
      expect(update.data!['cost_center'], 'c-1');
      expect(update.data!['to_store'], 'w-2');
      expect(update.data!['from_store'], isNull);
      expect(update.data!.containsKey('project'), isFalse);
      await settleToasts(tester);
    });

    testWidgets('deletes and leaves the page', (tester) async {
      final api = FakeRequisitionApi();
      await openRequisitionPage(
        tester,
        api,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute<void>(builder: (_) => _screen)),
            child: const Text('open'),
          ),
        ),
      );
      await tap(tester, find.text('open'));

      await tapFabAction(tester, 'Delete Requisition');
      await tap(tester, _inDialog('Delete'));

      expect(api.callsTo(ApiEndpoints.requisitionDelete('r-1')), hasLength(1));
      expect(find.byType(RequisitionDetailsScreen), findsNothing);
      await settleToasts(tester);
    });

    testWidgets('opens the history', (tester) async {
      final api = FakeRequisitionApi();
      await openRequisitionPage(tester, api, _screen);

      await tapFabAction(tester, 'View Requisition History');

      expect(find.text('Requisition History'), findsOneWidget);
      expect(
        api.callsTo(ApiEndpoints.requisitionHistoryById('r-1')),
        hasLength(1),
      );
    });

    testWidgets('offers only history without write permissions', (
      tester,
    ) async {
      await openRequisitionPage(
        tester,
        FakeRequisitionApi(),
        _screen,
        denied: {'create', 'update', 'delete', 'submit'},
      );

      expect(find.byTooltip('View Requisition History'), findsOneWidget);
      expect(find.byTooltip('Open Actions'), findsNothing);
    });

    testWidgets('exports a PDF', (tester) async {
      final downloads = FakeDownloadManager();
      await openRequisitionPage(
        tester,
        FakeRequisitionApi(),
        _screen,
        downloads: downloads,
      );

      await tap(tester, find.byTooltip('Export'));
      await tap(tester, find.text('Export PDF'));

      expect(
        downloads.downloads.single.url,
        contains('requisitions-export/pdf/?requisition_id=r-1'),
      );
      expect(downloads.downloads.single.fileName, endsWith('.pdf'));
      await settleToasts(tester);
    });

    testWidgets('shows the quantity adjustments made', (tester) async {
      await openRequisitionPage(
        tester,
        FakeRequisitionApi(
          detail: {
            ...requisitionDetailJson(status: 'SUBMITTED'),
            'quantity_adjustment_count': 1,
          },
        ),
        _screen,
      );

      await tap(tester, find.byTooltip('Quantity Adjustments'));

      expect(find.text('Stock already on site'), findsOneWidget);
    });
  });

  group('line items', () {
    testWidgets('lists them, and a tap shows the figures', (tester) async {
      await _openLines(tester, FakeRequisitionApi());

      expect(find.text('1. Portland Cement'), findsOneWidget);
      expect(find.text('1 item'), findsOneWidget);
      expect(find.text('Total 5,000'), findsOneWidget);

      await tap(tester, find.text('1. Portland Cement'));
      expect(find.text('Building Materials'), findsOneWidget);
    });

    testWidgets('cards use the compact type scale', (tester) async {
      await _openLines(tester, FakeRequisitionApi());
      final theme = Theme.of(tester.element(find.byType(RequisitionLineCard)));

      expect(
        tester.widget<Text>(find.text('1. Portland Cement')).style?.fontSize,
        theme.textTheme.bodySmall?.fontSize,
      );
      expect(
        tester.widget<Text>(find.text('10 bag × 500 = 5,000')).style?.fontSize,
        theme.textTheme.labelLarge?.fontSize,
      );
    });

    testWidgets('a budgeted line shows its budget and how far it has got', (
      tester,
    ) async {
      await _openLines(
        tester,
        FakeRequisitionApi(
          lines: [
            {
              ...requisitionLineJson(),
              'requisition_item_type': 'BUDGETED_BOQ_ITEMS',
              'requested_quantity': '12.000',
              'item_sub_category': 'Cement',
              'project_work_name': 'Foundation',
              'boq_item_name': 'Concrete Works',
              'boq_planned_quantity': '100.000',
              'total_committed_quantity_on_requisition_date': '60.000',
              'remaining_quantity_on_requisition_date': '40.000',
              'is_over_budget': true,
              'over_budget_by': '3.000',
              'ordered_quantity': '8.000',
              'order_status_display': 'Partly Ordered',
              'received_quantity': '5.000',
              'receive_status_display': 'Partly Received',
              'issued_quantity': '2.000',
              'transferred_quantity': '1.000',
              'specification': 'Grade 52.5',
              'requisition_remarks': 'Deliver early',
            },
          ],
        ),
      );
      expect(find.text('Over Budget'), findsOneWidget);
      expect(find.text('Adjusted from 12 bag'), findsOneWidget);

      await tap(tester, find.text('1. Portland Cement'));

      for (final text in [
        'Building Materials › Cement',
        'Foundation',
        'Concrete Works',
        '100 bag',
        '60 bag',
        '40 bag',
        '3 bag',
        '8 bag · Partly Ordered',
        '5 bag · Partly Received',
        '2 bag',
        '1 bag',
        'Grade 52.5',
        'Deliver early',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
    });

    testWidgets('editing a budgeted line shows the budget figures it holds', (
      tester,
    ) async {
      final api = FakeRequisitionApi(
        lines: [
          {
            ...requisitionLineJson(),
            'requisition_item_type': 'BUDGETED_BOQ_ITEMS',
            'project_work': 'pw-1',
            'project_work_name': 'Foundation',
            'boq_planned_quantity': '100.000',
            'total_committed_quantity_on_requisition_date': '95.000',
            'remaining_quantity_on_requisition_date': '5.000',
          },
        ],
      );
      await _openLines(tester, api);

      await _lineAction(tester, 'Edit');

      final panel = find.byType(RequisitionBudgetPanel);
      for (final text in ['100 bag', '95 bag', '5 bag']) {
        expect(
          find.descendant(of: panel, matching: find.text(text)),
          findsOneWidget,
          reason: text,
        );
      }
      // The line asks for 10 and, on a draft, is not among the committed.
      expect(
        find.text(
          'Over the remaining budget by 5 bag. It can still be requested.',
        ),
        findsOneWidget,
      );
      // A line does not say which BOQ line it is from, so nothing is fetched.
      expect(api.callsTo(ApiEndpoints.requisitionItemsByType), isEmpty);
    });

    testWidgets('searches by name and SKU', (tester) async {
      await _openLines(tester, FakeRequisitionApi(lines: _twoLines()));

      await tester.enterText(find.byType(TextFormField), 'stl-12');
      await tester.pumpAndSettle();
      expect(find.text('2. Steel Rod'), findsOneWidget);
      expect(find.text('1. Portland Cement'), findsNothing);

      await tester.enterText(find.byType(TextFormField), 'gravel');
      await tester.pumpAndSettle();
      expect(find.text('No items match "gravel".'), findsOneWidget);

      await tap(tester, find.byTooltip('Clear item search'));
      expect(find.text('1. Portland Cement'), findsOneWidget);
    });

    testWidgets('keeps the search when coming back to the tab', (tester) async {
      await _openLines(tester, FakeRequisitionApi(lines: _twoLines()));
      await tester.enterText(find.byType(TextFormField), 'steel');
      await tester.pumpAndSettle();

      await openTab(tester, 'Stock Transfers');
      await openTab(tester, 'Line Items');

      expect(find.text('steel'), findsOneWidget);
      expect(find.text('1. Portland Cement'), findsNothing);
    });

    testWidgets('says what to do on an empty draft', (tester) async {
      await _openLines(tester, FakeRequisitionApi(lines: []));

      expect(
        find.text('No items yet. Add at least one before submitting.'),
        findsOneWidget,
      );
    });

    testWidgets('a failed load can be retried', (tester) async {
      final lines = ApiEndpoints.requisitionLinesFetchByRequisition('r-1');
      final api = FakeRequisitionApi()..failures[lines] = 'Lines are down';
      await _openLines(tester, api);
      expect(find.text('Lines are down'), findsOneWidget);

      api.failures.clear();
      await tap(tester, find.text('Retry'));

      expect(find.text('1. Portland Cement'), findsOneWidget);
    });

    testWidgets('edits a line without sending its item', (tester) async {
      final api = FakeRequisitionApi();
      await _openLines(tester, api);

      await _lineAction(tester, 'Edit');
      expect(find.byType(RequisitionLineFormModal), findsOneWidget);
      await tap(tester, find.text('Save Changes'));

      final update = api
          .callsTo(ApiEndpoints.requisitionLineItemUpdate('l-1'))
          .single;
      expect(update.data!.containsKey('requisition_item'), isFalse);
      expect(update.data!['requisition_quantity'], 10);
      expect(update.data!['unit'], 'u-1');
      expect(find.byType(RequisitionLineFormModal), findsNothing);
      await settleToasts(tester);
    });

    testWidgets('removes a line after confirming', (tester) async {
      final api = FakeRequisitionApi();
      await _openLines(tester, api);

      await _lineAction(tester, 'Remove');
      await tap(tester, _inDialog('Delete'));

      expect(
        api.callsTo(ApiEndpoints.requisitionLineItemDelete('l-1')),
        hasLength(1),
      );
      await settleToasts(tester);
    });

    testWidgets('opens a line\'s history', (tester) async {
      final api = FakeRequisitionApi();
      await _openLines(tester, api);

      await _lineAction(tester, 'View History');

      expect(find.text('Line Item History'), findsOneWidget);
      expect(
        api.callsTo(ApiEndpoints.requisitionLineItemHistoryById('l-1')),
        hasLength(1),
      );
    });

    testWidgets('the add form switches between budgeted and general', (
      tester,
    ) async {
      await _openLines(tester, FakeRequisitionApi());

      await tapFabAction(tester, 'Add Line Item');
      expect(find.text('Select Project Work'), findsWidgets);
      await tap(
        tester,
        find.descendant(
          of: find.byType(RequisitionLineFormModal),
          matching: find.text('General'),
        ),
      );

      expect(find.text('Select Item'), findsWidgets);
    });

    testWidgets('refreshes a draft\'s budget figures', (tester) async {
      final api = FakeRequisitionApi();
      await _openLines(tester, api);

      await tapFabAction(tester, 'Refresh Budget Figures');

      expect(
        api.callsTo(ApiEndpoints.requisitionRefreshBudget('r-1')).single.method,
        'POST',
      );
      await settleToasts(tester);
    });

    testWidgets('a signatory adjusts a quantity with a reason', (tester) async {
      final api = FakeRequisitionApi(
        detail: requisitionDetailJson(status: 'SUBMITTED', canAdjust: true),
      );
      await _openLines(tester, api);

      await tapFabAction(tester, 'Adjust Quantities');
      final fields = find.descendant(
        of: find.byType(AdjustQuantitiesModal),
        matching: find.byType(TextFormField),
      );
      await tester.enterText(fields.first, '6');
      await tester.enterText(fields.last, 'Stock on site');
      await tap(tester, find.text('Save Adjustment'));

      expect(
        api
            .callsTo(ApiEndpoints.requisitionAdjustQuantities('r-1'))
            .single
            .data,
        {
          'reason': 'Stock on site',
          'lines': [
            {'line_id': 'l-1', 'quantity': 6.0},
          ],
        },
      );
      await settleToasts(tester);
    });

    testWidgets('a draft has nothing to select', (tester) async {
      await _openLines(tester, FakeRequisitionApi());

      await tester.longPress(find.text('1. Portland Cement'));
      await tester.pumpAndSettle();

      expect(find.byType(SelectionModeBar), findsNothing);
      expect(find.byTooltip('Select Items'), findsNothing);
    });
  });

  group('selecting line items', () {
    testWidgets('a long press starts it with that line ticked', (tester) async {
      await _openLines(tester, _approved());

      await tester.longPress(find.text('1. Portland Cement'));
      await tester.pumpAndSettle();

      expect(find.byType(SelectionModeBar), findsOneWidget);
      expect(find.text('1 selected'), findsOneWidget);
      expect(find.text('Add to Summary (1)'), findsOneWidget);
      expect(find.text('Raise for PO (1)'), findsOneWidget);
      // The cards' own menus are out of the way while ticking.
      expect(find.byTooltip('Line item actions'), findsNothing);
    });

    testWidgets('the button starts it empty; Select All ticks everything', (
      tester,
    ) async {
      await _openLines(tester, _approved());
      await tapFabAction(tester, 'Select Items');
      expect(find.text('0 selected'), findsOneWidget);
      expect(_bulkButton(tester, 'Raise for PO').onPressed, isNull);

      await tap(tester, find.text('Select All'));
      expect(find.text('2 selected'), findsOneWidget);
      // One of the two is already on today's summary.
      expect(find.text('Add to Summary (1)'), findsOneWidget);
      expect(find.text('Raise for PO (2)'), findsOneWidget);

      await tap(tester, find.text('Deselect All'));
      expect(find.text('0 selected'), findsOneWidget);
    });

    testWidgets('Select All covers only what the search shows', (tester) async {
      await _openLines(tester, _approved());
      await tapFabAction(tester, 'Select Items');
      await tester.enterText(find.byType(TextFormField), 'steel');
      await tester.pumpAndSettle();

      await tap(tester, find.text('Select All'));

      expect(find.text('1 selected'), findsOneWidget);
      expect(find.text('Deselect All'), findsOneWidget);
    });

    testWidgets('tapping a card ticks and unticks it', (tester) async {
      await _openLines(tester, _approved());
      await tapFabAction(tester, 'Select Items');

      await tap(tester, find.text('2. Steel Rod'));
      expect(find.text('1 selected'), findsOneWidget);
      await tap(tester, find.text('2. Steel Rod'));
      expect(find.text('0 selected'), findsOneWidget);
    });

    testWidgets('Cancel and back both leave selection first', (tester) async {
      await _openLines(tester, _approved());

      await tapFabAction(tester, 'Select Items');
      await tap(tester, find.text('Cancel'));
      expect(find.byType(SelectionModeBar), findsNothing);

      await tapFabAction(tester, 'Select Items');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(SelectionModeBar), findsNothing);
      expect(find.byType(RequisitionDetailsScreen), findsOneWidget);
    });

    testWidgets('adds the ticked lines to today\'s summary', (tester) async {
      final api = _approved();
      await _openLines(tester, api);
      await tapFabAction(tester, 'Select Items');
      await tap(tester, find.text('Select All'));

      await tap(tester, find.text('Add to Summary (1)'));
      final modal = find.byType(AddToSummaryModal);
      expect(modal, findsOneWidget);
      expect(
        find.descendant(of: modal, matching: find.text('1. Portland Cement')),
        findsOneWidget,
      );
      await tap(tester, find.text('Select Header Type'));
      await tap(tester, find.text('Emergency').last);
      await tap(
        tester,
        find.descendant(of: modal, matching: find.bySubtype<ElevatedButton>()),
      );

      expect(api.callsTo(ApiEndpoints.requisitionLinesAddToToday).single.data, {
        'requisition_lines': ['l-1'],
        'header_type': 'EMERGENCY',
      });
      expect(find.byType(SelectionModeBar), findsNothing);
      await settleToasts(tester);
    });

    testWidgets('a refused add keeps the selection', (tester) async {
      final api = _approved()
        ..failures[ApiEndpoints.requisitionLinesAddToToday] =
            'Already added for today';
      await _openLines(tester, api);
      await tester.longPress(find.text('1. Portland Cement'));
      await tester.pumpAndSettle();

      await tap(tester, find.text('Add to Summary (1)'));
      await tap(tester, find.text('Select Header Type'));
      await tap(tester, find.text('Regular').last);
      await tester.tap(
        find.descendant(
          of: find.byType(AddToSummaryModal),
          matching: find.bySubtype<ElevatedButton>(),
        ),
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(find.text('Already added for today'), findsOneWidget);
      expect(find.text('1 selected'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('header types can be retried', (tester) async {
      final api = _approved()
        ..failures[ApiEndpoints.requisitionLinesUtils] = 'Down';
      await _openLines(tester, api);
      await tester.longPress(find.text('1. Portland Cement'));
      await tester.pumpAndSettle();
      await tap(tester, find.text('Add to Summary (1)'));

      api.failures.clear();
      await tap(tester, find.text('Could not load header types. Retry'));

      expect(find.text('Select Header Type'), findsOneWidget);
    });

    testWidgets('raises the ticked lines for a PO', (tester) async {
      final api = _approved();
      await _openLines(tester, api);
      await tapFabAction(tester, 'Select Items');
      await tap(tester, find.text('2. Steel Rod'));

      await tap(tester, find.text('Raise for PO (1)'));
      await tap(tester, find.text('Raise'));

      final data = api.callsTo(ApiEndpoints.requisitionRaiseForPo).single.data!;
      expect(data['raise_entire'], isFalse);
      expect(data['line_item_ids'], ['l-2']);
      expect(find.byType(SelectionModeBar), findsNothing);
      await settleToasts(tester);
    });

    testWidgets('goes on to the requisition it raised', (tester) async {
      final api = _approved();
      await openRequisitionPage(tester, api, _screen);

      await tapFabAction(tester, 'Raise for PO');
      await tap(tester, find.text('Raise for PO (2)'));
      await tap(tester, find.text('Raise'));

      expect(
        find.textContaining('opened ${AppRoutes.raisedRequisitionDetails}'),
        findsOneWidget,
      );
      expect(find.textContaining('id: raised-9'), findsOneWidget);
    });

    testWidgets('stays put when the raised requisition may not be opened', (
      tester,
    ) async {
      final api = _approved();
      await openRequisitionPage(
        tester,
        api,
        _screen,
        denied: {'raised-requisitions-for-purchase:view'},
      );

      await tapFabAction(tester, 'Raise for PO');
      await tap(tester, find.text('Raise for PO (2)'));
      await tap(tester, find.text('Raise'));

      expect(find.textContaining('opened '), findsNothing);
      expect(api.callsTo(ApiEndpoints.requisitionRaiseForPo), hasLength(1));
      await settleToasts(tester);
    });

    testWidgets('Raise for PO on the overview ticks every line', (
      tester,
    ) async {
      final api = _approved();
      await openRequisitionPage(tester, api, _screen);

      await tapFabAction(tester, 'Raise for PO');
      expect(find.text('2 selected'), findsOneWidget);
      await tap(tester, find.text('Raise for PO (2)'));
      await tap(tester, find.text('Raise'));

      final data = api.callsTo(ApiEndpoints.requisitionRaiseForPo).single.data!;
      expect(data['raise_entire'], isTrue);
      await settleToasts(tester);
    });

    testWidgets('without the PO permission only unadded lines can be ticked', (
      tester,
    ) async {
      await _openLines(
        tester,
        _approved(),
        denied: {'raised-requisitions-for-purchase:create'},
      );
      expect(find.text('Added to Summary'), findsOneWidget);

      await tester.longPress(find.text('2. Steel Rod'));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(
        find.text("This item is already on today's summary"),
        findsOneWidget,
      );
      expect(find.byType(SelectionModeBar), findsNothing);
      await settleToasts(tester);

      await tapFabAction(tester, 'Select Items');
      await tap(tester, find.text('Select All'));
      expect(find.text('1 selected'), findsOneWidget);
      expect(find.textContaining('Raise for PO'), findsNothing);
    });

    testWidgets('without the summary permission there is no Add to Summary', (
      tester,
    ) async {
      await _openLines(
        tester,
        _approved(),
        denied: {'daily-site-requisitions:create'},
      );

      await tapFabAction(tester, 'Select Items');

      expect(find.textContaining('Add to Summary'), findsNothing);
      expect(find.text('Raise for PO (0)'), findsOneWidget);
    });

    testWidgets('with neither permission there is nothing to select', (
      tester,
    ) async {
      await _openLines(
        tester,
        _approved(),
        denied: {
          'daily-site-requisitions:create',
          'raised-requisitions-for-purchase:create',
        },
      );

      expect(find.byTooltip('Select Items'), findsNothing);
    });
  });

  testWidgets('leaving the page while a bulk action runs is harmless', (
    tester,
  ) async {
    await openRequisitionPage(tester, _approved(), const SizedBox());
    final provider = RequisitionDetailsProvider(
      repository: RequisitionRepository(apiService: _approved()),
      downloadManager: FakeDownloadManager(),
      id: 'r-1',
    );
    await provider.load();
    provider.enterSelectionMode('l-1');

    final raising = provider.raiseSelectedForPo('');
    provider.dispose();

    expect(await raising, isTrue);
    await settleToasts(tester);
  });

  testWidgets('every empty tab says so in the middle of the screen', (
    tester,
  ) async {
    await openRequisitionPage(
      tester,
      FakeRequisitionApi(
        lines: [],
        purchaseOrders: noPurchaseOrders,
        materialIssues: {'rows': <dynamic>[]},
        stockTransfers: {'transfers': <dynamic>[]},
      ),
      _screen,
    );

    for (final tab in [
      'Line Items',
      'Purchase Orders',
      'Material Issues',
      'Stock Transfers',
    ]) {
      await openTab(tester, tab);

      expect(
        tester.getCenter(find.byType(RequisitionMessage)).dy,
        closeTo(tester.getCenter(find.byType(TabBarView)).dy, 1),
        reason: tab,
      );
    }
  });

  group('purchase orders', () {
    testWidgets('shows the orders, what was raised and each line', (
      tester,
    ) async {
      await openRequisitionPage(tester, FakeRequisitionApi(), _screen);
      await openTab(tester, 'Purchase Orders');

      expect(find.text('Purchase Orders (2)'), findsOneWidget);
      expect(find.text('Ordered 3,000'), findsOneWidget);
      expect(find.text('PO-2026-014'), findsOneWidget);
      expect(find.text('Shah Cement Supply'), findsOneWidget);
      expect(find.text('BDT 3,000'), findsOneWidget);
      // The draft order doesn't count yet.
      expect(find.text('Not Counted Yet'), findsOneWidget);
      expect(find.text('Raised for Purchase'), findsOneWidget);
      expect(find.text('3 items'), findsOneWidget);
      expect(find.text('Procurement by Line'), findsOneWidget);
      expect(find.text('Ordered 6 of 10'), findsOneWidget);
      expect(find.text('Received 0 of 10'), findsOneWidget);
    });

    testWidgets('opens an order and a raised requisition', (tester) async {
      await openRequisitionPage(tester, FakeRequisitionApi(), _screen);
      await openTab(tester, 'Purchase Orders');

      await tap(tester, find.text('PO-2026-014'));

      expect(
        find.textContaining('opened ${AppRoutes.purchaseOrderDetails}'),
        findsOneWidget,
      );
      expect(find.textContaining('id: po-1'), findsOneWidget);
    });

    testWidgets('opens what was raised for purchase', (tester) async {
      await openRequisitionPage(tester, FakeRequisitionApi(), _screen);
      await openTab(tester, 'Purchase Orders');

      await tap(tester, find.text('3 items'));

      expect(
        find.textContaining('opened ${AppRoutes.raisedRequisitionDetails}'),
        findsOneWidget,
      );
      expect(find.textContaining('id: raised-1'), findsOneWidget);
    });

    testWidgets('leaves the documents unopened without permission', (
      tester,
    ) async {
      await openRequisitionPage(
        tester,
        FakeRequisitionApi(),
        _screen,
        denied: {
          'purchase-order:view',
          'raised-requisitions-for-purchase:view',
        },
      );
      await openTab(tester, 'Purchase Orders');

      await tap(tester, find.text('PO-2026-014'));
      await tap(tester, find.text('3 items'));

      expect(find.textContaining('opened '), findsNothing);
    });

    testWidgets('says when none has been raised', (tester) async {
      await openRequisitionPage(
        tester,
        FakeRequisitionApi(purchaseOrders: noPurchaseOrders),
        _screen,
      );
      await openTab(tester, 'Purchase Orders');

      expect(
        find.text(
          'No purchase order has been raised against this requisition yet.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('a failure stays in its tab and can be retried', (
      tester,
    ) async {
      final endpoint = ApiEndpoints.requisitionPurchaseOrders('r-1');
      final api = FakeRequisitionApi()..failures[endpoint] = 'Orders are down';
      await openRequisitionPage(tester, api, _screen);
      expect(find.text('Rampura Residential Tower'), findsOneWidget);
      await openTab(tester, 'Purchase Orders');
      expect(find.text('Orders are down'), findsOneWidget);

      api.failures.clear();
      await tap(tester, find.text('Retry'));

      expect(find.text('PO-2026-014'), findsOneWidget);
    });
  });

  group('material issues', () {
    testWidgets('shows the issues and each line', (tester) async {
      await openRequisitionPage(tester, FakeRequisitionApi(), _screen);
      await openTab(tester, 'Material Issues');

      expect(find.text('Material Issues (2)'), findsOneWidget);
      expect(find.text('Issued 2,000'), findsOneWidget);
      expect(find.text('MI-2026-007'), findsOneWidget);
      expect(find.text('Central Store'), findsOneWidget);
      expect(find.text('Voucher JV-101'), findsOneWidget);
      expect(find.text('Reversed'), findsOneWidget);
      expect(find.text('Issued 4 of 10'), findsOneWidget);
      expect(find.text('Partly Issued'), findsOneWidget);
    });

    testWidgets('says when nothing has been issued', (tester) async {
      await openRequisitionPage(
        tester,
        FakeRequisitionApi(materialIssues: {'rows': <dynamic>[]}),
        _screen,
      );
      await openTab(tester, 'Material Issues');

      expect(
        find.text('No material has been issued against this requisition yet.'),
        findsOneWidget,
      );
    });
  });

  group('stock transfers', () {
    testWidgets('shows the transfers and each line', (tester) async {
      await openRequisitionPage(tester, FakeRequisitionApi(), _screen);
      await openTab(tester, 'Stock Transfers');

      expect(find.text('Stock Transfers (1)'), findsOneWidget);
      expect(find.text('ST-2026-003'), findsOneWidget);
      expect(find.text('Central Store → Site Store'), findsOneWidget);
      // The two served lines together.
      expect(find.text('Qty 3.5'), findsOneWidget);
      expect(find.text('Not Counted Yet'), findsOneWidget);
      expect(find.text('Transferred 10 of 10'), findsOneWidget);
    });

    testWidgets('says when nothing has been transferred', (tester) async {
      await openRequisitionPage(
        tester,
        FakeRequisitionApi(stockTransfers: {'transfers': <dynamic>[]}),
        _screen,
      );
      await openTab(tester, 'Stock Transfers');

      expect(
        find.text(
          'No stock has been transferred against this requisition yet.',
        ),
        findsOneWidget,
      );
    });
  });
}
