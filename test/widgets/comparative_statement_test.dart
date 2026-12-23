import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/procurementManagement/comparative_statement_details_screen.dart';
import 'package:nexora/screens/procurementManagement/comparative_statement_screen.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/widgets/cards/standard_list_card.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/no_permission.dart';

import '../helpers/asset_setup_fixtures.dart' show ownCompanyId;
import '../helpers/collapsing_header.dart';
import '../helpers/comparative_statement_fixtures.dart';
import '../helpers/raised_requisition_fixtures.dart';
import '../helpers/requisition_fixtures.dart' show FakeDownloadManager;
import '../helpers/requisition_test_app.dart'
    show openTab, settleToasts, tap, tapFabAction;
import '../helpers/rfq_fixtures.dart';
import '../helpers/supplier_quotation_fixtures.dart';

const _list = ComparativeStatementScreen();
const _details = ComparativeStatementDetailsScreen(
  id: comparisonId,
  companyId: ownCompanyId,
);
final _detailsEndpoint = ApiEndpoints.comparisonDetails(comparisonId);

Finder _field(String label) => find.byWidgetPredicate(
  (w) => w is CustomTextFormField && (w.label?.startsWith(label) ?? false),
);

Finder _input(String label) =>
    find.descendant(of: _field(label), matching: find.byType(EditableText));

Future<void> _enter(WidgetTester tester, String label, String text) async {
  await tester.enterText(_input(label), text);
  await tester.pumpAndSettle();
}

Future<void> _submit(WidgetTester tester, String label) =>
    tap(tester, find.widgetWithText(ElevatedButton, label));

Future<void> _confirm(WidgetTester tester, String label) => tap(
  tester,
  find
      .descendant(of: find.byType(AlertDialog), matching: find.text(label))
      .last,
);

/// Closes a dropdown by tapping outside it.
Future<void> _closePanel(WidgetTester tester) async {
  await tester.tapAt(const Offset(5, 5));
  await tester.pumpAndSettle();
}

Future<void> _expectRefused(
  WidgetTester tester,
  FakeComparisonApi api,
  String submit,
  String message,
) async {
  await tester.tap(find.widgetWithText(ElevatedButton, submit));
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(find.text(message), findsOneWidget);
  expect(api.writes, isEmpty);
  await settleToasts(tester);
}

Finder _detail(String text) => find.text(text, findRichText: true);

Future<void> _lineAction(
  WidgetTester tester,
  String item,
  String action,
) async {
  await tap(tester, find.byTooltip('Actions for $item'));
  await tap(tester, find.text(action));
}

/// Opens the new-statement form from the list.
Future<FakeComparisonApi> _openForm(WidgetTester tester) async {
  final api = FakeComparisonApi();
  await openRaisedPage(tester, api, _list);
  await tapFabAction(tester, 'Create Comparative Statement');
  return api;
}

void main() {
  group('Comparative statement list', () {
    testWidgets('shows the statements made', (tester) async {
      final api = FakeComparisonApi();
      await openRaisedPage(tester, api, _list);

      expect(find.text('PRJ-1-CS-261215-1'), findsOneWidget);
      expect(find.text('PRJ-1-CS-261216-1'), findsOneWidget);
      expect(find.text('Draft'), findsOneWidget);
      expect(find.text('Approved'), findsOneWidget);
      expect(find.text('PRJ-1-RFQ-261210-1'), findsNWidgets(2));
      expect(_detail('Quotations: 2'), findsNWidgets(2));
      expect(_detail('Awarded Items: 2'), findsOneWidget);
      expect(_detail('Unawarded Items: 2'), findsOneWidget);
      expect(_detail('Created By: Rahim Uddin'), findsNWidgets(2));
      expect(find.byType(StandardListCard), findsNWidgets(2));
      expect(
        api.callsTo(ApiEndpoints.comparisonList).single.query['company_id'],
        ownCompanyId,
      );
    });

    testWidgets('searches on the server', (tester) async {
      final api = FakeComparisonApi();
      await openRaisedPage(tester, api, _list);

      await tester.enterText(find.byType(EditableText).first, 'RFQ-1');
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(
        api.callsTo(ApiEndpoints.comparisonList).last.query['search'],
        'RFQ-1',
      );
    });

    testWidgets('filters by status and RFQ', (tester) async {
      final api = FakeComparisonApi();
      await openRaisedPage(tester, api, _list);

      await tap(tester, find.byTooltip('Filters'));
      await tap(tester, find.text('All Statuses'));
      await tap(tester, find.text('Pending Approval').last);
      await tap(tester, find.text('All RFQs'));
      await tap(tester, find.text('PRJ-1-RFQ-261210-1').last);

      final query = api.callsTo(ApiEndpoints.comparisonList).last.query;
      expect(query['status'], 'PENDING_APPROVAL');
      expect(query['rfq'], rfqId);
    });

    testWidgets('opens a statement with its company', (tester) async {
      await openRaisedPage(tester, FakeComparisonApi(), _list);

      await tap(tester, find.text('PRJ-1-CS-261215-1'));

      expect(
        find.text(
          'opened ${AppRoutes.comparativeStatementDetails} '
          '(companyId: $ownCompanyId, id: $comparisonId)',
        ),
        findsOneWidget,
      );
    });

    testWidgets('shows a statement\'s history', (tester) async {
      final api = FakeComparisonApi();
      await openRaisedPage(tester, api, _list);

      // Both statements are on the same RFQ; the first is the draft.
      await tap(tester, find.byTooltip('Actions for PRJ-1-RFQ-261210-1').first);
      await tap(tester, find.text('View History'));

      expect(
        api.callsTo(ApiEndpoints.comparisonHistoryById(comparisonId)),
        hasLength(1),
      );
    });

    testWidgets('says when there is none', (tester) async {
      await openRaisedPage(
        tester,
        FakeComparisonApi()..comparisons = [],
        _list,
      );

      expect(find.text('No comparative statements yet.'), findsOneWidget);
    });

    testWidgets('keeps out a user without permission', (tester) async {
      final api = FakeComparisonApi();
      await openRaisedPage(
        tester,
        api,
        _list,
        denied: {'comparative-statement:view'},
      );

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(api.callsTo(ApiEndpoints.comparisonList), isEmpty);
    });

    testWidgets('leaves out what the user may not do', (tester) async {
      await openRaisedPage(
        tester,
        FakeComparisonApi(),
        _list,
        denied: {
          'comparative-statement:create',
          'comparative-statement:audit-view',
          'comparative-statement:audit-view-model',
        },
      );

      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.byTooltip('Create Comparative Statement'), findsNothing);
      expect(find.byTooltip('Actions for PRJ-1-RFQ-261210-1'), findsNothing);
    });
  });

  group('Create comparative statement', () {
    testWidgets('asks for what is missing', (tester) async {
      final api = await _openForm(tester);

      await _expectRefused(tester, api, 'Create', 'RFQ selection is required');
      // Nothing can be picked before the RFQ is.
      expect(find.text('Select an RFQ first'), findsOneWidget);
      await tap(tester, find.text('Select a request for quotation'));
      await tap(tester, find.text('PRJ-1-RFQ-261210-1').last);
      await _expectRefused(
        tester,
        api,
        'Create',
        'Please select at least one supplier quotation to compare.',
      );
    });

    testWidgets('lists the submitted quotations of the RFQ chosen', (
      tester,
    ) async {
      final api = await _openForm(tester);

      await tap(tester, find.text('Select a request for quotation'));
      await tap(tester, find.text('PRJ-1-RFQ-261210-1').last);
      await tap(tester, find.text('Select the quotations to compare'));

      expect(find.text('Acme Traders'), findsOneWidget);
      expect(find.text('Zenith Supply'), findsOneWidget);
      final asked = api.callsTo(ApiEndpoints.comparisonUtils).last;
      expect(asked.query['supplier_quotations'], 'true');
      expect(asked.query['rfq_id'], rfqId);
      expect(asked.query['company_id'], ownCompanyId);
    });

    testWidgets('creates one and opens it', (tester) async {
      final api = await _openForm(tester);

      await tap(tester, find.text('Select a request for quotation'));
      await tap(tester, find.text('PRJ-1-RFQ-261210-1').last);
      await tap(tester, find.text('Select the quotations to compare'));
      await tap(tester, find.text('Acme Traders').last);
      await tap(tester, find.text('Zenith Supply').last);
      await _closePanel(tester);
      await _enter(tester, 'Recommendation Notes', 'Both are close');
      await _submit(tester, 'Create');

      final write = api.writes.single;
      expect(write.method, 'POST');
      expect(write.endpoint, ApiEndpoints.comparisonCreate);
      expect(write.data, {
        'rfq_id': rfqId,
        'compared_quotation_ids': [quotationId, zenithQuotationId],
        'recommendation_notes': 'Both are close',
      });
      // It is opened, with the company it was made for.
      expect(
        find.text(
          'opened ${AppRoutes.comparativeStatementDetails} '
          '(companyId: $ownCompanyId, id: $comparisonId)',
        ),
        findsOneWidget,
      );
      await settleToasts(tester);
    });

    testWidgets('says why the server would not make it', (tester) async {
      final api = await _openForm(tester);
      api.failures[ApiEndpoints.comparisonCreate] =
          'A CS can only be created for a PUBLISHED RFQ.';

      await tap(tester, find.text('Select a request for quotation'));
      await tap(tester, find.text('PRJ-1-RFQ-261210-1').last);
      await tap(tester, find.text('Select the quotations to compare'));
      await tap(tester, find.text('Acme Traders').last);
      await _closePanel(tester);
      await tester.tap(find.widgetWithText(ElevatedButton, 'Create'));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(
        find.text('A CS can only be created for a PUBLISHED RFQ.'),
        findsOneWidget,
      );
      // The form stays, with what was chosen.
      expect(find.widgetWithText(ElevatedButton, 'Create'), findsOneWidget);
      await settleToasts(tester);
    });
  });

  group('Comparative statement page', () {
    testWidgets('has an overview, the comparison and the quotations', (
      tester,
    ) async {
      await openRaisedPage(tester, FakeComparisonApi(), _details);

      expect(find.text('PRJ-1-CS-261215-1'), findsWidgets);
      expect(find.text('Draft'), findsOneWidget);
      expect(find.text('PRJ-1-RFQ-261210-1'), findsWidgets);
      expect(find.text('REQ-0042'), findsOneWidget);
      expect(find.text('Zenith is cheaper'), findsOneWidget);
      expect(find.text('Rahim Uddin'), findsWidgets);
      expect(find.text('Rejection Reason'), findsNothing);
      expect(find.text('Quotations Compared'), findsOneWidget);
      expect(find.text('Awarded Items'), findsOneWidget);
      expect(find.text('Unawarded Items'), findsOneWidget);
      // Nothing is given yet, so no supplier has a total.
      expect(find.textContaining('items ·'), findsNothing);
      expect(find.text('Cement'), findsNothing);

      await openTab(tester, 'Comparison');

      expect(find.text('Cement'), findsOneWidget);
      expect(find.text('Sand'), findsOneWidget);
      expect(find.text('Unawarded'), findsNWidgets(2));
      expect(find.text('Quantity 50'), findsOneWidget);
      // The lower of two prices is marked, as is the only one.
      expect(_detail('Acme Traders: 500 each · 25,650'), findsOneWidget);
      expect(
        _detail('Zenith Supply: 480 each · 24,900 · Lowest'),
        findsOneWidget,
      );
      expect(
        _detail('Acme Traders: 100 each · 1,050 · Lowest'),
        findsOneWidget,
      );
      expect(_detail('Zenith Supply: —'), findsOneWidget);

      await openTab(tester, 'Quotations');

      expect(find.text('PRJ-1-SQ-261212-1'), findsOneWidget);
      expect(find.text('PRJ-1-SQ-261212-2'), findsOneWidget);
      expect(_detail('Grand Total: 26,700'), findsOneWidget);
      expect(_detail('Grand Total: 24,900'), findsOneWidget);
    });

    testWidgets('folds its app bar away on scrolling', (tester) async {
      await openRaisedPage(tester, FakeComparisonApi(), _details);

      await expectAppBarCollapsesOnEveryTab(tester);
    });

    testWidgets('opens the RFQ and the requisition', (tester) async {
      await openRaisedPage(tester, FakeComparisonApi(), _details);

      await tap(tester, find.text('Open RFQ'));
      expect(
        find.text(
          'opened ${AppRoutes.rfqDetails} '
          '(companyId: $ownCompanyId, id: $rfqId)',
        ),
        findsOneWidget,
      );
    });

    testWidgets('opens the requisition it came from', (tester) async {
      await openRaisedPage(tester, FakeComparisonApi(), _details);

      await tap(tester, find.text('Open Requisition'));

      expect(
        find.text(
          'opened ${AppRoutes.requisitionDetails} $comparisonRequisitionId',
        ),
        findsOneWidget,
      );
    });

    testWidgets('marks what was awarded and totals it by supplier', (
      tester,
    ) async {
      final api = FakeComparisonApi()
        ..comparison = comparisonRecordJson(
          cementAward: comparisonAwardJson(),
          sandAwarded: true,
        );
      await openRaisedPage(tester, api, _details);

      expect(find.text('2 items · 26,700'), findsOneWidget);

      await openTab(tester, 'Comparison');

      expect(find.text('Awarded: Acme Traders'), findsNWidgets(2));
      expect(find.text('Unawarded'), findsNothing);
      expect(
        _detail('Acme Traders: 500 each · 25,650 · Awarded'),
        findsOneWidget,
      );
    });

    testWidgets('awards an item to one supplier', (tester) async {
      final api = FakeComparisonApi();
      await openRaisedPage(tester, api, _details);
      await openTab(tester, 'Comparison');

      await _lineAction(tester, 'Cement', 'Award to Zenith Supply');
      expect(find.text('Award Line Item'), findsOneWidget);
      // What is being awarded, before it is.
      expect(find.text('PRJ-1-SQ-261212-2'), findsOneWidget);
      await _enter(tester, 'Award Notes', 'Lowest price');
      await _submit(tester, 'Award');

      final write = api.writes.single;
      expect(write.method, 'POST');
      expect(write.endpoint, ApiEndpoints.comparisonAwardLine(comparisonId));
      expect(write.data, {
        'rfq_line_item_id': 1,
        'supplier_quotation_line_id': zenithCementPrice,
        'award_notes': 'Lowest price',
      });
      // Read again, to show what it became.
      expect(api.callsTo(_detailsEndpoint), hasLength(2));
      await settleToasts(tester);
    });

    testWidgets('offers only the suppliers that quoted an item', (
      tester,
    ) async {
      await openRaisedPage(tester, FakeComparisonApi(), _details);
      await openTab(tester, 'Comparison');

      await tap(tester, find.byTooltip('Actions for Sand'));

      expect(find.text('Award to Acme Traders'), findsOneWidget);
      expect(find.text('Award to Zenith Supply'), findsNothing);
      expect(find.text('Remove Award'), findsNothing);
    });

    testWidgets('takes an award back once confirmed', (tester) async {
      final api = FakeComparisonApi()
        ..comparison = comparisonRecordJson(cementAward: comparisonAwardJson());
      await openRaisedPage(tester, api, _details);
      await openTab(tester, 'Comparison');

      await tap(tester, find.byTooltip('Actions for Cement'));
      // Not to the supplier who already has it.
      expect(find.text('Award to Acme Traders'), findsNothing);
      expect(find.text('Award to Zenith Supply'), findsOneWidget);
      await tap(tester, find.text('Remove Award'));
      expect(api.writes, isEmpty);
      await _confirm(tester, 'Remove Award');

      expect(api.writes.single.data, {
        'rfq_line_item_id': 1,
        'supplier_quotation_line_id': null,
        'award_notes': '',
      });
      await settleToasts(tester);
    });

    testWidgets('awards everything to one supplier', (tester) async {
      final api = FakeComparisonApi();
      await openRaisedPage(tester, api, _details);
      await openTab(tester, 'Comparison');

      await tapFabAction(tester, 'Award All Items');
      await _expectRefused(
        tester,
        api,
        'Award All',
        'Please select a supplier quotation',
      );
      await tap(tester, find.text('Select a supplier quotation'));
      await tap(tester, find.text('Acme Traders (PRJ-1-SQ-261212-1)').last);
      await _enter(tester, 'Award Notes', 'One delivery');
      await _submit(tester, 'Award All');

      final write = api.writes.single;
      expect(write.endpoint, ApiEndpoints.comparisonAwardAll(comparisonId));
      expect(write.data, {
        'supplier_quotation_id': quotationId,
        'award_notes': 'One delivery',
      });
      await settleToasts(tester);
    });

    testWidgets('says why the server would not award an item', (tester) async {
      final api = FakeComparisonApi()
        ..failures[ApiEndpoints.comparisonAwardLine(comparisonId)] =
            'Line awards can only be set on DRAFT comparisons.';
      await openRaisedPage(tester, api, _details);
      await openTab(tester, 'Comparison');

      await _lineAction(tester, 'Cement', 'Award to Zenith Supply');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Award'));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(
        find.text('Line awards can only be set on DRAFT comparisons.'),
        findsOneWidget,
      );
      await settleToasts(tester);
    });

    testWidgets('submits once confirmed, saying what is not awarded', (
      tester,
    ) async {
      final api = FakeComparisonApi();
      await openRaisedPage(tester, api, _details);

      await tapFabAction(tester, 'Submit Comparative Statement');
      expect(find.textContaining('2 items have no award yet'), findsOneWidget);
      expect(api.writes, isEmpty);
      await _confirm(tester, 'Submit');

      final write = api.writes.single;
      expect(write.method, 'POST');
      expect(write.endpoint, ApiEndpoints.comparisonSubmit(comparisonId));
      expect(api.callsTo(_detailsEndpoint), hasLength(2));
      await settleToasts(tester);
    });

    testWidgets('submits with nothing left to award', (tester) async {
      final api = FakeComparisonApi()
        ..comparison = comparisonRecordJson(
          cementAward: comparisonAwardJson(),
          sandAwarded: true,
        );
      await openRaisedPage(tester, api, _details);

      await tapFabAction(tester, 'Submit Comparative Statement');

      expect(find.textContaining('no award yet'), findsNothing);
      expect(
        find.textContaining('Submit PRJ-1-CS-261215-1 for approval?'),
        findsOneWidget,
      );
      await _confirm(tester, 'Submit');
      await settleToasts(tester);
    });

    testWidgets('says why the server would not submit it', (tester) async {
      final api = FakeComparisonApi()
        ..failures[ApiEndpoints.comparisonSubmit(comparisonId)] =
            'At least one line must be awarded before submitting the CS.';
      await openRaisedPage(tester, api, _details);

      await tapFabAction(tester, 'Submit Comparative Statement');
      await tester.tap(
        find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.text('Submit'),
            )
            .last,
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(
        find.text(
          'At least one line must be awarded before submitting the CS.',
        ),
        findsOneWidget,
      );
      await settleToasts(tester);
    });

    testWidgets('can be called off while it is a draft', (tester) async {
      final api = FakeComparisonApi();
      await openRaisedPage(tester, api, _details);

      await tapFabAction(tester, 'Cancel Comparative Statement');
      await _confirm(tester, 'Cancel Statement');

      expect(
        api.writes.single.endpoint,
        ApiEndpoints.comparisonCancel(comparisonId),
      );
      await settleToasts(tester);
    });

    testWidgets('waits on its signatories once submitted', (tester) async {
      final api = FakeComparisonApi()
        ..comparison = comparisonRecordJson(
          status: 'PENDING_APPROVAL',
          statusLabel: 'Pending Approval',
          cementAward: comparisonAwardJson(),
          sandAwarded: true,
        );
      await openRaisedPage(tester, api, _details);

      // Only what the server allows: the awards are fixed, and so is the send.
      expect(find.byTooltip('Submit Comparative Statement'), findsNothing);
      expect(find.byTooltip('Return To Draft'), findsNothing);
      await tap(tester, find.byTooltip('Open Actions'));
      expect(find.byTooltip('Cancel Comparative Statement'), findsOneWidget);
      await openTab(tester, 'Comparison');
      expect(find.byTooltip('Award All Items'), findsNothing);
      expect(find.byTooltip('Actions for Cement'), findsNothing);
    });

    testWidgets('is approved from the signatories', (tester) async {
      final api = FakeComparisonApi()
        ..comparison = comparisonRecordJson(
          status: 'PENDING_APPROVAL',
          statusLabel: 'Pending Approval',
          cementAward: comparisonAwardJson(),
          sandAwarded: true,
        );
      await openRaisedPage(tester, api, _details);

      await tap(tester, find.byTooltip('Signatories'));
      expect(find.text('Comparative Statement Signatories'), findsOneWidget);
      expect(find.textContaining('Karim Mia'), findsWidgets);
      await tap(tester, find.text('Approve'));
      await _confirm(tester, 'Approve');

      expect(api.writes.single.endpoint, ApiEndpoints.erpSignatoryApprove('5'));
      await settleToasts(tester);
    });

    testWidgets('can be returned to a draft once rejected', (tester) async {
      final api = FakeComparisonApi()
        ..comparison = comparisonRecordJson(
          status: 'REJECTED',
          statusLabel: 'Rejected',
        );
      await openRaisedPage(tester, api, _details);

      expect(find.text('Prices too high'), findsOneWidget);
      expect(find.byTooltip('Submit Comparative Statement'), findsNothing);
      await tapFabAction(tester, 'Return To Draft');
      await _confirm(tester, 'Return To Draft');

      expect(
        api.writes.single.endpoint,
        ApiEndpoints.comparisonRedraft(comparisonId),
      );
      await settleToasts(tester);
    });

    testWidgets('lists the purchase orders an approval made', (tester) async {
      final api = FakeComparisonApi()
        ..comparison = comparisonRecordJson(
          status: 'APPROVED',
          statusLabel: 'Approved',
          cementAward: comparisonAwardJson(),
          sandAwarded: true,
          orders: const [
            {'po': 'po-1', 'po_no': 'PO-0007'},
            {'po': 'po-2', 'po_no': 'PO-0008'},
          ],
        );
      await openRaisedPage(tester, api, _details);

      expect(find.text('Karim Mia'), findsOneWidget);
      expect(find.text('2'), findsWidgets);
      await tap(tester, find.text('View Purchase Orders'));

      expect(find.text('PO-0007'), findsOneWidget);
      expect(find.text('PO-0008'), findsOneWidget);
      // Done: only the record's history is left to do.
      expect(find.byType(ExpandableFab), findsNothing);

      await tap(tester, find.text('PO-0008'));

      expect(
        find.text(
          'opened ${AppRoutes.purchaseOrderDetails} '
          '(companyId: $ownCompanyId, id: po-2)',
        ),
        findsOneWidget,
      );
    });

    testWidgets('lists the purchase orders without opening them', (
      tester,
    ) async {
      final api = FakeComparisonApi()
        ..comparison = comparisonRecordJson(
          status: 'APPROVED',
          statusLabel: 'Approved',
          cementAward: comparisonAwardJson(),
          sandAwarded: true,
          orders: const [
            {'po': 'po-1', 'po_no': 'PO-0007'},
          ],
        );
      await openRaisedPage(
        tester,
        api,
        _details,
        denied: {'purchase-order:view'},
      );

      await tap(tester, find.text('View Purchase Orders'));
      await tap(tester, find.text('PO-0007'));

      expect(find.byIcon(Icons.chevron_right_rounded), findsNothing);
      expect(find.textContaining('opened'), findsNothing);
    });

    testWidgets('exports a PDF', (tester) async {
      final downloads = FakeDownloadManager();
      await openRaisedPage(
        tester,
        FakeComparisonApi(),
        _details,
        downloads: downloads,
      );

      await tap(tester, find.byTooltip('Export PDF'));

      expect(
        downloads.downloads.single.url,
        contains(
          'comparative-statement-export/pdf/?comparison_id=$comparisonId',
        ),
      );
      expect(downloads.downloads.single.fileName, endsWith('.pdf'));
      await settleToasts(tester);
    });

    testWidgets('says when the export fails', (tester) async {
      final downloads = FakeDownloadManager()..fails = true;
      await openRaisedPage(
        tester,
        FakeComparisonApi(),
        _details,
        downloads: downloads,
      );

      await tester.tap(find.byTooltip('Export PDF'));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(downloads.downloads, isEmpty);
      expect(find.textContaining('Export failed'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('shows its history', (tester) async {
      final api = FakeComparisonApi();
      await openRaisedPage(tester, api, _details);

      await tapFabAction(tester, 'Audit History');

      expect(
        api.callsTo(ApiEndpoints.comparisonHistoryById(comparisonId)),
        hasLength(1),
      );
    });

    testWidgets('leaves out what the user may not do', (tester) async {
      await openRaisedPage(
        tester,
        FakeComparisonApi(),
        _details,
        denied: {
          'comparative-statement:create',
          'comparative-statement:update',
          'comparative-statement:submit',
          'comparative-statement:cancel',
          'comparative-statement:export',
          'comparative-statement:audit-view',
          'comparative-statement:audit-view-model',
          'request-for-quotation:view',
          'requisition-list:view',
        },
      );

      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.byType(ExpandableFab), findsNothing);
      expect(find.byTooltip('Export PDF'), findsNothing);
      expect(find.text('Open RFQ'), findsNothing);
      expect(find.text('Open Requisition'), findsNothing);
      await openTab(tester, 'Comparison');
      expect(find.byTooltip('Award All Items'), findsNothing);
      expect(find.byTooltip('Actions for Cement'), findsNothing);
    });

    testWidgets('keeps out a user without permission', (tester) async {
      final api = FakeComparisonApi();
      await openRaisedPage(
        tester,
        api,
        _details,
        denied: {'comparative-statement:view'},
      );

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(api.callsTo(_detailsEndpoint), isEmpty);
    });

    testWidgets('offers a retry when it cannot load', (tester) async {
      final api = FakeComparisonApi()
        ..failures[_detailsEndpoint] = 'Comparative Statement not found.';
      await openRaisedPage(tester, api, _details);

      expect(find.text('Comparative Statement not found.'), findsOneWidget);
      api.failures.clear();
      await tap(tester, find.text('Retry'));

      expect(find.text('PRJ-1-CS-261215-1'), findsWidgets);
    });
  });
}
