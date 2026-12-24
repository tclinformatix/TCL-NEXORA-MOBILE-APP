import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/procurementManagement/purchase_order_details_screen.dart';
import 'package:nexora/screens/procurementManagement/purchase_order_screen.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/widgets/cards/standard_list_card.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:nexora/widgets/erp/erp_tabbed_form_sheet.dart';
import 'package:nexora/widgets/rich_text/rich_text_editor.dart';

import '../helpers/asset_setup_fixtures.dart' show ownCompanyId;
import '../helpers/comparative_statement_fixtures.dart'
    show comparisonRequisitionId;
import '../helpers/purchase_order_fixtures.dart';
import '../helpers/raised_requisition_fixtures.dart';
import '../helpers/requisition_fixtures.dart' show FakeDownloadManager;
import '../helpers/requisition_test_app.dart'
    show openTab, settleToasts, tap, tapFabAction;
import '../helpers/rfq_fixtures.dart';

const _list = PurchaseOrderScreen();
const _details = PurchaseOrderDetailsScreen(
  id: orderId,
  companyId: ownCompanyId,
);
final _detailsEndpoint = ApiEndpoints.purchaseOrderDetails(orderId);

String get _today => DateFormat('yyyy-MM-dd').format(DateTime.now());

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

/// The date picker opens on today, which is what OK takes.
Future<void> _pickToday(WidgetTester tester, String label) async {
  await tap(tester, _input(label));
  await tap(tester, find.text('OK'));
}

Future<void> _expectRefused(
  WidgetTester tester,
  FakePurchaseOrderApi api,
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

/// A form that asks before it saves: confirmed, it is the form that refuses.
Future<void> _expectRefusedOnSave(
  WidgetTester tester,
  FakePurchaseOrderApi api,
  String message,
) async {
  await tap(tester, find.widgetWithText(ElevatedButton, 'Save Changes'));
  await tester.tap(
    find
        .descendant(of: find.byType(AlertDialog), matching: find.text('Save'))
        .last,
  );
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(find.text(message), findsOneWidget);
  expect(api.writes, isEmpty);
  await settleToasts(tester);
}

Finder _detail(String text) => find.text(text, findRichText: true);

/// Opens a tab of a tabbed form. The tab bar scrolls, so a tab can be off the
/// screen: the form's controller is moved instead of tapping the label. A form
/// opened over a page with tabs of its own is the last tab bar there is.
Future<void> _tab(WidgetTester tester, String label) async {
  final bar = tester.widget<TabBar>(find.byType(TabBar).last);
  final index = bar.tabs.indexWhere(
    (tab) => find
        .descendant(of: find.byWidget(tab), matching: find.text(label))
        .evaluate()
        .isNotEmpty,
  );
  expect(index, isNonNegative, reason: 'the form has no "$label" tab');
  bar.controller!.animateTo(index);
  await tester.pumpAndSettle();
}

/// The labels of the tabs of the form on top.
List<String> _tabLabels(WidgetTester tester) {
  final bar = tester.widget<TabBar>(find.byType(TabBar).last);
  return [
    for (final tab in bar.tabs)
      tester
          .widget<Text>(
            find
                .descendant(of: find.byWidget(tab), matching: find.byType(Text))
                .first,
          )
          .data!,
  ];
}

/// The text area of the rich text editor of the terms.
Finder get _termsInput => find.descendant(
  of: find.byType(RichTextEditor),
  matching: find.byType(EditableText),
);

Future<void> _lineAction(
  WidgetTester tester,
  String item,
  String action,
) async {
  await tap(tester, find.byTooltip('Actions for $item'));
  await tap(tester, find.text(action));
}

/// A page taller than the form, so every field of a long sheet is built.
Future<FakePurchaseOrderApi> _open(
  WidgetTester tester,
  Widget home, {
  FakePurchaseOrderApi? api,
  Set<String> denied = const {},
  FakeDownloadManager? downloads,
  bool tall = false,
}) async {
  final fake = api ?? FakePurchaseOrderApi();
  await openRaisedPage(
    tester,
    fake,
    home,
    denied: denied,
    downloads: downloads,
  );
  if (tall) {
    tester.view.physicalSize = const Size(420, 9000);
    await tester.pumpAndSettle();
  }
  return fake;
}

Future<FakePurchaseOrderApi> _openForm(WidgetTester tester) async {
  final api = await _open(tester, _list, tall: true);
  await tapFabAction(tester, 'Create Purchase Order');
  return api;
}

Future<void> _chooseMode(WidgetTester tester, String label) async {
  await tap(tester, find.text('Select PO creation mode'));
  await tap(tester, find.text(label).last);
}

/// What a direct purchase needs, up to the items.
Future<void> _fillHeader(WidgetTester tester) async {
  await _tab(tester, 'Details');
  await tap(tester, find.text('Select a supplier'));
  await tap(tester, find.text('Acme Traders').last);
  await _pickToday(tester, 'Expected Delivery Date');
  await _enter(tester, 'Delivery Address', 'Site Office, Dhaka');
  await _tab(tester, 'Terms & Conditions');
  await tap(tester, find.text('Select a template'));
  await tap(tester, find.text('Standard supply terms').last);
}

Future<void> _fillDirectLine(WidgetTester tester) async {
  await _tab(tester, 'Line Items');
  await tap(tester, find.text('Select an item'));
  await tap(tester, find.text('Cement (SKU-1)').last);
  await tap(tester, find.text('Select a unit'));
  await tap(tester, find.text('Bag (bag)').last);
  await _enter(tester, 'Ordered Quantity', '2');
  await _enter(tester, 'Unit Price', '100');
}

void main() {
  group('Purchase order list', () {
    testWidgets('shows the orders made', (tester) async {
      final api = await _open(tester, _list);

      expect(find.text('PO-0007'), findsOneWidget);
      expect(find.text('PO-0008'), findsOneWidget);
      expect(find.text('PO-0009'), findsOneWidget);
      expect(find.text('Draft'), findsNWidgets(2));
      expect(find.text('Approved'), findsOneWidget);
      expect(find.text('Acme Traders'), findsNWidgets(2));
      // An order an employee paid for names who, not a supplier.
      expect(find.text('Paid by Salma Akter'), findsOneWidget);
      expect(_detail('Requisition: REQ-0042'), findsNWidgets(3));
      expect(_detail('RFQ: PRJ-1-RFQ-261210-1'), findsNWidgets(3));
      expect(_detail('Lines: 2'), findsNWidgets(3));
      expect(_detail('Grand Total: BDT 26,697'), findsNWidgets(3));
      expect(_detail('Expected Delivery: 30 Dec 2099'), findsNWidgets(3));
      expect(find.byType(StandardListCard), findsNWidgets(3));
      expect(
        api.callsTo(ApiEndpoints.purchaseOrderList).single.query['company_id'],
        ownCompanyId,
      );
    });

    testWidgets('says when an order has no supplier yet', (tester) async {
      await _open(
        tester,
        _list,
        api: FakePurchaseOrderApi()
          ..orders = [orderRowJson(supplier: null, status: 'PENDING_APPROVAL')],
      );

      expect(find.text('No supplier yet'), findsOneWidget);
    });

    testWidgets('searches on the server', (tester) async {
      final api = await _open(tester, _list);

      await tester.enterText(find.byType(EditableText).first, 'PO-0008');
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(
        api.callsTo(ApiEndpoints.purchaseOrderList).last.query['search'],
        'PO-0008',
      );
    });

    testWidgets('filters by what the server can filter', (tester) async {
      final api = await _open(tester, _list);

      await tap(tester, find.byTooltip('Filters'));
      await tap(tester, find.text('All Statuses'));
      await tap(tester, find.text('Pending Approval').last);
      await tap(tester, find.text('All Suppliers'));
      await tap(tester, find.text('Zenith Supply').last);
      await tap(tester, find.text('All RFQs'));
      await tap(tester, find.text('PRJ-1-RFQ-261210-1').last);
      await tap(tester, find.text('All Raised Requisitions'));
      await tap(tester, find.text('RFP-0001').last);
      await tap(tester, find.text('All Modes'));
      await tap(tester, find.text('Direct Purchase').last);

      final query = api.callsTo(ApiEndpoints.purchaseOrderList).last.query;
      expect(query['status'], 'PENDING_APPROVAL');
      expect(query['supplier'], zenithId);
      expect(query['rfq'], rfqId);
      expect(query['raised_for_po'], raisedRequisitionId);
      expect(query['po_creation_type'], 'direct');
    });

    testWidgets('opens an order with its company', (tester) async {
      await _open(tester, _list);

      await tap(tester, find.text('PO-0007'));

      expect(
        find.text(
          'opened ${AppRoutes.purchaseOrderDetails} '
          '(companyId: $ownCompanyId, id: $orderId)',
        ),
        findsOneWidget,
      );
    });

    testWidgets('shows an order\'s history', (tester) async {
      final api = await _open(tester, _list);

      await tap(tester, find.byTooltip('Actions for Acme Traders').first);
      await tap(tester, find.text('View History'));

      expect(
        api.callsTo(ApiEndpoints.purchaseOrderHistoryById(orderId)),
        hasLength(1),
      );
    });

    testWidgets('shows every order\'s history', (tester) async {
      final api = await _open(tester, _list);

      await tapFabAction(tester, 'View All History');

      expect(api.callsTo(ApiEndpoints.purchaseOrderHistory), isNotEmpty);
    });

    testWidgets('says when there is none', (tester) async {
      await _open(tester, _list, api: FakePurchaseOrderApi()..orders = []);

      expect(find.text('No purchase orders yet.'), findsOneWidget);
    });

    testWidgets('keeps out a user without permission', (tester) async {
      final api = await _open(tester, _list, denied: {'purchase-order:view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(api.callsTo(ApiEndpoints.purchaseOrderList), isEmpty);
    });

    testWidgets('leaves out what the user may not do', (tester) async {
      await _open(
        tester,
        _list,
        denied: {
          'purchase-order:create',
          'purchase-order:audit-view',
          'purchase-order:audit-view-model',
        },
      );

      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.byTooltip('Create Purchase Order'), findsNothing);
      expect(find.byTooltip('Actions for Acme Traders'), findsNothing);
    });
  });

  group('Create purchase order', () {
    testWidgets('waits for a creation mode', (tester) async {
      await _openForm(tester);

      expect(
        find.text('Choose a creation mode above to create your order'),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(ElevatedButton, 'Create Purchase Order'),
        findsNothing,
      );
    });

    testWidgets('offers the three modes', (tester) async {
      await _openForm(tester);

      await tap(tester, find.text('Select PO creation mode'));

      expect(find.text('Direct Purchase'), findsOneWidget);
      expect(find.text('From Requisition'), findsOneWidget);
      expect(find.text('From Raised PO'), findsOneWidget);
    });

    testWidgets('starts a direct purchase with an item to fill in', (
      tester,
    ) async {
      await _openForm(tester);
      await _chooseMode(tester, 'Direct Purchase');

      // The choice of who pays the shops, the supplier paying by default.
      expect(find.text('Who pays the shops?'), findsOneWidget);
      expect(find.text('Supplier on credit'), findsOneWidget);
      expect(find.text('Employee paid cash at local shops'), findsOneWidget);
      // Both currencies start as the taka, the rates at the usual ones.
      expect(find.text('Taka (BDT)'), findsNWidgets(2));
      expect(
        tester.widget<EditableText>(_input('Default VAT %')).controller.text,
        '15',
      );
      expect(
        tester.widget<EditableText>(_input('Default AIT %')).controller.text,
        '5',
      );
      // The items have a tab of their own.
      await _tab(tester, 'Line Items');
      expect(find.text('Item 1'), findsOneWidget);
      expect(find.text('Add Item'), findsOneWidget);
    });

    testWidgets('asks for what is missing, as the web does', (tester) async {
      final api = await _openForm(tester);
      await _chooseMode(tester, 'Direct Purchase');
      const create = 'Create Purchase Order';

      await _expectRefused(tester, api, create, 'Supplier is required.');
      await tap(tester, find.text('Select a supplier'));
      await tap(tester, find.text('Acme Traders').last);
      await _expectRefused(
        tester,
        api,
        create,
        'Expected Delivery Date is required.',
      );
      await _pickToday(tester, 'Expected Delivery Date');
      await _expectRefused(
        tester,
        api,
        create,
        'Delivery Address is required.',
      );
      await _enter(tester, 'Delivery Address', 'Site Office, Dhaka');
      await _expectRefused(
        tester,
        api,
        create,
        'Terms & Conditions Template is required.',
      );
      await tap(tester, find.text('Select a template'));
      await tap(tester, find.text('Standard supply terms').last);
      await _expectRefused(tester, api, create, 'Item is missing at row 1.');
      await tap(tester, find.text('Select an item'));
      await tap(tester, find.text('Cement (SKU-1)').last);
      await _expectRefused(tester, api, create, 'UOM is missing at row 1.');
      await tap(tester, find.text('Select a unit'));
      await tap(tester, find.text('Bag (bag)').last);
      await _expectRefused(
        tester,
        api,
        create,
        'Unit price cannot be negative at row 1.',
      );
    });

    testWidgets('checks the exchange rate, rates and recovery', (tester) async {
      final api = await _openForm(tester);
      await _chooseMode(tester, 'Direct Purchase');
      await _fillHeader(tester);
      await _fillDirectLine(tester);
      const create = 'Create Purchase Order';

      await _tab(tester, 'Details');
      await _enter(tester, 'Exchange Rate', '0');
      await _expectRefused(
        tester,
        api,
        create,
        'Exchange rate must be greater than 0.',
      );
      await _enter(tester, 'Exchange Rate', '1');
      await _enter(tester, 'Advance Recovery %', '120');
      await _expectRefused(
        tester,
        api,
        create,
        'Advance recovery percentage must be between 0 and 100.',
      );
    });

    testWidgets('refuses a discount above the line\'s gross amount', (
      tester,
    ) async {
      final api = await _openForm(tester);
      await _chooseMode(tester, 'Direct Purchase');
      await _fillHeader(tester);
      await _fillDirectLine(tester);

      await _enter(tester, 'Discount Amount', '500');

      await _expectRefused(
        tester,
        api,
        'Create Purchase Order',
        'Discount at row 1 (500) is larger than its gross amount (200).',
      );
    });

    testWidgets('previews what the order comes to', (tester) async {
      await _openForm(tester);
      await _chooseMode(tester, 'Direct Purchase');
      await _fillDirectLine(tester);

      // 2 × 100 = 200, VAT 15% = 30, AIT 5% = 10.
      expect(find.text('Line Total'), findsOneWidget);
      expect(find.text('220'), findsWidgets);
      expect(
        find.text('Gross 200 − discount 0 + VAT 30 − AIT 10'),
        findsOneWidget,
      );

      await _tab(tester, 'Adjustments');
      await tap(tester, find.text('Freight'));
      await _enter(tester, 'Amount', '50');

      expect(find.text('Lines total'), findsOneWidget);
      expect(find.text('+ 50'), findsOneWidget);
      // In the card and in the bar the form ends with.
      expect(find.text('BDT 270'), findsNWidgets(2));
    });

    testWidgets('creates a direct purchase and opens it', (tester) async {
      final api = await _openForm(tester);
      await _chooseMode(tester, 'Direct Purchase');
      await _fillHeader(tester);
      await _fillDirectLine(tester);
      await _tab(tester, 'Adjustments');
      await tap(tester, find.text('Freight'));
      await _enter(tester, 'Amount', '50');
      await _tab(tester, 'Details');
      await _enter(tester, 'Remarks', 'Urgent');
      await _submit(tester, 'Create Purchase Order');

      final write = api.writes.single;
      expect(write.method, 'POST');
      expect(write.endpoint, ApiEndpoints.purchaseOrderCreate);
      expect(write.data, {
        'company_id': ownCompanyId,
        'po_creation_type': 'direct',
        'raised_for_po_id': null,
        'requisition_id': null,
        'requisition_pk': null,
        'supplier_id': acmeId,
        'settlement_mode': 'SUPPLIER',
        'purchase_currency_id': 1,
        'exchange_currency_id': 1,
        'exchange_rate': '1.000',
        'default_value_added_tax_percentage': '15.000',
        'default_advance_income_tax_percentage': '5.000',
        'adjustments': [
          {
            'name': 'Freight',
            'direction': 'ADD',
            'amount': '50.000',
            'in_item_cost': true,
          },
        ],
        'expected_delivery_date': _today,
        'delivery_address': 'Site Office, Dhaka',
        'delivery_contact_person': null,
        'delivery_contact_person_contact_no': null,
        'terms_and_conditions_id': 5,
        // Left alone, the terms go back as the template wrote them.
        'terms_and_conditions_text': orderTermsHtml,
        'remarks': 'Urgent',
        'advance_recovery_percent': null,
        'line_items': [
          {
            'item_id': 'item-1',
            'order_unit_id': 'uom-1',
            'ordered_quantity': '2.000',
            'unit_price': '100.000',
            'description': null,
            'value_added_tax_percentage': '15.000',
            'advance_income_tax_percentage': '5.000',
            'discount_amount': '0.000',
          },
        ],
      });
      // It is opened, with the company it was made for.
      expect(
        find.text(
          'opened ${AppRoutes.purchaseOrderDetails} '
          '(companyId: $ownCompanyId, id: $orderId)',
        ),
        findsOneWidget,
      );
      await settleToasts(tester);
    });

    testWidgets('sends edited terms as paragraphs', (tester) async {
      final api = await _openForm(tester);
      await _chooseMode(tester, 'Direct Purchase');
      await _fillHeader(tester);
      await _fillDirectLine(tester);

      await _tab(tester, 'Terms & Conditions');
      await tester.enterText(_termsInput, 'Net 15\nNo returns & no refunds');
      await tester.pumpAndSettle();
      await _submit(tester, 'Create Purchase Order');

      expect(
        api.writes.single.data!['terms_and_conditions_text'],
        '<p>Net 15</p><p>No returns &amp; no refunds</p>',
      );
      await settleToasts(tester);
    });

    testWidgets('adds and removes items of a direct purchase', (tester) async {
      await _openForm(tester);
      await _chooseMode(tester, 'Direct Purchase');
      await _tab(tester, 'Line Items');

      await tap(tester, find.text('Add Item'));
      expect(find.text('Item 2'), findsOneWidget);
      await tap(tester, find.byTooltip('Remove Item').last);

      expect(find.text('Item 2'), findsNothing);
      // The last one cannot be taken away.
      expect(find.byTooltip('Remove Item'), findsNothing);
    });

    testWidgets('checks the charges and deductions', (tester) async {
      final api = await _openForm(tester);
      await _chooseMode(tester, 'Direct Purchase');
      await _fillHeader(tester);
      await _fillDirectLine(tester);

      await _tab(tester, 'Adjustments');
      await tap(tester, find.text('Custom'));
      await _expectRefused(
        tester,
        api,
        'Create Purchase Order',
        'Adjustment 1: name is required.',
      );
      await tap(tester, find.byTooltip('Remove Adjustment'));
      await tap(tester, find.text('Rebate'));
      await _enter(tester, 'Amount', '5000');
      await _expectRefused(
        tester,
        api,
        'Create Purchase Order',
        'Deductions exceed the lines total — the grand total cannot be '
            'negative.',
      );
    });

    testWidgets('can mark a charge as outside the item cost', (tester) async {
      final api = await _openForm(tester);
      await _chooseMode(tester, 'Direct Purchase');
      await _fillHeader(tester);
      await _fillDirectLine(tester);
      await _tab(tester, 'Adjustments');
      await tap(tester, find.text('Handling'));
      await _enter(tester, 'Amount', '25');

      expect(find.text('In item cost'), findsOneWidget);
      await tap(tester, find.text('In item cost'));
      expect(find.text('Not in item cost'), findsOneWidget);
      await tap(tester, find.text('− Deduct'));
      await _submit(tester, 'Create Purchase Order');

      expect(api.writes.single.data!['adjustments'], [
        {
          'name': 'Handling',
          'direction': 'DEDUCT',
          'amount': '25.000',
          'in_item_cost': false,
        },
      ]);
      await settleToasts(tester);
    });

    testWidgets('orders what is left of a requisition', (tester) async {
      final api = await _openForm(tester);
      await _chooseMode(tester, 'From Requisition');

      await _tab(tester, 'Line Items');
      expect(find.text('Choose the source to load its items.'), findsOneWidget);
      await _expectRefused(
        tester,
        api,
        'Create Purchase Order',
        'Requisition No is required.',
      );
      await tap(tester, find.text('Search requisitions...'));
      await tap(tester, find.text('REQ-0042').last);
      await _tab(tester, 'Line Items');

      final asked = api.callsTo(ApiEndpoints.purchaseOrderUtils).last;
      expect(asked.query['requisition_lines'], 'true');
      expect(asked.query['po_creation_type'], 'from_requisition');
      expect(asked.query['requisition_pk'], comparisonRequisitionId);
      expect(find.text('Cement (SKU-1)'), findsOneWidget);
      expect(find.text('Sand (SKU-2)'), findsOneWidget);
      // Each starts at what is left to order.
      expect(
        tester
            .widgetList<EditableText>(_input('Ordered Quantity'))
            .map((e) => e.controller.text),
        ['50', '10.5'],
      );
    });

    testWidgets('takes only the items ticked, tagged with their source', (
      tester,
    ) async {
      final api = await _openForm(tester);
      await _chooseMode(tester, 'From Requisition');
      await tap(tester, find.text('Search requisitions...'));
      await tap(tester, find.text('REQ-0042').last);
      await _fillHeader(tester);

      await _tab(tester, 'Line Items');
      await tap(tester, find.text('Sand (SKU-2)'));
      await _enter(tester, 'Unit Price', '120');
      await _submit(tester, 'Create Purchase Order');

      final data = api.writes.single.data!;
      expect(data['po_creation_type'], 'from_requisition');
      expect(data['requisition_id'], comparisonRequisitionId);
      expect(data['requisition_pk'], comparisonRequisitionId);
      expect(data['raised_for_po_id'], isNull);
      final lines = data['line_items'] as List;
      expect(lines, hasLength(1));
      expect(lines.single['item_id'], 'item-1');
      expect(lines.single['tagged_requisition_line_id'], 'line-1');
      expect(lines.single['ordered_quantity'], '50.000');
      await settleToasts(tester);
    });

    testWidgets('sends a raise\'s id as the number it is', (tester) async {
      final api = await _openForm(tester);
      await _chooseMode(tester, 'From Raised PO');
      await tap(tester, find.text('Search raised requisitions...'));
      await tap(tester, find.text('RFP-0001 · REQ-0042').last);
      await _fillHeader(tester);
      await _tab(tester, 'Line Items');
      await tap(tester, find.text('Sand (SKU-2)'));
      await tap(tester, find.text('Cement (SKU-1)'));
      await _expectRefused(
        tester,
        api,
        'Create Purchase Order',
        'Please add or select at least one line item.',
      );
    });

    testWidgets('says when a source has nothing left to order', (tester) async {
      final api = FakePurchaseOrderApi()..sourceLines = [];
      await _open(tester, _list, api: api, tall: true);
      await tapFabAction(tester, 'Create Purchase Order');
      await _chooseMode(tester, 'From Requisition');

      await tap(tester, find.text('Search requisitions...'));
      await tap(tester, find.text('REQ-0042').last);
      await _tab(tester, 'Line Items');

      expect(find.text('Nothing is left to order from it.'), findsOneWidget);
    });

    testWidgets('says when the lines cannot be loaded', (tester) async {
      final api = await _openForm(tester);
      await _chooseMode(tester, 'From Requisition');
      await tap(tester, find.text('Search requisitions...'));
      api.failures[ApiEndpoints.purchaseOrderUtils] = 'Requisition not found.';

      await tester.tap(find.text('REQ-0042').last);
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(find.text('Requisition not found.'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('applies the default rates to every line', (tester) async {
      await _openForm(tester);
      await _chooseMode(tester, 'Direct Purchase');
      await _tab(tester, 'Line Items');
      await tap(tester, find.text('Add Item'));
      await _tab(tester, 'Details');

      // A line still on the old default follows it; "Apply to all lines" is
      // for the lines that were changed by hand.
      await _enter(tester, 'Default VAT %', '7');
      await _enter(tester, 'Default AIT %', '3');
      await _tab(tester, 'Line Items');

      expect(
        tester
            .widgetList<EditableText>(_input('VAT %'))
            .map((e) => e.controller.text),
        ['7', '7'],
      );
      expect(
        tester
            .widgetList<EditableText>(_input('AIT %'))
            .map((e) => e.controller.text),
        ['3', '3'],
      );
      await settleToasts(tester);
    });

    testWidgets('says why the server would not make it', (tester) async {
      final api = await _openForm(tester);
      api.failures[ApiEndpoints.purchaseOrderCreate] =
          'Supplier is required for supplier-settled orders.';
      await _chooseMode(tester, 'Direct Purchase');
      await _fillHeader(tester);
      await _fillDirectLine(tester);
      await tester.tap(
        find.widgetWithText(ElevatedButton, 'Create Purchase Order'),
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(
        find.text('Supplier is required for supplier-settled orders.'),
        findsOneWidget,
      );
      // The form stays, with what was typed.
      expect(
        find.widgetWithText(ElevatedButton, 'Create Purchase Order'),
        findsOneWidget,
      );
      await settleToasts(tester);
    });

    testWidgets('changing the mode starts the items again', (tester) async {
      await _openForm(tester);
      await _chooseMode(tester, 'Direct Purchase');
      await _tab(tester, 'Line Items');
      await tap(tester, find.text('Add Item'));
      await _tab(tester, 'Details');

      await tap(tester, find.text('Direct Purchase').first);
      await tap(tester, find.text('From Requisition').last);
      await _tab(tester, 'Line Items');

      expect(find.text('Item 1'), findsNothing);
      expect(find.text('Choose the source to load its items.'), findsOneWidget);
    });
  });

  group('Create purchase order, tab by tab', () {
    Future<FakePurchaseOrderApi> openEmployeeForm(WidgetTester tester) async {
      final api = await _openForm(tester);
      await _chooseMode(tester, 'Direct Purchase');
      await tap(tester, find.text('Employee paid cash at local shops'));
      return api;
    }

    /// The buyer, the shop's bill and the rest of what the web asks for.
    Future<void> fillEmployeeOrder(WidgetTester tester) async {
      await _tab(tester, 'Details');
      await tap(tester, find.text('Select the buyer...'));
      await tap(tester, find.text('Salma Akter (103)').last);
      await _pickToday(tester, 'Expected Delivery Date');
      await _enter(tester, 'Delivery Address', 'Site Office, Dhaka');
      await _tab(tester, 'Terms & Conditions');
      await tap(tester, find.text('Select a template'));
      await tap(tester, find.text('Standard supply terms').last);
      await _tab(tester, 'Shop Bills');
      await tap(tester, find.text('Select or add a shop...'));
      await tap(tester, find.text('Acme Traders').last);
      await _enter(tester, 'Challan No', '114');
      await _pickToday(tester, 'Date');
      await _fillDirectLine(tester);
    }

    testWidgets('opens at full height, with its tabs, before a mode', (
      tester,
    ) async {
      await _openForm(tester);

      expect(_tabLabels(tester), [
        'Details',
        'Terms & Conditions',
        'Line Items',
        'Adjustments',
        'Summary',
      ]);
      final sheet = tester.getSize(find.byType(ErpTabbedFormSheet));
      expect(sheet.height, greaterThan(tester.view.physicalSize.height * 0.8));
    });

    testWidgets('has a button for how the total is built', (tester) async {
      await _openForm(tester);
      await _chooseMode(tester, 'Direct Purchase');

      await tap(tester, find.byTooltip('How the total is built'));

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.textContaining('Gross'), findsWidgets);
      await tap(tester, find.text('Close'));
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('asks who pays the shops, the supplier by default', (
      tester,
    ) async {
      await _openForm(tester);
      await _chooseMode(tester, 'Direct Purchase');

      expect(find.text('Select a supplier'), findsOneWidget);
      expect(find.text('Select the buyer...'), findsNothing);
      expect(_tabLabels(tester), isNot(contains('Shop Bills')));
      // Only a direct purchase has shops.
      await tap(tester, find.text('Direct Purchase').first);
      await tap(tester, find.text('From Requisition').last);
      expect(find.text('Who pays the shops?'), findsNothing);
    });

    testWidgets('an employee who paid cash is the buyer, not a supplier', (
      tester,
    ) async {
      await openEmployeeForm(tester);

      expect(find.text('Select a supplier'), findsNothing);
      expect(find.text('Select the buyer...'), findsOneWidget);
      expect(_tabLabels(tester), contains('Shop Bills'));
      // Nothing is withheld from a cash memo, nor recovered from an advance.
      expect(
        tester.widget<EditableText>(_input('Default AIT %')).controller.text,
        '0',
      );
      expect(find.text('Nothing is withheld from a cash memo'), findsOneWidget);
      expect(find.text('Advance Recovery %'), findsNothing);
    });

    testWidgets('going back to a supplier takes the shop bills away', (
      tester,
    ) async {
      await openEmployeeForm(tester);

      await tap(tester, find.text('Supplier on credit'));

      expect(_tabLabels(tester), isNot(contains('Shop Bills')));
      expect(find.text('Select a supplier'), findsOneWidget);
      expect(find.text('Select the buyer...'), findsNothing);
    });

    testWidgets('asks for the buyer, the bills and what was bought on them', (
      tester,
    ) async {
      final api = await openEmployeeForm(tester);
      const create = 'Create Purchase Order';

      await _expectRefused(
        tester,
        api,
        create,
        'Choose who paid for this purchase.',
      );
      await tap(tester, find.text('Select the buyer...'));
      await tap(tester, find.text('Salma Akter (103)').last);
      await _expectRefused(
        tester,
        api,
        create,
        'Shop bill 1: choose the shop it came from.',
      );
      await tap(tester, find.text('Select or add a shop...'));
      await tap(tester, find.text('Acme Traders').last);
      await _expectRefused(
        tester,
        api,
        create,
        'Shop bill 1: enter its challan or invoice number.',
      );
    });

    testWidgets('refuses the same bill of a shop twice', (tester) async {
      final api = await openEmployeeForm(tester);
      await _tab(tester, 'Details');
      await tap(tester, find.text('Select the buyer...'));
      await tap(tester, find.text('Salma Akter (103)').last);
      await _tab(tester, 'Shop Bills');
      await tap(tester, find.text('Select or add a shop...'));
      await tap(tester, find.text('Acme Traders').last);
      await _enter(tester, 'Challan No', '114');
      await tap(tester, find.text('Add another shop'));
      await tap(tester, find.text('Select or add a shop...'));
      await tap(tester, find.text('Acme Traders').last);
      await tester.enterText(_input('Challan No').last, '114');
      await tester.pumpAndSettle();

      await _expectRefused(
        tester,
        api,
        'Create Purchase Order',
        'Shop bill 2: Acme Traders — 114 is already shop bill 1.',
      );
    });

    testWidgets('sends a cash purchase with its shop bills', (tester) async {
      final api = await openEmployeeForm(tester);
      await fillEmployeeOrder(tester);
      await _submit(tester, 'Create Purchase Order');

      final data = api.writes.single.data!;
      expect(data['settlement_mode'], 'EMPLOYEE');
      expect(data['settlement_employee_id'], '103');
      expect(data['supplier_id'], isNull);
      expect(data['advance_recovery_percent'], isNull);
      final bills = data['shop_bills'] as List;
      expect(bills, hasLength(1));
      expect(bills.single['supplier_id'], acmeId);
      expect(bills.single['challan_no'], '114');
      expect(bills.single['challan_date'], _today);
      final line = (data['line_items'] as List).single as Map;
      // The item is on that bill, with nothing withheld.
      expect(line['shop_bill_ref'], bills.single['ref']);
      expect(line['advance_income_tax_percentage'], '0.000');
      await settleToasts(tester);
    });

    testWidgets('adds a shop that is not listed and picks it', (tester) async {
      final api = await openEmployeeForm(tester);
      await _tab(tester, 'Shop Bills');

      await tap(tester, find.text('Shop not listed? Add it'));
      await tester.enterText(
        find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.byType(EditableText),
            )
            .first,
        'Nur Cement Depot',
      );
      await tester.pumpAndSettle();
      await tap(tester, find.text('Add Shop'));

      final write = api.writes.single;
      expect(write.endpoint, ApiEndpoints.vendorQuickCreateLocalShop);
      expect(write.data!['vendor_name'], 'Nur Cement Depot');
      expect(find.text('Nur Cement Depot'), findsWidgets);
      await settleToasts(tester);
    });

    testWidgets('shows the money per bill and what the buyer is owed', (
      tester,
    ) async {
      await openEmployeeForm(tester);
      await _tab(tester, 'Details');
      await tap(tester, find.text('Select the buyer...'));
      await tap(tester, find.text('Salma Akter (103)').last);
      await _tab(tester, 'Shop Bills');
      await tap(tester, find.text('Select or add a shop...'));
      await tap(tester, find.text('Acme Traders').last);
      await _fillDirectLine(tester);

      // 2 × 100 = 200 and VAT 15% = 30, with nothing withheld.
      await _tab(tester, 'Shop Bills');
      expect(find.text('1 item'), findsOneWidget);
      expect(find.text('BDT 230'), findsWidgets);
      await _tab(tester, 'Summary');
      expect(find.textContaining('Settle with'), findsWidgets);
    });

    testWidgets('keeps the formatting typed into the terms', (tester) async {
      final api = await _openForm(tester);
      await _chooseMode(tester, 'Direct Purchase');
      await _fillHeader(tester);
      await _fillDirectLine(tester);
      await _tab(tester, 'Terms & Conditions');

      await tester.enterText(_termsInput, 'Net 15');
      await tester.pumpAndSettle();
      tester.widget<EditableText>(_termsInput).controller.selection =
          const TextSelection(baseOffset: 0, extentOffset: 6);
      await tap(tester, find.byTooltip('Bold'));
      await tap(tester, find.byTooltip('Underline'));
      await _submit(tester, 'Create Purchase Order');

      expect(
        api.writes.single.data!['terms_and_conditions_text'],
        '<p><strong><u>Net 15</u></strong></p>',
      );
      await settleToasts(tester);
    });

    testWidgets('leaves the terms as written when they are not touched', (
      tester,
    ) async {
      final api = await _openForm(tester);
      await _chooseMode(tester, 'Direct Purchase');
      await _fillHeader(tester);
      await _fillDirectLine(tester);
      await _tab(tester, 'Terms & Conditions');

      expect(find.byType(RichTextEditor), findsOneWidget);
      await _submit(tester, 'Create Purchase Order');

      expect(
        api.writes.single.data!['terms_and_conditions_text'],
        orderTermsHtml,
      );
      await settleToasts(tester);
    });

    testWidgets('takes you to the tab with what is wrong', (tester) async {
      final api = await _openForm(tester);
      await _chooseMode(tester, 'Direct Purchase');
      await _fillDirectLine(tester);
      await _tab(tester, 'Adjustments');

      await _expectRefused(
        tester,
        api,
        'Create Purchase Order',
        'Supplier is required.',
      );
      // Back on the details, where the supplier is chosen.
      expect(find.text('Select a supplier').hitTestable(), findsOneWidget);
    });

    testWidgets('counts the items and adjustments on their tabs', (
      tester,
    ) async {
      await _openForm(tester);
      await _chooseMode(tester, 'Direct Purchase');
      await _tab(tester, 'Line Items');
      await tap(tester, find.text('Add Item'));
      await _tab(tester, 'Adjustments');
      await tap(tester, find.text('Freight'));

      final texts = tester
          .widgetList<Text>(
            find.descendant(
              of: find.byType(TabBar).last,
              matching: find.byType(Text),
            ),
          )
          .map((t) => t.data)
          .toList();
      expect(
        texts,
        containsAllInOrder(['Line Items', '2', 'Adjustments', '1']),
      );
    });

    testWidgets('shows the totals as the web builds them', (tester) async {
      await _openForm(tester);
      await _chooseMode(tester, 'Direct Purchase');
      await _fillHeader(tester);
      await _fillDirectLine(tester);
      await _tab(tester, 'Adjustments');
      await tap(tester, find.text('Freight'));
      await _enter(tester, 'Amount', '50');

      await _tab(tester, 'Summary');

      expect(find.text('Gross amount'), findsOneWidget);
      expect(find.text('Line discounts'), findsOneWidget);
      expect(find.text('Taxable value'), findsOneWidget);
      expect(find.textContaining('VAT on lines'), findsOneWidget);
      expect(find.text('Subtotal after VAT'), findsOneWidget);
      expect(find.textContaining('AIT withheld'), findsOneWidget);
      expect(find.text('Lines total'), findsOneWidget);
      // Each adjustment is a row of its own.
      expect(find.text('Freight'), findsWidgets);
      expect(find.text('Net payable'), findsWidgets);
      expect(find.text('BDT 270'), findsWidgets);
    });
  });

  group('Purchase order page', () {
    testWidgets('has an overview and the line items', (tester) async {
      await _open(tester, _details);

      expect(find.text('PO-0007'), findsWidgets);
      expect(find.text('Draft'), findsOneWidget);
      expect(find.text('From Requisition'), findsOneWidget);
      expect(find.text('Acme Traders (SUP-1)'), findsOneWidget);
      expect(find.text('REQ-0042'), findsOneWidget);
      expect(find.text('PRJ-1-RFQ-261210-1'), findsOneWidget);
      expect(find.text('BDT → BDT @ 1'), findsOneWidget);
      expect(find.text('30 Dec 2099'), findsOneWidget);
      expect(find.text('Site Office, Dhaka'), findsOneWidget);
      expect(find.text('01711234567'), findsOneWidget);
      expect(find.text('5%'), findsOneWidget);
      expect(find.text('2%'), findsOneWidget);
      expect(find.text('As much as available'), findsOneWidget);
      expect(find.text('Deliver in the morning'), findsOneWidget);
      expect(find.text('Standard supply terms'), findsOneWidget);
      expect(find.text('Modified from template'), findsNothing);
      expect(find.text('Fulfilment'), findsNothing);
      expect(find.text('Cement'), findsNothing);
    });

    testWidgets('has a tab for each of its stories', (tester) async {
      await _open(tester, _details);

      final bar = tester.widget<TabBar>(find.byType(TabBar));
      expect(bar.tabs, hasLength(4));
      for (final title in [
        'Overview',
        'Line Items',
        'Financial Summary',
        'Analytics',
      ]) {
        expect(
          find.descendant(of: find.byType(TabBar), matching: find.text(title)),
          findsOneWidget,
        );
      }
      // What moved to its own tab is not on the overview any more.
      expect(find.text('Financial Summary'), findsOneWidget);
      expect(find.text('Where the money goes'), findsNothing);
    });

    testWidgets('adds up the money in its own tab', (tester) async {
      await _open(tester, _details);
      await openTab(tester, 'Financial Summary');

      // The headline figures: net payable, subtotal after VAT, VAT and AIT
      // with the rates they work out to.
      expect(find.text('Net payable'), findsWidgets);
      expect(find.text('26,897'), findsWidgets);
      expect(find.text('27,345'), findsOneWidget);
      expect(find.text('1,295'), findsWidgets);
      expect(find.text('518'), findsWidgets);
      expect(find.text('effective 4.99%'), findsOneWidget);
      expect(find.text('effective 2%'), findsOneWidget);
      // Where the money goes, the rates on the lines, how the total is built.
      expect(find.text('Where the money goes'), findsOneWidget);
      expect(find.text('Payable to supplier'), findsOneWidget);
      expect(find.text('Rates used on lines'), findsOneWidget);
      expect(find.text('All 2 lines match the default.'), findsNWidgets(2));
      await tester.scrollUntilVisible(
        find.text('How the total is built'),
        300,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Freight'), findsWidgets);
      expect(find.text('+ BDT 200 · in item cost'), findsNothing);
    });

    testWidgets('warns when the saved totals do not match the lines', (
      tester,
    ) async {
      await _open(tester, _details);
      await openTab(tester, 'Financial Summary');

      // The fixture's lines add up to a little more than the order says.
      expect(
        find.textContaining('The saved totals do not match the line items'),
        findsOneWidget,
      );
    });

    testWidgets('explains how totals work from its tabs', (tester) async {
      await _open(tester, _details);
      await openTab(tester, 'Financial Summary');

      await tap(tester, find.byTooltip('How Totals Work'));

      expect(find.text('How the total is built'), findsWidgets);
      expect(find.textContaining('Gross'), findsWidgets);
      await tap(tester, find.text('Close'));
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('shows the items ordered', (tester) async {
      await _open(tester, _details);
      await openTab(tester, 'Line Items');

      expect(find.text('Cement'), findsOneWidget);
      expect(find.text('Sand'), findsOneWidget);
      expect(find.text('#1'), findsOneWidget);
      expect(_detail('Quantity: 50 bag'), findsOneWidget);
      expect(_detail('Quantity: 10.5 bag'), findsOneWidget);
      expect(_detail('Unit Price: 500'), findsOneWidget);
      expect(_detail('Subtotal: 25,000'), findsOneWidget);
      expect(_detail('VAT: 1,245 (5%)'), findsOneWidget);
      expect(_detail('AIT: 498 (2%)'), findsOneWidget);
      expect(_detail('Discount: 100'), findsOneWidget);
      expect(_detail('Total: 25,647'), findsOneWidget);
      expect(_detail('Stock Cost: 25,847'), findsOneWidget);
      expect(_detail('Description: Grade 43'), findsNWidgets(2));
      expect(find.textContaining('Received'), findsNothing);
      expect(find.textContaining('Not On This Order'), findsNothing);
    });

    testWidgets('lists what the requisition has that the order lacks', (
      tester,
    ) async {
      await _open(
        tester,
        _details,
        api: FakePurchaseOrderApi()
          ..order = orderRecordJson(excluded: [orderSourceLineJson()]),
      );
      await openTab(tester, 'Line Items');

      expect(find.text('Not On This Order (1)'), findsOneWidget);
      expect(find.text('Gravel (SKU-3)'), findsOneWidget);
      expect(find.text('Requested 20 bag · ordered 5'), findsOneWidget);
    });

    testWidgets('shows the terms and conditions as text', (tester) async {
      await _open(tester, _details);

      await tap(tester, find.text('View Terms & Conditions'));

      expect(find.textContaining('Pay within 30 days.'), findsOneWidget);
      expect(find.textContaining('Goods at site'), findsOneWidget);
      expect(find.textContaining('Prices fixed'), findsOneWidget);
      // The list is shown as one: a bullet for each item.
      expect(find.text('•'), findsNWidgets(2));
      expect(find.text('Modified from template'), findsNothing);
    });

    testWidgets('says when the terms differ from the template', (tester) async {
      await _open(
        tester,
        _details,
        api: FakePurchaseOrderApi()
          ..order = orderRecordJson(terms: '<p>Net 15</p>'),
      );

      expect(find.text('Modified from template'), findsOneWidget);
      await tap(tester, find.text('View Terms & Conditions'));
      expect(find.textContaining('Net 15'), findsOneWidget);
      expect(find.text('Modified from template'), findsNWidgets(2));
    });

    testWidgets('shows who paid for an order and no supplier', (tester) async {
      await _open(
        tester,
        _details,
        api: FakePurchaseOrderApi()
          ..order = {
            ...orderRecordJson(supplier: null),
            'settlement_mode': 'EMPLOYEE',
            'settlement_employee_name': 'Salma Akter',
          },
      );

      expect(find.text('Paid By'), findsOneWidget);
      expect(find.text('Salma Akter'), findsWidgets);
      expect(find.text('Supplier'), findsNothing);
    });

    testWidgets('shows how much has arrived and been billed', (tester) async {
      await _open(
        tester,
        _details,
        api: FakePurchaseOrderApi()
          ..order = orderRecordJson(
            status: 'APPROVED',
            statusLabel: 'Approved',
            received: true,
          ),
      );

      // The overview leaves it to the analytics tab.
      expect(find.text('Fulfilment'), findsNothing);
      await openTab(tester, 'Analytics');
      expect(find.text('Fulfilment'), findsOneWidget);
      expect(find.text('20 of 60.5'), findsOneWidget);
      expect(find.text('0 of 60.5'), findsOneWidget);
      await openTab(tester, 'Line Items');
      expect(_detail('Received: 20 bag'), findsOneWidget);
      expect(_detail('Billed: 0 bag'), findsNWidgets(2));
    });

    testWidgets('shows its audit history', (tester) async {
      final api = await _open(tester, _details);

      await tapFabAction(tester, 'Audit History');

      expect(
        api.callsTo(ApiEndpoints.purchaseOrderHistoryById(orderId)),
        hasLength(1),
      );
    });

    testWidgets('shows its status log', (tester) async {
      final api = await _open(tester, _details);

      await tapFabAction(tester, 'Status History');

      expect(
        api.callsTo(ApiEndpoints.purchaseOrderStatusHistory(orderId)),
        hasLength(1),
      );
      expect(find.text('PO-0007 · Draft'), findsOneWidget);
      expect(find.text('Created'), findsOneWidget);
      expect(find.textContaining('Purchase order created'), findsOneWidget);
      expect(find.textContaining('Rahim Uddin'), findsWidgets);
    });

    testWidgets('says when its status log is empty', (tester) async {
      final api = FakePurchaseOrderApi();
      api.statusLog = {...api.statusLog, 'transaction_log': const <Object>[]};
      await _open(tester, _details, api: api);

      await tapFabAction(tester, 'Status History');

      expect(
        find.text('No status transition transactions logged.'),
        findsOneWidget,
      );
    });

    testWidgets('says when its status log cannot be loaded', (tester) async {
      final api = FakePurchaseOrderApi()
        ..failures[ApiEndpoints.purchaseOrderStatusHistory(orderId)] =
            'No such order.';
      await _open(tester, _details, api: api);

      await tapFabAction(tester, 'Status History');

      expect(find.text('No such order.'), findsOneWidget);
      api.failures.clear();
      await tap(tester, find.text('Retry'));
      expect(find.text('Created'), findsOneWidget);
    });

    testWidgets('submits once confirmed', (tester) async {
      final api = await _open(tester, _details);

      await tapFabAction(tester, 'Submit Purchase Order');
      expect(find.text('Submit PO-0007 for approval?'), findsOneWidget);
      expect(api.writes, isEmpty);
      await _confirm(tester, 'Submit');

      final write = api.writes.single;
      expect(write.method, 'POST');
      expect(write.endpoint, ApiEndpoints.purchaseOrderSubmit(orderId));
      expect(api.callsTo(_detailsEndpoint), hasLength(2));
      await settleToasts(tester);
    });

    testWidgets('says why the server would not submit it', (tester) async {
      final api = FakePurchaseOrderApi()
        ..failures[ApiEndpoints.purchaseOrderSubmit(orderId)] =
            'Requisition quantity exceeded.';
      await _open(tester, _details, api: api);

      await tapFabAction(tester, 'Submit Purchase Order');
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

      expect(find.text('Requisition quantity exceeded.'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('cannot be submitted without a supplier', (tester) async {
      await _open(
        tester,
        _details,
        api: FakePurchaseOrderApi()..order = orderRecordJson(supplier: null),
      );

      await tap(tester, find.byTooltip('Open Actions'));
      expect(find.byTooltip('Submit Purchase Order'), findsNothing);
    });

    testWidgets('can be called off', (tester) async {
      final api = await _open(tester, _details);

      await tapFabAction(tester, 'Cancel Purchase Order');
      await _confirm(tester, 'Cancel Order');

      expect(
        api.writes.single.endpoint,
        ApiEndpoints.purchaseOrderCancel(orderId),
      );
      await settleToasts(tester);
    });

    testWidgets('can be resubmitted once rejected', (tester) async {
      final api = FakePurchaseOrderApi()
        ..order = orderRecordJson(status: 'REJECTED', statusLabel: 'Rejected');
      await _open(tester, _details, api: api);

      expect(find.byTooltip('Submit Purchase Order'), findsNothing);
      await tapFabAction(tester, 'Resubmit Purchase Order');
      expect(find.text('Resubmit PO-0007 for approval?'), findsOneWidget);
      await _confirm(tester, 'Resubmit');

      expect(
        api.writes.single.endpoint,
        ApiEndpoints.purchaseOrderSubmit(orderId),
      );
      await settleToasts(tester);
    });

    testWidgets('waits on its signatories once submitted', (tester) async {
      await _open(
        tester,
        _details,
        api: FakePurchaseOrderApi()
          ..order = orderRecordJson(
            status: 'PENDING_APPROVAL',
            statusLabel: 'Pending Approval',
          ),
      );

      await tap(tester, find.byTooltip('Open Actions'));
      expect(find.byTooltip('Submit Purchase Order'), findsNothing);
      expect(find.byTooltip('Edit Purchase Order'), findsNothing);
      expect(find.byTooltip('Cancel Purchase Order'), findsOneWidget);
      await openTab(tester, 'Line Items');
      // Only the history is left of a line's menu.
      await tap(tester, find.byTooltip('Actions for Cement'));
      expect(find.text('View History'), findsOneWidget);
      expect(find.text('Edit'), findsNothing);
      expect(find.text('Delete'), findsNothing);
      expect(find.byTooltip('Add Line Item'), findsNothing);
    });

    testWidgets('is approved from the signatories', (tester) async {
      final api = FakePurchaseOrderApi()
        ..order = orderRecordJson(
          status: 'PENDING_APPROVAL',
          statusLabel: 'Pending Approval',
        );
      await _open(tester, _details, api: api);

      await tap(tester, find.byTooltip('Signatories'));
      expect(find.text('Purchase Order Signatories'), findsOneWidget);
      await tap(tester, find.text('Approve'));
      await _confirm(tester, 'Approve');

      expect(api.writes.single.endpoint, ApiEndpoints.erpSignatoryApprove('5'));
      await settleToasts(tester);
    });

    testWidgets('gets its supplier after a statement made it', (tester) async {
      final api = FakePurchaseOrderApi()
        ..order = orderRecordJson(
          status: 'PENDING_APPROVAL',
          statusLabel: 'Pending Approval',
          supplier: null,
        );
      await _open(tester, _details, api: api);

      expect(find.text('Not assigned yet'), findsOneWidget);
      await tapFabAction(tester, 'Assign Supplier');
      await _expectRefused(
        tester,
        api,
        'Assign Supplier',
        'Please select a supplier',
      );
      await tap(tester, find.text('Select a supplier'));
      await tap(tester, find.text('Zenith Supply').last);
      await _submit(tester, 'Assign Supplier');

      final write = api.writes.single;
      expect(write.endpoint, ApiEndpoints.purchaseOrderAssignSupplier(orderId));
      expect(write.data, {'supplier_id': zenithId});
      await settleToasts(tester);
    });

    testWidgets('raises an RFQ for itself, then opens it', (tester) async {
      final api = FakePurchaseOrderApi()
        ..order = orderRecordJson(
          status: 'PENDING_APPROVAL',
          statusLabel: 'Pending Approval',
          withRfq: false,
        );
      await _open(tester, _details, api: api);

      await tapFabAction(tester, 'Raise RFQ');
      // The order is fixed.
      expect(find.text('PO-0007'), findsWidgets);
      expect(find.text('Select a purchase order'), findsNothing);
      await tap(tester, find.text('Select a template'));
      await tap(tester, find.text('Standard supply terms').last);
      await tap(tester, find.text('Select suppliers'));
      await tap(tester, find.text('Acme Traders').last);
      await _closePanel(tester);
      await _pickToday(tester, 'Deadline');
      await _pickToday(tester, 'Item Required Delivery Date');
      await _enter(tester, 'Delivery Location', 'Depot');
      await _submit(tester, 'Raise RFQ');

      final write = api.writes.single;
      expect(write.endpoint, ApiEndpoints.rfqRaiseFromPo);
      expect(write.data!['po_id'], orderId);
      expect(write.data!['selected_supplier_ids'], [acmeId]);
      expect(
        find.text(
          'opened ${AppRoutes.rfqDetails} '
          '(companyId: $ownCompanyId, id: rfq-9)',
        ),
        findsOneWidget,
      );
      await settleToasts(tester);
    });

    testWidgets('opens its RFQ and requisition', (tester) async {
      await _open(tester, _details);

      await tap(tester, find.text('Open RFQ'));
      expect(
        find.text(
          'opened ${AppRoutes.rfqDetails} '
          '(companyId: $ownCompanyId, id: $rfqId)',
        ),
        findsOneWidget,
      );
    });

    testWidgets('opens its requisition', (tester) async {
      await _open(tester, _details);

      await tap(tester, find.text('Open Requisition'));

      expect(
        find.text(
          'opened ${AppRoutes.requisitionDetails} $comparisonRequisitionId',
        ),
        findsOneWidget,
      );
    });

    testWidgets('exports a PDF and an Excel sheet', (tester) async {
      final downloads = FakeDownloadManager();
      await _open(tester, _details, downloads: downloads);

      await tap(tester, find.byTooltip('Export PDF'));
      await settleToasts(tester);
      await tap(tester, find.byTooltip('Export Excel'));

      expect(downloads.downloads, hasLength(2));
      expect(
        downloads.downloads.first.url,
        contains('purchase-order-export/pdf/?purchase_order_id=$orderId'),
      );
      expect(downloads.downloads.first.fileName, endsWith('.pdf'));
      expect(
        downloads.downloads.last.url,
        contains('purchase-order-export/excel/?purchase_order_id=$orderId'),
      );
      expect(downloads.downloads.last.fileName, endsWith('.xlsx'));
      await settleToasts(tester);
    });

    testWidgets('says when the export fails', (tester) async {
      final downloads = FakeDownloadManager()..fails = true;
      await _open(tester, _details, downloads: downloads);

      await tester.tap(find.byTooltip('Export PDF'));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(downloads.downloads, isEmpty);
      expect(find.textContaining('Export failed'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('leaves out what the user may not do', (tester) async {
      await _open(
        tester,
        _details,
        api: FakePurchaseOrderApi()
          ..order = orderRecordJson(
            status: 'PENDING_APPROVAL',
            statusLabel: 'Pending Approval',
            supplier: null,
            withRfq: false,
          ),
        denied: {
          'purchase-order:update',
          'purchase-order:cancel',
          'purchase-order:export',
          'purchase-order:excel_export',
          'purchase-order:audit-view',
          'purchase-order:audit-view-model',
          'request-for-quotation:create',
          'request-for-quotation:view',
          'requisition-list:view',
        },
      );

      // Only the status log is left.
      expect(find.byType(ExpandableFab), findsNothing);
      expect(find.byTooltip('Status History'), findsOneWidget);
      expect(find.byTooltip('Export PDF'), findsNothing);
      expect(find.byTooltip('Export Excel'), findsNothing);
      expect(find.text('Open RFQ'), findsNothing);
      expect(find.text('Open Requisition'), findsNothing);
    });

    testWidgets('keeps out a user without permission', (tester) async {
      final api = await _open(
        tester,
        _details,
        denied: {'purchase-order:view'},
      );

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(api.callsTo(_detailsEndpoint), isEmpty);
    });

    testWidgets('offers a retry when it cannot load', (tester) async {
      final api = FakePurchaseOrderApi()
        ..failures[_detailsEndpoint] = 'Purchase Order not found.';
      await _open(tester, _details, api: api);

      expect(find.text('Purchase Order not found.'), findsOneWidget);
      api.failures.clear();
      await tap(tester, find.text('Retry'));

      expect(find.text('PO-0007'), findsWidgets);
    });
  });

  group('Purchase order analytics', () {
    final budgetEndpoint = ApiEndpoints.purchaseOrderBudgetComparison(orderId);
    final accountingEndpoint = ApiEndpoints.purchaseOrderAccountingSummary(
      orderId,
    );
    final issuesEndpoint = ApiEndpoints.purchaseOrderMaterialIssues(orderId);
    final transfersEndpoint = ApiEndpoints.purchaseOrderStockTransfers(orderId);
    final settlementEndpoint = ApiEndpoints.purchaseOrderEmployeeSettlement(
      orderId,
    );

    testWidgets('loads its panels only when the tab is opened', (tester) async {
      final api = await _open(tester, _details);

      for (final endpoint in [
        budgetEndpoint,
        accountingEndpoint,
        issuesEndpoint,
        transfersEndpoint,
      ]) {
        expect(api.callsTo(endpoint), isEmpty);
      }
      await openTab(tester, 'Analytics');
      for (final endpoint in [
        budgetEndpoint,
        accountingEndpoint,
        issuesEndpoint,
        transfersEndpoint,
      ]) {
        expect(api.callsTo(endpoint), hasLength(1));
      }
      // Going back and forth does not ask again.
      await openTab(tester, 'Line Items');
      await openTab(tester, 'Analytics');
      expect(api.callsTo(budgetEndpoint), hasLength(1));
      // A supplier's order has no employee to settle with.
      expect(api.callsTo(settlementEndpoint), isEmpty);
    });

    testWidgets('compares the rates with the budget', (tester) async {
      await _open(tester, _details);
      await openTab(tester, 'Analytics');

      expect(find.text('INSIGHTS'), findsOneWidget);
      expect(find.text('ACCOUNTING'), findsOneWidget);
      expect(find.text('STOCK'), findsOneWidget);
      expect(find.text('Budget Variance'), findsOneWidget);
      expect(find.text('Over budget'), findsWidgets);
      expect(find.text('Planned'), findsOneWidget);
      expect(find.textContaining('24,000'), findsWidgets);
      expect(find.textContaining('2,050'), findsWidgets);
    });

    testWidgets('says when there is no budget to compare with', (tester) async {
      final api = FakePurchaseOrderApi()
        ..budget = {'has_any_budget': false, 'lines': const <Object>[]};
      await _open(tester, _details, api: api);
      await openTab(tester, 'Analytics');

      expect(
        find.textContaining('No budget baseline for this order'),
        findsOneWidget,
      );
    });

    testWidgets('shows the goods received and bills against the order', (
      tester,
    ) async {
      await _open(tester, _details);
      await openTab(tester, 'Analytics');

      expect(find.text('Accounting'), findsWidgets);
      expect(find.text('GRN-0001'), findsOneWidget);
      expect(find.textContaining('VB-0001'), findsOneWidget);
      expect(find.textContaining('JV-0001'), findsWidgets);
      expect(find.text('Outstanding'), findsWidgets);
      expect(find.textContaining('15,000'), findsWidgets);
    });

    testWidgets('opens a vendor bill from the accounting panel', (
      tester,
    ) async {
      await _open(tester, _details);
      await openTab(tester, 'Analytics');

      await tester.ensureVisible(find.textContaining('VB-0001'));
      await tap(tester, find.textContaining('VB-0001'));

      expect(
        find.textContaining('opened ${AppRoutes.vendorBillDetails}'),
        findsOneWidget,
      );
      expect(find.textContaining('id: bill-1'), findsOneWidget);
    });

    testWidgets('opens the voucher of a receipt or bill', (tester) async {
      await _open(tester, _details);
      await openTab(tester, 'Analytics');

      await tester.ensureVisible(find.textContaining('JV-0001'));
      await tap(tester, find.textContaining('JV-0001'));

      expect(
        find.textContaining('opened ${AppRoutes.accountingVoucherDetails}'),
        findsOneWidget,
      );
      expect(find.textContaining('je-1'), findsOneWidget);
    });

    testWidgets('leaves bills and vouchers as text without permission', (
      tester,
    ) async {
      await _open(
        tester,
        _details,
        denied: {'vendor-bill:view', 'voucher-management:view'},
      );
      await openTab(tester, 'Analytics');

      await tester.ensureVisible(find.textContaining('VB-0001'));
      await tap(tester, find.textContaining('VB-0001'));
      await tap(tester, find.textContaining('JV-0001'));

      expect(find.textContaining('opened '), findsNothing);
    });

    testWidgets('shows the stock issued and moved', (tester) async {
      await _open(tester, _details);
      await openTab(tester, 'Analytics');

      expect(find.text('Material Issues (Consumption)'), findsOneWidget);
      expect(find.text('Stock Transfers (Movement)'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('ST-0001'),
        300,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('MI-0001'), findsOneWidget);
      expect(find.text('ST-0001'), findsOneWidget);
    });

    testWidgets('offers a retry when a panel cannot load', (tester) async {
      final api = FakePurchaseOrderApi()
        ..failures[budgetEndpoint] = 'Budget is unavailable.';
      await _open(tester, _details, api: api);
      await openTab(tester, 'Analytics');

      expect(find.text('Budget is unavailable.'), findsOneWidget);
      // The other panels are not held back by it.
      expect(find.text('GRN-0001'), findsOneWidget);

      api.failures.remove(budgetEndpoint);
      await tap(tester, find.text('Retry'));

      expect(find.text('Budget is unavailable.'), findsNothing);
      expect(find.text('Over budget'), findsWidgets);
    });

    testWidgets('keeps the fulfilment for an order that cannot be edited', (
      tester,
    ) async {
      await _open(tester, _details);
      await openTab(tester, 'Analytics');
      // A draft is still being written: nothing has arrived to report.
      expect(find.text('Fulfilment'), findsNothing);
    });

    testWidgets('compares an item with what it cost before', (tester) async {
      final api = await _open(tester, _details);
      await openTab(tester, 'Analytics');

      await tap(tester, find.text('Compare').first);

      final asked = api.callsTo(ApiEndpoints.purchaseOrderItemPriceHistory);
      expect(asked.single.query['item_id'], 'item-1');
      expect(asked.single.query['exclude_po_id'], orderId);
      expect(find.text('Price Intelligence — Cement'), findsOneWidget);
      expect(find.text('Best price'), findsOneWidget);
      expect(find.text('Average price'), findsOneWidget);
      expect(find.text('Highest price'), findsOneWidget);
      expect(find.text('This order'), findsWidgets);
      expect(find.text('50 above best'), findsOneWidget);
      expect(find.text('Last price by supplier'), findsOneWidget);
      expect(find.text('Price trend'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('PO-0003 · Acme Traders'),
        300,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Purchase history'), findsOneWidget);
      expect(find.text('PO-0001 · Zenith Supply'), findsOneWidget);
    });

    testWidgets('says when an item was never bought before', (tester) async {
      final api = FakePurchaseOrderApi()
        ..priceHistory = {
          'summary': {'purchase_count': 0, 'supplier_count': 0},
          'by_supplier': const <Object>[],
          'points': const <Object>[],
        };
      await _open(tester, _details, api: api);
      await openTab(tester, 'Line Items');

      await tap(tester, find.byTooltip('Actions for Cement'));
      await tap(tester, find.text('Price History'));

      expect(
        find.textContaining('First purchase of this item'),
        findsOneWidget,
      );
      expect(find.text('Best price'), findsNothing);
    });

    testWidgets('says when the price history cannot be loaded', (tester) async {
      final api = FakePurchaseOrderApi()
        ..failures[ApiEndpoints.purchaseOrderItemPriceHistory] =
            'History is down.';
      await _open(tester, _details, api: api);
      await openTab(tester, 'Line Items');

      await tap(tester, find.byTooltip('Actions for Cement'));
      await tap(tester, find.text('Price History'));

      expect(find.text('History is down.'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('settles with the employee who paid the shops', (tester) async {
      final api = FakePurchaseOrderApi()..order = employeePaidOrderJson();
      await _open(tester, _details, api: api);

      // The overview names the buyer and shows the shop bills.
      expect(find.text('Shop Bills (2)'), findsOneWidget);
      expect(find.textContaining('Rahman Hardware'), findsWidgets);
      expect(find.textContaining('Karim Traders'), findsWidgets);

      await openTab(tester, 'Analytics');

      expect(api.callsTo(settlementEndpoint), hasLength(1));
      expect(find.text('Employee Settlement'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('PAY-0001'),
        300,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('PAY-0001'), findsOneWidget);
      // Nothing is withheld from a cash memo, and it is settled with the buyer.
      await openTab(tester, 'Financial Summary');
      expect(find.text('To settle'), findsOneWidget);
      expect(find.text('To settle with the buyer'), findsOneWidget);
    });

    testWidgets('names the shop bill each item was bought on', (tester) async {
      final api = FakePurchaseOrderApi()..order = employeePaidOrderJson();
      await _open(tester, _details, api: api);
      await openTab(tester, 'Line Items');

      expect(_detail('Shop Bill: Rahman Hardware — CH-114'), findsOneWidget);
      expect(_detail('Shop Bill: Karim Traders — MEMO-9'), findsOneWidget);
    });

    testWidgets('shows the stock cost of a line and how it is made up', (
      tester,
    ) async {
      await _open(tester, _details);
      await openTab(tester, 'Line Items');

      expect(_detail('Stock Cost: 25,847'), findsOneWidget);
      expect(_detail('Stock Unit Cost: 516.94'), findsOneWidget);

      await tap(tester, find.text('Cement'));

      expect(find.text('Line total (BDT)'), findsOneWidget);
      expect(find.text('Taxable value'), findsOneWidget);
      expect(find.text('Cost of this line in stock'), findsOneWidget);
      expect(find.text('Freight (share)'), findsOneWidget);
      expect(find.text('Item cost'), findsOneWidget);
      await tap(tester, find.text('Close'));
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('adds up the columns of the lines', (tester) async {
      await _open(tester, _details);
      await openTab(tester, 'Line Items');

      expect(find.text('Totals'), findsOneWidget);
      expect(find.text('BDT 26,050'), findsOneWidget);
      expect(find.text('BDT 1,295'), findsOneWidget);
      expect(find.text('BDT 26,697'), findsOneWidget);
      expect(find.text('BDT 26,928.5'), findsOneWidget);
    });

    testWidgets('shows the order its inter-company twin', (tester) async {
      final api = FakePurchaseOrderApi()
        ..order = orderRecordJson(
          intercompany: {
            'kind': 'sales_order',
            'number': 'SO-0042',
            'status': 'AWAITING_GRN',
            'link_status': 'AWAITING_GRN',
            'message': 'The buyer has not received the goods.',
            'seller': 'Tanvir Ltd',
            'buyer': 'Other Ltd',
          },
        );
      await _open(tester, _details, api: api);

      expect(find.text('SO-0042'), findsOneWidget);
      expect(
        find.text('The buyer has not received the goods.'),
        findsOneWidget,
      );
    });

    testWidgets('has no inter-company row without a twin', (tester) async {
      await _open(tester, _details);

      expect(find.text('Other Side Status'), findsNothing);
    });
  });

  group('Editing a purchase order', () {
    Future<FakePurchaseOrderApi> openEdit(
      WidgetTester tester, {
      FakePurchaseOrderApi? api,
    }) async {
      final fake = await _open(tester, _details, api: api, tall: true);
      await tapFabAction(tester, 'Edit Purchase Order');
      return fake;
    }

    testWidgets('starts from what the order says', (tester) async {
      await openEdit(tester);

      String text(String label) =>
          tester.widget<EditableText>(_input(label)).controller.text;
      expect(text('Exchange Rate'), '1');
      expect(text('Default VAT %'), '5');
      expect(text('Default AIT %'), '2');
      expect(text('Delivery Contact No'), '01711234567');
      expect(text('Delivery Address'), 'Site Office, Dhaka');
      expect(text('Remarks'), 'Deliver in the morning');
      expect(find.text('Acme Traders'), findsWidgets);
      expect(find.text('Rahim Uddin (101)'), findsWidgets);
      await _tab(tester, 'Terms & Conditions');
      expect(
        tester.widget<EditableText>(_termsInput).controller.text,
        contains('Pay within 30 days.'),
      );
      await _tab(tester, 'Adjustments');
      expect(find.text('Freight'), findsWidgets);
    });

    testWidgets('saves once confirmed, leaving the lines alone', (
      tester,
    ) async {
      final api = await openEdit(tester);

      await _enter(tester, 'Delivery Address', 'Depot, Gazipur');
      await _enter(tester, 'Advance Recovery %', '40');
      await _submit(tester, 'Save Changes');
      expect(api.writes, isEmpty);
      await _confirm(tester, 'Save');

      final write = api.writes.single;
      expect(write.method, 'PATCH');
      expect(write.endpoint, ApiEndpoints.purchaseOrderUpdate(orderId));
      expect(write.data!['delivery_address'], 'Depot, Gazipur');
      expect(write.data!['advance_recovery_percent'], '40.000');
      expect(write.data!['supplier_id'], acmeId);
      expect(write.data!['expected_delivery_date'], '2099-12-30');
      expect(write.data!['terms_and_conditions_id'], 5);
      // The terms were not touched, so they go back as they were.
      expect(write.data!['terms_and_conditions_text'], orderTermsHtml);
      expect(write.data!['delivery_contact_person'], '101');
      expect(write.data!['adjustments'], [
        {
          'name': 'Freight',
          'direction': 'ADD',
          'amount': '200.000',
          'in_item_cost': true,
        },
      ]);
      expect(api.callsTo(_detailsEndpoint), hasLength(2));
      await settleToasts(tester);
    });

    testWidgets('keeps the form open when saving is not confirmed', (
      tester,
    ) async {
      final api = await openEdit(tester);

      await _submit(tester, 'Save Changes');
      await _confirm(tester, 'Cancel');

      expect(api.writes, isEmpty);
      expect(
        find.widgetWithText(ElevatedButton, 'Save Changes'),
        findsOneWidget,
      );
    });

    testWidgets('offers to carry a new default rate to the lines', (
      tester,
    ) async {
      final api = await openEdit(tester);

      expect(find.textContaining('Also set'), findsNothing);
      await _enter(tester, 'Default VAT %', '7');
      expect(find.text('Also set 2 existing lines to 7%'), findsOneWidget);
      await tap(tester, find.text('Also set 2 existing lines to 7%'));
      await _submit(tester, 'Save Changes');
      await _confirm(tester, 'Save');

      expect(api.writes.map((w) => w.endpoint), [
        ApiEndpoints.purchaseOrderUpdate(orderId),
        ApiEndpoints.purchaseOrderLineUpdate(orderLineId),
        ApiEndpoints.purchaseOrderLineUpdate(orderSandLineId),
      ]);
      expect(api.writes.toList()[1].data, {
        'value_added_tax_percentage': '7.000',
      });
      await settleToasts(tester);
    });

    testWidgets('leaves the lines out of it unless asked', (tester) async {
      final api = await openEdit(tester);

      await _enter(tester, 'Default AIT %', '3');
      await _submit(tester, 'Save Changes');
      await _confirm(tester, 'Save');

      expect(
        api.writes.single.data!['default_advance_income_tax_percentage'],
        '3.000',
      );
      await settleToasts(tester);
    });

    testWidgets('says when a line would not take the new rate', (tester) async {
      final api = await openEdit(tester);
      api.failures[ApiEndpoints.purchaseOrderLineUpdate(orderSandLineId)] =
          'Line is locked.';

      await _enter(tester, 'Default VAT %', '7');
      await tap(tester, find.text('Also set 2 existing lines to 7%'));
      await _submit(tester, 'Save Changes');
      await tester.tap(
        find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.text('Save'),
            )
            .last,
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(
        find.text(
          'Purchase order saved, but the new rate could not be applied to: '
          'Sand.',
        ),
        findsOneWidget,
      );
      await settleToasts(tester);
    });

    testWidgets('checks the form before asking the server', (tester) async {
      final api = await openEdit(tester);

      await _enter(tester, 'Exchange Rate', '0');
      await _expectRefusedOnSave(
        tester,
        api,
        'Exchange rate must be greater than 0.',
      );
    });

    testWidgets('refuses empty terms and a negative rate', (tester) async {
      final api = await openEdit(tester);

      await _enter(tester, 'Default VAT %', '.');
      await _tab(tester, 'Terms & Conditions');
      await tester.enterText(_termsInput, '');
      await tester.pumpAndSettle();
      await _expectRefusedOnSave(
        tester,
        api,
        'Terms & Conditions Text is required.',
      );
      await tester.enterText(_termsInput, 'Net 15');
      await tester.pumpAndSettle();
      await _expectRefusedOnSave(
        tester,
        api,
        'Default VAT percentage cannot be negative.',
      );
    });

    testWidgets('changes the adjustments', (tester) async {
      final api = await openEdit(tester);

      await _tab(tester, 'Adjustments');
      await tap(tester, find.byTooltip('Remove Adjustment'));
      await tap(tester, find.text('Rebate'));
      await _enter(tester, 'Amount', '30');
      await _submit(tester, 'Save Changes');
      await _confirm(tester, 'Save');

      expect(api.writes.single.data!['adjustments'], [
        {
          'name': 'Rebate',
          'direction': 'DEDUCT',
          'amount': '30.000',
          'in_item_cost': true,
        },
      ]);
      await settleToasts(tester);
    });

    testWidgets('sends text typed over the terms as paragraphs', (
      tester,
    ) async {
      final api = await openEdit(tester);

      await _tab(tester, 'Terms & Conditions');
      await tester.enterText(_termsInput, 'Pay on delivery');
      await tester.pumpAndSettle();
      await _submit(tester, 'Save Changes');
      await _confirm(tester, 'Save');

      expect(
        api.writes.single.data!['terms_and_conditions_text'],
        '<p>Pay on delivery</p>',
      );
      await settleToasts(tester);
    });

    testWidgets('picks another template\'s terms', (tester) async {
      final api = await openEdit(tester);

      await _tab(tester, 'Terms & Conditions');
      await tap(tester, find.text('Standard supply terms').last);
      await tap(tester, find.text('Import terms').last);
      await _submit(tester, 'Save Changes');
      await _confirm(tester, 'Save');

      final data = api.writes.single.data!;
      expect(data['terms_and_conditions_id'], 6);
      expect(data['terms_and_conditions_text'], '<p>LC at sight.</p>');
      await settleToasts(tester);
    });

    testWidgets('has the tabs of the form, in the order of the web', (
      tester,
    ) async {
      await openEdit(tester);

      expect(_tabLabels(tester), [
        'Details',
        'Terms & Conditions',
        'Adjustments',
        'Summary',
      ]);
    });

    testWidgets('keeps the terms as written when they are not touched', (
      tester,
    ) async {
      final api = await openEdit(tester);

      await _submit(tester, 'Save Changes');
      await _confirm(tester, 'Save');

      expect(
        api.writes.single.data!['terms_and_conditions_text'],
        orderTermsHtml,
      );
      await settleToasts(tester);
    });

    testWidgets('formats the terms of the order', (tester) async {
      final api = await openEdit(tester);

      await _tab(tester, 'Terms & Conditions');
      await tester.enterText(_termsInput, 'Pay on delivery');
      await tester.pumpAndSettle();
      tester.widget<EditableText>(_termsInput).controller.selection =
          const TextSelection(baseOffset: 0, extentOffset: 3);
      await tap(tester, find.byTooltip('Italic'));
      await _submit(tester, 'Save Changes');
      await _confirm(tester, 'Save');

      expect(
        api.writes.single.data!['terms_and_conditions_text'],
        '<p><em>Pay</em> on delivery</p>',
      );
      await settleToasts(tester);
    });

    testWidgets('edits an order an employee paid for, not its supplier', (
      tester,
    ) async {
      final api = FakePurchaseOrderApi()..order = employeePaidOrderJson();
      await openEdit(tester, api: api);

      expect(
        find.textContaining('Purchased by', findRichText: true),
        findsWidgets,
      );
      expect(find.text('Select a supplier'), findsNothing);
      await _submit(tester, 'Save Changes');
      await _confirm(tester, 'Save');

      final data = api.writes.single.data!;
      // The buyer stays, and no supplier is sent for it.
      expect(data['settlement_employee_id'], '103');
      expect(data['supplier_id'], isNull);
      await settleToasts(tester);
    });

    testWidgets('says why the server would not save it', (tester) async {
      final api = FakePurchaseOrderApi()
        ..failures[ApiEndpoints.purchaseOrderUpdate(orderId)] =
            'Only DRAFT or REJECTED purchase orders can be edited.';
      await openEdit(tester, api: api);

      await _submit(tester, 'Save Changes');
      await tester.tap(
        find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.text('Save'),
            )
            .last,
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(
        find.text('Only DRAFT or REJECTED purchase orders can be edited.'),
        findsOneWidget,
      );
      await settleToasts(tester);
    });

    testWidgets('can still be edited once rejected, but not its lines', (
      tester,
    ) async {
      await _open(
        tester,
        _details,
        api: FakePurchaseOrderApi()
          ..order = orderRecordJson(
            status: 'REJECTED',
            statusLabel: 'Rejected',
          ),
      );

      await tap(tester, find.byTooltip('Open Actions'));
      expect(find.byTooltip('Edit Purchase Order'), findsOneWidget);
      await openTab(tester, 'Line Items');
      await tap(tester, find.byTooltip('Actions for Cement'));
      expect(find.text('Edit'), findsNothing);
      expect(find.text('Delete'), findsNothing);
    });
  });

  group('Items of a purchase order', () {
    testWidgets('edits one taken from a requisition', (tester) async {
      final api = await _open(tester, _details);
      await openTab(tester, 'Line Items');

      await _lineAction(tester, 'Cement', 'Edit');
      // What was ordered cannot be swapped for another item.
      expect(find.text('Select an item'), findsNothing);
      expect(find.textContaining('Cement (SKU-1)'), findsOneWidget);
      await _enter(tester, 'Ordered Quantity', '0');
      await _expectRefused(
        tester,
        api,
        'Save Changes',
        'Ordered quantity must be greater than zero.',
      );
      await _enter(tester, 'Ordered Quantity', '40');
      await _enter(tester, 'Discount Amount', '99999');
      await _expectRefused(
        tester,
        api,
        'Save Changes',
        'Discount (99,999) cannot exceed the line\'s gross amount (20,000).',
      );
      await _enter(tester, 'Discount Amount', '50');
      await _submit(tester, 'Save Changes');

      final write = api.writes.single;
      expect(write.method, 'PATCH');
      expect(write.endpoint, ApiEndpoints.purchaseOrderLineUpdate(orderLineId));
      expect(write.data, {
        'purchase_order_id': orderId,
        'item_id': 'item-1',
        'order_unit_id': 'uom-1',
        'ordered_quantity': '40.000',
        'unit_price': '500.000',
        'description': 'Grade 43',
        'value_added_tax_percentage': '5.000',
        'advance_income_tax_percentage': '2.000',
        'discount_amount': '50.000',
        'tagged_requisition_line_id': 'line-1',
        'discount': '50.000',
      });
      expect(api.callsTo(_detailsEndpoint), hasLength(2));
      await settleToasts(tester);
    });

    testWidgets('edits a line of a cash purchase, on one of its bills', (
      tester,
    ) async {
      final api = FakePurchaseOrderApi()..order = employeePaidOrderJson();
      await _open(tester, _details, api: api);
      await openTab(tester, 'Line Items');

      await _lineAction(tester, 'Cement', 'Edit');

      // Nothing is withheld from a cash memo, and the line names its bill.
      expect(tester.widget<EditableText>(_input('AIT %')).controller.text, '0');
      expect(find.textContaining('Rahman Hardware'), findsWidgets);
      await tap(tester, find.textContaining('Rahman Hardware').last);
      await tap(tester, find.textContaining('Karim Traders').last);
      await _submit(tester, 'Save Changes');

      final write = api.writes.single;
      expect(write.endpoint, ApiEndpoints.purchaseOrderLineUpdate(orderLineId));
      expect(write.data!['challan_id'], 'sb-2');
      expect(write.data!['advance_income_tax_percentage'], '0.000');
      await settleToasts(tester);
    });

    testWidgets('says why the server would not take a change', (tester) async {
      final api = FakePurchaseOrderApi()
        ..failures[ApiEndpoints.purchaseOrderLineUpdate(orderLineId)] =
            'Quantity exceeds the requisition.';
      await _open(tester, _details, api: api);
      await openTab(tester, 'Line Items');
      await _lineAction(tester, 'Cement', 'Edit');

      await tester.tap(find.widgetWithText(ElevatedButton, 'Save Changes'));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(find.text('Quantity exceeds the requisition.'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('deletes one once confirmed', (tester) async {
      final api = await _open(tester, _details);
      await openTab(tester, 'Line Items');

      await _lineAction(tester, 'Sand', 'Delete');
      expect(api.writes, isEmpty);
      await _confirm(tester, 'Delete');

      final write = api.writes.single;
      expect(write.method, 'DELETE');
      expect(
        write.endpoint,
        ApiEndpoints.purchaseOrderLineDelete(orderSandLineId),
      );
      await settleToasts(tester);
    });

    testWidgets('shows a line\'s history', (tester) async {
      final api = await _open(tester, _details);
      await openTab(tester, 'Line Items');

      await _lineAction(tester, 'Cement', 'View History');

      expect(
        api.callsTo(ApiEndpoints.purchaseOrderLineHistoryById(orderLineId)),
        hasLength(1),
      );
    });

    testWidgets('does not add items to an order made from a requisition', (
      tester,
    ) async {
      await _open(tester, _details);
      await openTab(tester, 'Line Items');

      expect(find.byTooltip('Add Line Item'), findsNothing);
    });

    testWidgets('adds an item to a direct purchase', (tester) async {
      final api = await _open(
        tester,
        _details,
        api: FakePurchaseOrderApi()..order = orderRecordJson(mode: 'direct'),
      );
      await openTab(tester, 'Line Items');

      await tapFabAction(tester, 'Add Line Item');
      await _expectRefused(tester, api, 'Add Item', 'Select an item.');
      await tap(tester, find.text('Select an item'));
      await tap(tester, find.text('Sand (SKU-2)').last);
      await _expectRefused(
        tester,
        api,
        'Add Item',
        'Select a unit of measure.',
      );
      await tap(tester, find.text('Select a unit'));
      await tap(tester, find.text('Tonne (t)').last);
      await _expectRefused(
        tester,
        api,
        'Add Item',
        'Enter a unit price of zero or more.',
      );
      await _enter(tester, 'Unit Price', '90');
      await _submit(tester, 'Add Item');

      final write = api.writes.single;
      expect(write.method, 'POST');
      expect(write.endpoint, ApiEndpoints.purchaseOrderLineCreate);
      expect(write.data, {
        'purchase_order_id': orderId,
        'item_id': 'item-2',
        'order_unit_id': 'uom-2',
        'ordered_quantity': '1.000',
        'unit_price': '90.000',
        'description': null,
        // New lines start at the order's default rates.
        'value_added_tax_percentage': '5.000',
        'advance_income_tax_percentage': '2.000',
        'discount_amount': '0.000',
        'discount': '0.000',
      });
      await settleToasts(tester);
    });

    testWidgets('can swap the item of a line typed in by hand', (tester) async {
      final api = await _open(
        tester,
        _details,
        api: FakePurchaseOrderApi()
          ..order = {
            ...orderRecordJson(mode: 'direct'),
            'line_items': [orderLineJson(taggedLine: null)],
          },
      );
      await openTab(tester, 'Line Items');

      await _lineAction(tester, 'Cement', 'Edit');

      expect(find.text('Select an item'), findsNothing);
      expect(find.text('Cement (SKU-1)'), findsWidgets);
      await tap(tester, find.text('Cement (SKU-1)').last);
      await tap(tester, find.text('Sand (SKU-2)').last);
      await _submit(tester, 'Save Changes');

      expect(api.writes.single.data!['item_id'], 'item-2');
      await settleToasts(tester);
    });

    testWidgets('takes more of the requisition\'s items', (tester) async {
      final api = await _open(
        tester,
        _details,
        api: FakePurchaseOrderApi()
          ..order = orderRecordJson(excluded: [orderSourceLineJson()]),
      );
      await openTab(tester, 'Line Items');

      await tapFabAction(tester, 'Include Requisition Lines');
      await _expectRefused(
        tester,
        api,
        'Include',
        'Select at least one line item.',
      );
      await tap(tester, find.text('Gravel (SKU-3)').last);
      // What is left of the requisition's 20 once 5 are ordered.
      expect(
        tester.widget<EditableText>(_input('Ordered Quantity')).controller.text,
        '15',
      );
      expect(find.text('Include Selected (1)'), findsOneWidget);
      await _submit(tester, 'Include Selected (1)');

      final write = api.writes.single;
      expect(write.method, 'POST');
      expect(write.endpoint, ApiEndpoints.purchaseOrderLineBulkCreate);
      expect(write.data!['purchase_order_id'], orderId);
      final lines = write.data!['line_items'] as List;
      expect(lines.single['item_id'], 'item-3');
      expect(lines.single['ordered_quantity'], '15.000');
      expect(lines.single['unit_price'], '80.000');
      expect(lines.single['tagged_requisition_line_id'], 'line-3');
      await settleToasts(tester);
    });

    testWidgets('checks the items it includes', (tester) async {
      final api = await _open(
        tester,
        _details,
        api: FakePurchaseOrderApi()
          ..order = orderRecordJson(excluded: [orderSourceLineJson()]),
      );
      await openTab(tester, 'Line Items');
      await tapFabAction(tester, 'Include Requisition Lines');

      await tap(tester, find.text('Gravel (SKU-3)').last);
      await _enter(tester, 'Ordered Quantity', '0');

      await _expectRefused(
        tester,
        api,
        'Include Selected (1)',
        'Ordered quantity must be greater than 0 at row 1.',
      );
    });

    testWidgets('offers no way to add or include on an approved order', (
      tester,
    ) async {
      await _open(
        tester,
        _details,
        api: FakePurchaseOrderApi()
          ..order = orderRecordJson(
            status: 'APPROVED',
            statusLabel: 'Approved',
            excluded: [orderSourceLineJson()],
          ),
      );
      await openTab(tester, 'Line Items');

      expect(find.byTooltip('Include Requisition Lines'), findsNothing);
      expect(find.byTooltip('Add Line Item'), findsNothing);
      expect(find.text('Not On This Order (1)'), findsOneWidget);
    });
  });
}
