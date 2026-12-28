import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/procurementManagement/vendor_bill_details_screen.dart';
import 'package:nexora/screens/procurementManagement/vendor_bill_screen.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/widgets/erp/erp_widgets.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/no_permission.dart';

import '../helpers/asset_setup_fixtures.dart' show otherCompanyId;
import '../helpers/requisition_test_app.dart'
    show openTab, settleToasts, tap, tapFabAction;
import '../helpers/vendor_bill_fixtures.dart';

const _list = VendorBillScreen();
const _details = VendorBillDetailsScreen(id: vendorBillId);
final _detailsEndpoint = ApiEndpoints.vendorBillDetails(vendorBillId);

Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is CustomTextFormField && (w.label?.startsWith(label) ?? false),
  ),
  matching: find.byType(EditableText),
);

Finder _picker(String label) =>
    find.byWidgetPredicate((w) => w is ErpPickerField && w.label == label);

/// Empties a date field with its own clear button.
Future<void> _clearDate(WidgetTester tester, String label) => tap(
  tester,
  find.descendant(
    of: find.byWidgetPredicate(
      (w) => w is CustomTextFormField && (w.label?.startsWith(label) ?? false),
    ),
    matching: find.byIcon(Icons.close_rounded),
  ),
);

Future<void> _enter(WidgetTester tester, String label, String text) async {
  await tester.enterText(_field(label), text);
  await tester.pumpAndSettle();
}

/// Opens [label]'s dropdown and picks [option] from it.
Future<void> _pickSupplier(WidgetTester tester, String option) async {
  await tap(tester, _picker('Supplier').last);
  await tester.enterText(
    find.byWidgetPredicate(
      (w) => w is TextField && w.decoration?.hintText == 'Search supplier',
    ),
    option.split(' ').first,
  );
  await tester.pump(const Duration(milliseconds: 700));
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

Future<void> _choose(WidgetTester tester, String hint, String option) async {
  await tap(tester, find.text(hint));
  await tap(tester, find.text(option).last);
}

Future<void> _submit(WidgetTester tester, String label) =>
    tap(tester, find.widgetWithText(ElevatedButton, label));

Finder _confirmButton(String label) => find
    .descendant(of: find.byType(AlertDialog), matching: find.text(label))
    .last;

Future<void> _confirm(WidgetTester tester, String label) =>
    tap(tester, _confirmButton(label));

/// Taps [finder] and looks at the screen while a toast is on it.
Future<void> _tapForToast(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Submits and expects the form's own refusal, with nothing sent.
Future<void> _expectRefused(
  WidgetTester tester,
  FakeBillApi api,
  String submit,
  String message, {
  bool confirm = false,
}) async {
  await tester.tap(find.widgetWithText(ElevatedButton, submit));
  if (confirm) {
    // An edit asks before it checks.
    await tester.pumpAndSettle();
    await tester.tap(_confirmButton('Save'));
  }
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(find.text(message), findsOneWidget);
  expect(api.writes, isEmpty);
  await settleToasts(tester);
}

Map<String, dynamic> _body(FakeBillApi api) =>
    api.writes.single.data as Map<String, dynamic>;

Future<void> _openCreate(WidgetTester tester, FakeBillApi api) async {
  await openBillPage(tester, api, _list);
  await tapFabAction(tester, 'Create Vendor Bill');
}

Future<void> _openEdit(WidgetTester tester, FakeBillApi api) async {
  await openBillPage(tester, api, _details);
  await tapFabAction(tester, 'Edit Draft Bill');
}

/// Fills the header of the create form with what it needs.
Future<void> _fillHeader(WidgetTester tester) async {
  await _pickSupplier(tester, 'Delta Traders');
  await _choose(tester, 'Select a PO…', 'PO-2026-0041');
  await _enter(tester, 'Supplier Invoice No', 'INV-77');
}

/// Goes to a tab of the open form.
Future<void> _formTab(WidgetTester tester, String title) async {
  await tap(
    tester,
    find
        .descendant(
          of: find.byType(TabBar),
          matching: find.textContaining(title),
        )
        .last,
  );
}

void main() {
  group('Vendor Bills list', () {
    testWidgets('shows the bills of every company with their status', (
      tester,
    ) async {
      final api = FakeBillApi()
        ..bills = [
          billRowJson(),
          billRowJson(
            id: '8',
            billNo: 'TCL-BILL-261211-0002',
            status: 'POSTED',
            matchStatus: 'MATCHED',
            supplier: 'Omega Supplies',
          ),
        ];
      await openBillPage(tester, api, _list);

      expect(find.text('Vendor Bills'), findsOneWidget);
      expect(find.text('TCL-BILL-261210-0001'), findsOneWidget);
      expect(find.text('Delta Traders'), findsOneWidget);
      expect(find.text('Draft'), findsOneWidget);
      expect(find.text('Posted'), findsOneWidget);
      expect(find.text('Invoice SUP-INV-100'), findsNWidgets(2));
      expect(find.textContaining('Variance', findRichText: true), findsWidgets);
      expect(find.textContaining('Matched', findRichText: true), findsWidgets);
      expect(
        find.textContaining('10 Dec 2026', findRichText: true),
        findsWidgets,
      );
      // The server lists by the user's companies, not by one.
      final query = api.callsTo(ApiEndpoints.vendorBillList).single.query;
      expect(query.containsKey('company_id'), isFalse);
      expect(query['page'], 1);
    });

    testWidgets('lists the companies of the lookup in the drawer', (
      tester,
    ) async {
      final api = FakeBillApi();
      await openBillPage(tester, api, _list);
      await tap(tester, find.byTooltip('Filters'));

      expect(find.text('Other Ltd'), findsWidgets);
      expect(api.callsTo(ApiEndpoints.vendorBillLookupCompanies), isNotEmpty);
    });

    testWidgets('opens a bill', (tester) async {
      await openBillPage(tester, FakeBillApi(), _list);

      await tap(tester, find.text('Delta Traders'));

      expect(
        find.textContaining(
          'opened ${AppRoutes.vendorBillDetails} '
          '(companyId: $otherCompanyId, id: $vendorBillId)',
        ),
        findsOneWidget,
      );
    });

    testWidgets('filters by everything in the drawer, and clears it', (
      tester,
    ) async {
      final api = FakeBillApi();
      await openBillPage(tester, api, _list);
      await tap(tester, find.byTooltip('Filters'));

      await _choose(tester, 'All Statuses', 'Posted');
      await _choose(tester, 'All Match Statuses', 'Matched');
      await _pickSupplier(tester, 'Delta Traders');
      await tap(tester, _field('Invoice From'));
      await tap(tester, find.text('OK'));
      await tap(tester, _field('Invoice Until'));
      await tap(tester, find.text('OK'));

      final query = api.callsTo(ApiEndpoints.vendorBillList).last.query;
      expect(query['status'], 'POSTED');
      expect(query['match_status'], 'MATCHED');
      expect(query['supplier'], '31');
      expect(query['date_from'], matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
      expect(query['date_to'], matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));

      await tap(tester, find.text('Reset Filters'));
      expect(
        api.callsTo(ApiEndpoints.vendorBillList).last.query.keys,
        unorderedEquals(['page', 'page_size']),
      );
    });

    testWidgets('offers every status and match status of the web', (
      tester,
    ) async {
      await openBillPage(tester, FakeBillApi(), _list);
      await tap(tester, find.byTooltip('Filters'));

      await tap(tester, find.text('All Statuses'));
      for (final status in [
        'Draft',
        'Pending Approval',
        'Posted',
        'Rejected',
        'Reversed',
      ]) {
        expect(find.text(status), findsWidgets, reason: status);
      }
      await tap(tester, find.text('Posted').last);

      await tap(tester, find.text('All Match Statuses'));
      for (final status in [
        'Matched',
        'Variance (within tolerance)',
        'Exception (over tolerance)',
      ]) {
        expect(find.text(status), findsWidgets, reason: status);
      }
    });

    testWidgets('reads the next page when scrolled to the end', (tester) async {
      final api = FakeBillApi()..moreBills = true;
      await openBillPage(tester, api, _list);

      for (var i = 0; i < 4; i++) {
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
        await tester.pump(const Duration(milliseconds: 50));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpAndSettle();

      expect(api.callsTo(ApiEndpoints.vendorBillList).last.query['page'], 2);
      expect(find.text('Second Page Ltd'), findsOneWidget);
    });

    testWidgets('edits a draft from the card', (tester) async {
      final api = FakeBillApi();
      await openBillPage(tester, api, _list);

      await tap(tester, find.byTooltip('Actions for Delta Traders'));
      await tap(tester, find.text('Edit Draft Bill'));

      expect(
        find.text('Edit Vendor Bill TCL-BILL-261210-0001'),
        findsOneWidget,
      );
      expect(api.callsTo(_detailsEndpoint), hasLength(1));
    });

    testWidgets('submits a draft for approval after asking', (tester) async {
      final api = FakeBillApi();
      await openBillPage(tester, api, _list);

      await tap(tester, find.byTooltip('Actions for Delta Traders'));
      await tap(tester, find.text('Submit for Approval'));
      await _confirm(tester, 'Cancel');
      expect(api.writes, isEmpty);

      await tap(tester, find.byTooltip('Actions for Delta Traders'));
      await tap(tester, find.text('Submit for Approval'));
      await _tapForToast(tester, _confirmButton('Submit for Approval'));

      expect(api.writes.single.method, 'POST');
      expect(
        api.writes.single.endpoint,
        ApiEndpoints.vendorBillSubmit(vendorBillId),
      );
      expect(find.text('Vendor Bill submitted for approval.'), findsOneWidget);
      // The list is read again.
      expect(api.callsTo(ApiEndpoints.vendorBillList), hasLength(2));
      await settleToasts(tester);
    });

    testWidgets('says why a submit was refused', (tester) async {
      final api = FakeBillApi()
        ..failures[ApiEndpoints.vendorBillSubmit(vendorBillId)] =
            'Resolve the exception lines first.';
      await openBillPage(tester, api, _list);

      await tap(tester, find.byTooltip('Actions for Delta Traders'));
      await tap(tester, find.text('Submit for Approval'));
      await _tapForToast(tester, _confirmButton('Submit for Approval'));

      expect(find.text('Resolve the exception lines first.'), findsOneWidget);
      expect(api.callsTo(ApiEndpoints.vendorBillList), hasLength(1));
      await settleToasts(tester);
    });

    testWidgets('only offers history for a bill past draft', (tester) async {
      final api = FakeBillApi()
        ..bills = [billRowJson(status: 'POSTED', matchStatus: 'MATCHED')];
      await openBillPage(tester, api, _list);

      await tap(tester, find.byTooltip('Actions for Delta Traders'));

      expect(find.text('Edit Draft Bill'), findsNothing);
      expect(find.text('Submit for Approval'), findsNothing);
      expect(find.text('View History'), findsOneWidget);
    });

    testWidgets("shows a bill's history", (tester) async {
      final api = FakeBillApi();
      await openBillPage(tester, api, _list);

      await tap(tester, find.byTooltip('Actions for Delta Traders'));
      await tap(tester, find.text('View History'));

      expect(
        api.callsTo(ApiEndpoints.vendorBillHistoryById(vendorBillId)),
        hasLength(1),
      );
    });

    testWidgets("shows every bill's history", (tester) async {
      final api = FakeBillApi();
      await openBillPage(tester, api, _list);

      await tapFabAction(tester, 'Feature Audit History');

      expect(api.callsTo(ApiEndpoints.vendorBillHistory), hasLength(1));
    });

    testWidgets('says so when there are none', (tester) async {
      await openBillPage(tester, FakeBillApi()..bills = [], _list);

      expect(find.text('No vendor bills yet.'), findsOneWidget);
    });

    testWidgets('offers a retry when the list fails', (tester) async {
      final api = FakeBillApi()
        ..failures[ApiEndpoints.vendorBillList] = 'ERP is down';
      await openBillPage(tester, api, _list);

      expect(find.text('ERP is down'), findsOneWidget);
      api.failures.clear();
      await tap(tester, find.text('Retry'));

      expect(find.text('Delta Traders'), findsOneWidget);
    });

    testWidgets('reads an ERP without the utils refactor', (tester) async {
      final api = FakeBillApi(legacy: true);
      await openBillPage(tester, api, _list);

      expect(find.text('Delta Traders'), findsOneWidget);
    });

    testWidgets('shows nothing without permission to view', (tester) async {
      final api = FakeBillApi();
      await openBillPage(tester, api, _list, denied: {'vendor-bill:view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(api.callsTo(ApiEndpoints.vendorBillList), isEmpty);
    });

    testWidgets('leaves out what the user may not do', (tester) async {
      await openBillPage(
        tester,
        FakeBillApi(),
        _list,
        denied: {
          'vendor-bill:create',
          'vendor-bill:update',
          'vendor-bill:submit',
          'vendor-bill:audit-view',
          'vendor-bill:audit-view-model',
        },
      );

      expect(find.byType(ExpandableFab), findsNothing);
      expect(find.byTooltip('Create Vendor Bill'), findsNothing);
      expect(find.byTooltip('Actions for Delta Traders'), findsNothing);
    });
  });

  group('Vendor Bill page', () {
    testWidgets('shows the bill, its amounts and its record', (tester) async {
      final api = FakeBillApi();
      await openBillPage(tester, api, _details);

      expect(find.text('TCL-BILL-261210-0001'), findsWidgets);
      expect(find.text('Delta Traders'), findsWidgets);
      for (final title in ['Bill Details', 'Amounts', 'Remarks', 'Record']) {
        expect(find.text(title), findsOneWidget, reason: title);
      }
      expect(find.text('Draft'), findsOneWidget);
      expect(find.text('Goods (clears GR-IR / supplier AP)'), findsOneWidget);
      expect(find.text('PO-2026-0041'), findsOneWidget);
      expect(find.text('SUP-INV-100'), findsOneWidget);
      expect(find.text('10 Dec 2026'), findsWidgets);
      expect(find.text('11 Dec 2026'), findsWidgets);
      expect(find.text('Unpaid'), findsOneWidget);
      expect(find.text('2,000'), findsOneWidget);
      expect(find.text('2,320'), findsWidgets);
      expect(find.text('December delivery'), findsOneWidget);
      expect(api.callsTo(_detailsEndpoint), hasLength(1));
    });

    testWidgets('says where a posted bill was booked', (tester) async {
      final api = FakeBillApi()..bill = billJson(status: 'POSTED');
      await openBillPage(tester, api, _details);

      expect(find.text('Posted'), findsOneWidget);
      expect(find.text('JV-0088 · POSTED'), findsOneWidget);
    });

    testWidgets('gives the reason a bill was rejected', (tester) async {
      final api = FakeBillApi()..bill = billJson(status: 'REJECTED');
      await openBillPage(tester, api, _details);

      expect(find.text('Rejection Reason'), findsOneWidget);
      expect(find.text('Totals do not match'), findsOneWidget);
      expect(find.text('Rejected At'), findsOneWidget);
    });

    testWidgets('opens the purchase order', (tester) async {
      await openBillPage(tester, FakeBillApi(), _details);

      await tap(tester, find.text('Open Purchase Order'));

      expect(
        find.textContaining('opened ${AppRoutes.purchaseOrderDetails}'),
        findsOneWidget,
      );
    });

    testWidgets('leaves out the purchase order link without permission', (
      tester,
    ) async {
      await openBillPage(
        tester,
        FakeBillApi(),
        _details,
        denied: {'purchase-order:view'},
      );

      expect(find.text('Open Purchase Order'), findsNothing);
    });

    testWidgets('shows each line with its match, and the charges', (
      tester,
    ) async {
      await openBillPage(tester, FakeBillApi(), _details);
      await openTab(tester, 'Lines');

      expect(find.text('Steel Rod 12mm'), findsOneWidget);
      expect(find.text('Cement 50kg'), findsOneWidget);
      expect(find.text('Matched'), findsOneWidget);
      expect(find.text('Variance'), findsOneWidget);
      expect(find.text('GRN GRN-0001'), findsOneWidget);
      // The line billed above its PO price says so.
      expect(
        find.textContaining('105 (PO 100)', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('PO Charges & Deductions'), findsOneWidget);
      expect(find.text('Freight'), findsOneWidget);
      expect(find.text('Tax Breakdown'), findsOneWidget);
      expect(find.text('VAT_INPUT'), findsOneWidget);
      expect(find.text('VAT Added / AIT Withheld'), findsOneWidget);
    });

    testWidgets('says a bill has no lines', (tester) async {
      final api = FakeBillApi()..bill = billJson(withLines: false);
      await openBillPage(tester, api, _details);
      await openTab(tester, 'Lines');

      expect(find.text('This bill has no line items.'), findsOneWidget);
    });

    testWidgets('shows the settlement of a posted bill', (tester) async {
      final api = FakeBillApi()..bill = billJson(status: 'POSTED');
      await openBillPage(tester, api, _details);
      await openTab(tester, 'Settlement');

      expect(find.text('TCL-BILL-261210-0001'), findsWidgets);
      expect(find.text('PAY-0009'), findsOneWidget);
      expect(find.text('Bank Transfer'), findsOneWidget);
      expect(find.text('Awaiting Posting'), findsOneWidget);
      expect(find.text('Payment PAY-0010'), findsOneWidget);
      expect(find.text('300 · PENDING_APPROVAL'), findsOneWidget);
    });

    testWidgets('opens the vendor adjustment behind an adjusted advance', (
      tester,
    ) async {
      final api = FakeBillApi()..bill = billJson(status: 'POSTED');
      await openBillPage(tester, api, _details);
      await openTab(tester, 'Settlement');

      await tap(tester, find.text('Advance adjusted'));

      expect(
        find.textContaining('opened ${AppRoutes.vendorAdjustmentDetails}'),
        findsOneWidget,
      );
      expect(find.textContaining('id: 33'), findsOneWidget);
    });

    testWidgets('opens the adjustment from its reversal too', (tester) async {
      final api = FakeBillApi()..bill = billJson(status: 'POSTED');
      await openBillPage(tester, api, _details);
      await openTab(tester, 'Settlement');

      await tap(tester, find.text('Reversed'));

      expect(
        find.textContaining('opened ${AppRoutes.vendorAdjustmentDetails}'),
        findsOneWidget,
      );
    });

    testWidgets('a payment is not a link: the app has no payment pages', (
      tester,
    ) async {
      final api = FakeBillApi()..bill = billJson(status: 'POSTED');
      await openBillPage(tester, api, _details);
      await openTab(tester, 'Settlement');

      await tap(tester, find.text('Payment'));

      expect(find.textContaining('opened '), findsNothing);
    });

    testWidgets('the adjustment is not a link without its permission', (
      tester,
    ) async {
      final api = FakeBillApi()..bill = billJson(status: 'POSTED');
      await openBillPage(
        tester,
        api,
        _details,
        denied: {'vendor-adjustment:view'},
      );
      await openTab(tester, 'Settlement');

      await tap(tester, find.text('Advance adjusted'));

      expect(find.textContaining('opened '), findsNothing);
    });

    testWidgets('opens the voucher a posted bill was booked in', (
      tester,
    ) async {
      final api = FakeBillApi()..bill = billJson(status: 'POSTED');
      await openBillPage(tester, api, _details);

      await tap(tester, find.text('Open Voucher'));

      expect(
        find.textContaining('opened ${AppRoutes.accountingVoucherDetails}'),
        findsOneWidget,
      );
      expect(find.textContaining('88'), findsOneWidget);
    });

    testWidgets('has no voucher link before the bill is booked', (
      tester,
    ) async {
      await openBillPage(tester, FakeBillApi(), _details);

      expect(find.text('Open Voucher'), findsNothing);
    });

    testWidgets('has no voucher link without the voucher permission', (
      tester,
    ) async {
      final api = FakeBillApi()..bill = billJson(status: 'POSTED');
      await openBillPage(
        tester,
        api,
        _details,
        denied: {'voucher-management:view'},
      );

      expect(find.text('Open Voucher'), findsNothing);
    });

    testWidgets('says the settlement starts once the bill is posted', (
      tester,
    ) async {
      await openBillPage(tester, FakeBillApi(), _details);
      await openTab(tester, 'Settlement');

      expect(
        find.text(
          'Payments and settlements appear here once the bill is posted.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('shows why a bill is on hold', (tester) async {
      final api = FakeBillApi()..bill = billJson(status: 'POSTED', hold: true);
      await openBillPage(tester, api, _details);
      await openTab(tester, 'Settlement');

      expect(find.text('On Payment Hold'), findsOneWidget);
      expect(find.text('Disputed delivery'), findsOneWidget);
      expect(find.byTooltip('Release Payment Hold'), findsOneWidget);
      expect(find.byTooltip('Hold Payment'), findsNothing);
    });

    testWidgets('offers the actions of a draft', (tester) async {
      await openBillPage(tester, FakeBillApi(), _details);
      await tap(tester, find.byTooltip('Open Actions'));

      for (final action in [
        'Audit History',
        'Run Match',
        'Edit Draft Bill',
        'Submit for Approval',
        'Reject Bill',
      ]) {
        expect(find.byTooltip(action), findsOneWidget, reason: action);
      }
      expect(find.byTooltip('Reverse Bill'), findsNothing);
    });

    testWidgets('offers only a reversal on a posted bill', (tester) async {
      final api = FakeBillApi()..bill = billJson(status: 'POSTED');
      await openBillPage(tester, api, _details);
      await tap(tester, find.byTooltip('Open Actions'));

      expect(find.byTooltip('Reverse Bill'), findsOneWidget);
      expect(find.byTooltip('Edit Draft Bill'), findsNothing);
      expect(find.byTooltip('Submit for Approval'), findsNothing);
      expect(find.byTooltip('Reject Bill'), findsNothing);
    });

    testWidgets('leaves out what the user may not do', (tester) async {
      await openBillPage(
        tester,
        FakeBillApi(),
        _details,
        denied: {
          'vendor-bill:update',
          'vendor-bill:submit',
          'vendor-bill:reject',
          'vendor-bill:reverse',
          'vendor-bill:audit-view',
        },
      );

      // Only the match is left, so it is a button of its own.
      expect(find.byTooltip('Open Actions'), findsNothing);
      expect(find.byTooltip('Run Match'), findsOneWidget);
      expect(find.byTooltip('Edit Draft Bill'), findsNothing);
      expect(find.byTooltip('Submit for Approval'), findsNothing);
      expect(find.byTooltip('Reject Bill'), findsNothing);
      expect(find.byTooltip('Audit History'), findsNothing);
    });

    testWidgets('offers no hold without permission', (tester) async {
      final api = FakeBillApi()..bill = billJson(status: 'POSTED');
      await openBillPage(tester, api, _details, denied: {'vendor-bill:hold'});
      await openTab(tester, 'Settlement');

      expect(find.byTooltip('Hold Payment'), findsNothing);
    });

    testWidgets('shows the history', (tester) async {
      final api = FakeBillApi();
      await openBillPage(tester, api, _details);

      await tapFabAction(tester, 'Audit History');

      expect(
        api.callsTo(ApiEndpoints.vendorBillHistoryById(vendorBillId)),
        hasLength(1),
      );
    });

    testWidgets('offers a retry when it cannot load', (tester) async {
      final api = FakeBillApi()..failures[_detailsEndpoint] = 'Not today';
      await openBillPage(tester, api, _details);

      expect(find.text('Not today'), findsOneWidget);
      api.failures.clear();
      await tap(tester, find.text('Retry'));

      expect(find.text('Bill Details'), findsOneWidget);
    });

    testWidgets('shows nothing without permission to view', (tester) async {
      final api = FakeBillApi();
      await openBillPage(tester, api, _details, denied: {'vendor-bill:view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(api.callsTo(_detailsEndpoint), isEmpty);
    });
  });

  group('Run Match', () {
    testWidgets('asks the server and shows the result at once', (tester) async {
      final api = FakeBillApi();
      await openBillPage(tester, api, _details);

      await tapFabAction(tester, 'Run Match');

      expect(
        api.callsTo(ApiEndpoints.vendorBillMatch(vendorBillId)),
        hasLength(1),
      );
      // The sheet's title is the only one: the rows are not in a card of
      // their own.
      expect(find.text('Three-way Match Result'), findsOneWidget);
      expect(find.text('Result'), findsOneWidget);
      expect(find.text('Tolerance'), findsOneWidget);
      expect(find.text('5 %'), findsOneWidget);
      for (final row in [
        'PO Value',
        'Received Value',
        'Invoice Value',
        'Price Variance (total)',
        'Variance: Unit Price',
        'Payable Per PO Terms',
        'Invoice vs PO Terms',
      ]) {
        expect(find.text(row), findsOneWidget, reason: row);
      }
      expect(find.text('2,050'), findsOneWidget);
      expect(find.text('2,300'), findsOneWidget);
      expect(find.text('Matched / Variance / Exception'), findsOneWidget);
      expect(find.text('1 / 1 / 0 of 2'), findsOneWidget);
      // Asking saves nothing.
      expect(api.writes, isEmpty);
    });

    testWidgets('can be run again', (tester) async {
      final api = FakeBillApi();
      await openBillPage(tester, api, _details);

      await tapFabAction(tester, 'Run Match');
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      await tapFabAction(tester, 'Run Match');

      expect(
        api.callsTo(ApiEndpoints.vendorBillMatch(vendorBillId)),
        hasLength(2),
      );
    });

    testWidgets('says so when the server cannot match', (tester) async {
      final api = FakeBillApi()
        ..failures[ApiEndpoints.vendorBillMatch(vendorBillId)] =
            'No receipts to match.';
      await openBillPage(tester, api, _details);
      await tap(tester, find.byTooltip('Open Actions'));

      await _tapForToast(tester, find.byTooltip('Run Match'));

      expect(find.text('No receipts to match.'), findsOneWidget);
      expect(find.text('Tolerance'), findsNothing);
      await settleToasts(tester);
    });
  });

  group('Bill actions', () {
    testWidgets('submits for approval after asking', (tester) async {
      final api = FakeBillApi();
      await openBillPage(tester, api, _details);

      await tapFabAction(tester, 'Submit for Approval');
      await _confirm(tester, 'Cancel');
      expect(api.writes, isEmpty);

      await tapFabAction(tester, 'Submit for Approval');
      await _tapForToast(tester, _confirmButton('Submit for Approval'));

      expect(
        api.writes.single.endpoint,
        ApiEndpoints.vendorBillSubmit(vendorBillId),
      );
      expect(find.text('Vendor Bill submitted for approval.'), findsOneWidget);
      // The bill is read again.
      expect(api.callsTo(_detailsEndpoint), hasLength(2));
      await settleToasts(tester);
    });

    testWidgets('keeps the page when a submit is refused', (tester) async {
      final api = FakeBillApi()
        ..failures[ApiEndpoints.vendorBillSubmit(vendorBillId)] =
            'Resolve the exception lines first.';
      await openBillPage(tester, api, _details);

      await tapFabAction(tester, 'Submit for Approval');
      await _tapForToast(tester, _confirmButton('Submit for Approval'));

      expect(find.text('Resolve the exception lines first.'), findsOneWidget);
      expect(api.callsTo(_detailsEndpoint), hasLength(1));
      await settleToasts(tester);
    });

    testWidgets('rejects with a reason', (tester) async {
      final api = FakeBillApi();
      await openBillPage(tester, api, _details);
      await tapFabAction(tester, 'Reject Bill');

      expect(find.text('Reject TCL-BILL-261210-0001'), findsOneWidget);
      await _enter(tester, 'Rejection Reason', 'Wrong supplier');
      await _tapForToast(
        tester,
        find.widgetWithText(ElevatedButton, 'Reject Bill'),
      );

      expect(
        api.writes.single.endpoint,
        ApiEndpoints.vendorBillReject(vendorBillId),
      );
      expect(_body(api), {'rejection_reason': 'Wrong supplier'});
      expect(api.callsTo(_detailsEndpoint), hasLength(2));
      await settleToasts(tester);
    });

    testWidgets('does not reject without a reason', (tester) async {
      final api = FakeBillApi();
      await openBillPage(tester, api, _details);
      await tapFabAction(tester, 'Reject Bill');

      await _expectRefused(
        tester,
        api,
        'Reject Bill',
        'rejection_reason is required.',
      );
    });

    testWidgets('reverses with the date and an optional reason', (
      tester,
    ) async {
      final api = FakeBillApi()..bill = billJson(status: 'POSTED');
      await openBillPage(tester, api, _details);
      await tapFabAction(tester, 'Reverse Bill');

      expect(find.text('Reverse TCL-BILL-261210-0001'), findsOneWidget);
      expect(_field('Reversal Date'), findsOneWidget);
      await _enter(tester, 'Reversal Reason', 'Duplicate invoice');
      await _tapForToast(
        tester,
        find.widgetWithText(ElevatedButton, 'Reverse Bill'),
      );

      expect(
        api.writes.single.endpoint,
        ApiEndpoints.vendorBillReverse(vendorBillId),
      );
      expect(_body(api)['reason'], 'Duplicate invoice');
      expect(
        _body(api)['reversal_date'],
        matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')),
      );
      await settleToasts(tester);
    });

    testWidgets('reverses with no reason at all', (tester) async {
      final api = FakeBillApi()..bill = billJson(status: 'POSTED');
      await openBillPage(tester, api, _details);
      await tapFabAction(tester, 'Reverse Bill');

      await _tapForToast(
        tester,
        find.widgetWithText(ElevatedButton, 'Reverse Bill'),
      );

      expect(_body(api)['reason'], '');
      await settleToasts(tester);
    });

    testWidgets('does not reverse without a date', (tester) async {
      final api = FakeBillApi()..bill = billJson(status: 'POSTED');
      await openBillPage(tester, api, _details);
      await tapFabAction(tester, 'Reverse Bill');
      await _clearDate(tester, 'Reversal Date');

      await _expectRefused(
        tester,
        api,
        'Reverse Bill',
        'Reversal Date is required.',
      );
    });

    testWidgets('keeps the sheet when a reversal is refused', (tester) async {
      final api = FakeBillApi()
        ..bill = billJson(status: 'POSTED')
        ..failures[ApiEndpoints.vendorBillReverse(vendorBillId)] =
            'A payment was made.';
      await openBillPage(tester, api, _details);
      await tapFabAction(tester, 'Reverse Bill');

      await _tapForToast(
        tester,
        find.widgetWithText(ElevatedButton, 'Reverse Bill'),
      );

      expect(find.text('A payment was made.'), findsOneWidget);
      expect(find.text('Reverse TCL-BILL-261210-0001'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('holds payment with a reason', (tester) async {
      final api = FakeBillApi()..bill = billJson(status: 'POSTED');
      await openBillPage(tester, api, _details);
      await openTab(tester, 'Settlement');
      await tap(tester, find.byTooltip('Hold Payment'));

      expect(find.text('Hold Payment of TCL-BILL-261210-0001'), findsOneWidget);
      await _enter(tester, 'Reason To Hold', 'Disputed delivery');
      await _tapForToast(
        tester,
        find.widgetWithText(ElevatedButton, 'Hold Payment'),
      );

      expect(
        api.writes.single.endpoint,
        ApiEndpoints.vendorBillPaymentHold(vendorBillId),
      );
      expect(_body(api), {'hold': true, 'reason': 'Disputed delivery'});
      expect(find.text('Bill put on payment hold.'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('does not hold without a reason', (tester) async {
      final api = FakeBillApi()..bill = billJson(status: 'POSTED');
      await openBillPage(tester, api, _details);
      await openTab(tester, 'Settlement');
      await tap(tester, find.byTooltip('Hold Payment'));

      await _expectRefused(
        tester,
        api,
        'Hold Payment',
        'A reason is required to hold a bill.',
      );
    });

    testWidgets('releases a hold after asking', (tester) async {
      final api = FakeBillApi()..bill = billJson(status: 'POSTED', hold: true);
      await openBillPage(tester, api, _details);
      await openTab(tester, 'Settlement');

      await tap(tester, find.byTooltip('Release Payment Hold'));
      await _confirm(tester, 'Cancel');
      expect(api.writes, isEmpty);

      await tap(tester, find.byTooltip('Release Payment Hold'));
      await _tapForToast(tester, _confirmButton('Release Hold'));

      expect(_body(api)['hold'], false);
      expect(find.text('Payment hold released.'), findsOneWidget);
      await settleToasts(tester);
    });
  });

  group('Create Vendor Bill', () {
    testWidgets('starts on the details, with the invoice dated today', (
      tester,
    ) async {
      await _openCreate(tester, FakeBillApi());

      expect(find.text('New Vendor Bill'), findsOneWidget);
      expect(find.text('Select a supplier first'), findsOneWidget);
      expect(find.text('Goods (clears GR-IR / supplier AP)'), findsOneWidget);
      expect(find.textContaining('GRN Lines'), findsOneWidget);
      expect(find.textContaining('Adjustments'), findsOneWidget);
    });

    testWidgets('offers the suppliers of the chosen company', (tester) async {
      final api = FakeBillApi();
      await _openCreate(tester, api);

      await tap(tester, _picker('Supplier').last);

      expect(find.text('Delta Traders'), findsWidgets);
      expect(find.text('Omega Supplies'), findsWidgets);
      expect(
        api
            .callsTo(ApiEndpoints.vendorBillLookupSuppliers)
            .last
            .query['company_id'],
        otherCompanyId,
      );
    });

    testWidgets('offers the orders with something left to bill', (
      tester,
    ) async {
      final api = FakeBillApi();
      await _openCreate(tester, api);
      await _pickSupplier(tester, 'Delta Traders');

      expect(
        api
            .callsTo(ApiEndpoints.vendorBillBillableGrns)
            .single
            .query['supplier'],
        '31',
      );
      await tap(tester, find.text('Select a PO…'));
      expect(find.text('PO-2026-0041'), findsWidgets);
      expect(find.text('PO-2026-0042'), findsWidgets);
    });

    testWidgets('says when a supplier has nothing left to bill', (
      tester,
    ) async {
      await _openCreate(tester, FakeBillApi());
      await _pickSupplier(tester, 'Omega Supplies');

      expect(find.text('Nothing left to bill'), findsOneWidget);
    });

    testWidgets('lists the lines of the chosen order only', (tester) async {
      await _openCreate(tester, FakeBillApi());
      await _fillHeader(tester);
      await _formTab(tester, 'GRN Lines');

      expect(find.text('Steel Rod 12mm'), findsOneWidget);
      expect(find.text('Cement 50kg'), findsOneWidget);
      expect(find.text('Paint 5L'), findsNothing);
      expect(find.textContaining('available 10'), findsOneWidget);
      // None is billed until it is ticked.
      expect(find.textContaining('est. before tax'), findsOneWidget);
    });

    testWidgets('asks for a PO before listing lines', (tester) async {
      await _openCreate(tester, FakeBillApi());
      await _formTab(tester, 'GRN Lines');

      expect(
        find.text('Select a purchase order to list its received goods.'),
        findsOneWidget,
      );
    });

    testWidgets('ticks a line and estimates the bill before tax', (
      tester,
    ) async {
      await _openCreate(tester, FakeBillApi());
      await _fillHeader(tester);
      await _formTab(tester, 'GRN Lines');

      await tap(tester, find.byType(Checkbox).first);
      expect(find.text('1 line · est. before tax'), findsOneWidget);
      // 10 x 100, less the PO's discount share of 50, plus the freight of 100.
      expect(find.text('1,050'), findsOneWidget);

      await tap(tester, find.text('Select All'));
      expect(find.text('2 lines · est. before tax'), findsOneWidget);
      expect(find.text('1,850'), findsOneWidget);

      await tap(tester, find.text('Unselect All'));
      expect(find.text('0 lines · est. before tax'), findsOneWidget);
    });

    testWidgets('follows the quantity and the price typed', (tester) async {
      await _openCreate(tester, FakeBillApi());
      await _fillHeader(tester);
      await _formTab(tester, 'GRN Lines');
      await tap(tester, find.text('Select All'));

      await tester.enterText(_field('Bill Qty').first, '5');
      await tester.enterText(_field('Inv. Price').first, '110');
      await tester.pumpAndSettle();

      // 5 x 110 + 4 x 200, less 25 of discount, plus 50 of freight.
      expect(find.text('1,375'), findsOneWidget);
    });

    testWidgets('lists the PO charges of the lines ticked', (tester) async {
      await _openCreate(tester, FakeBillApi());
      await _fillHeader(tester);
      await _formTab(tester, 'Adjustments');
      expect(
        find.text(
          'The PO has no charges or deductions for the lines being billed.',
        ),
        findsOneWidget,
      );

      await _formTab(tester, 'GRN Lines');
      await tap(tester, find.byType(Checkbox).first);
      await _formTab(tester, 'Adjustments');

      expect(find.text('+ Freight'), findsOneWidget);
    });

    testWidgets('needs a supplier', (tester) async {
      final api = FakeBillApi();
      await _openCreate(tester, api);

      await _expectRefused(tester, api, 'Create Draft', 'Select a supplier.');
    });

    testWidgets('needs a purchase order', (tester) async {
      final api = FakeBillApi();
      await _openCreate(tester, api);
      await _pickSupplier(tester, 'Delta Traders');

      await _expectRefused(
        tester,
        api,
        'Create Draft',
        'Select a purchase order.',
      );
    });

    testWidgets('needs the supplier\'s invoice number', (tester) async {
      final api = FakeBillApi();
      await _openCreate(tester, api);
      await _pickSupplier(tester, 'Delta Traders');
      await _choose(tester, 'Select a PO…', 'PO-2026-0041');

      await _expectRefused(
        tester,
        api,
        'Create Draft',
        'Supplier invoice no is required.',
      );
    });

    testWidgets('needs an invoice date', (tester) async {
      final api = FakeBillApi();
      await _openCreate(tester, api);
      await _fillHeader(tester);
      await _clearDate(tester, 'Invoice Date');

      await _expectRefused(
        tester,
        api,
        'Create Draft',
        'Supplier invoice date is required.',
      );
    });

    testWidgets('needs an exchange rate above zero', (tester) async {
      final api = FakeBillApi();
      await _openCreate(tester, api);
      await _fillHeader(tester);
      await _enter(tester, 'Exchange Rate', '0');

      await _expectRefused(
        tester,
        api,
        'Create Draft',
        'Exchange rate must be greater than 0.',
      );
    });

    testWidgets('does not take unplanned charges that are not a number', (
      tester,
    ) async {
      final api = FakeBillApi();
      await _openCreate(tester, api);
      await _fillHeader(tester);
      await _enter(tester, 'Unplanned Charges', '1.2.3');

      await _expectRefused(
        tester,
        api,
        'Create Draft',
        'Unplanned charges cannot be negative.',
      );
    });

    testWidgets('needs a line to bill', (tester) async {
      final api = FakeBillApi();
      await _openCreate(tester, api);
      await _fillHeader(tester);

      await _expectRefused(
        tester,
        api,
        'Create Draft',
        'Select at least one GRN line to bill.',
      );
      // It takes the user to the lines.
      expect(find.text('Steel Rod 12mm'), findsOneWidget);
    });

    testWidgets('needs a quantity on every line ticked', (tester) async {
      final api = FakeBillApi();
      await _openCreate(tester, api);
      await _fillHeader(tester);
      await _formTab(tester, 'GRN Lines');
      await tap(tester, find.byType(Checkbox).first);
      await tester.enterText(_field('Bill Qty').first, '0');
      await tester.pumpAndSettle();

      await _expectRefused(
        tester,
        api,
        'Create Draft',
        'Billed quantity must be greater than zero on every selected line.',
      );
    });

    testWidgets('does not take an adjustment that is not a number', (
      tester,
    ) async {
      final api = FakeBillApi();
      await _openCreate(tester, api);
      await _fillHeader(tester);
      await _formTab(tester, 'GRN Lines');
      await tap(tester, find.byType(Checkbox).first);
      await _formTab(tester, 'Adjustments');
      await tester.enterText(_field('Invoiced').first, '1.2.3');
      await tester.pumpAndSettle();

      await _expectRefused(
        tester,
        api,
        'Create Draft',
        'Adjustment amounts must be zero or more.',
      );
    });

    testWidgets('creates the bill and opens it', (tester) async {
      final api = FakeBillApi();
      await _openCreate(tester, api);
      await _fillHeader(tester);
      await _enter(tester, 'Remarks', 'Weekly delivery');
      await _formTab(tester, 'GRN Lines');
      await tap(tester, find.text('Select All'));
      await _formTab(tester, 'Adjustments');
      await tester.enterText(_field('Invoiced').first, '120');
      await tester.pumpAndSettle();

      await _tapForToast(
        tester,
        find.widgetWithText(ElevatedButton, 'Create Draft'),
      );

      expect(api.writes.single.method, 'POST');
      expect(api.writes.single.endpoint, ApiEndpoints.vendorBillCreate);
      final body = _body(api);
      expect(body['purchase_order'], 'po41');
      expect(body['supplier'], '31');
      expect(body['bill_type'], 'GOODS');
      expect(body['supplier_invoice_no'], 'INV-77');
      expect(
        body['supplier_invoice_date'],
        matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')),
      );
      expect(body['remarks'], 'Weekly delivery');
      expect(body['other_charges'], 0);
      final lines = body['line_items'] as List;
      expect(lines, hasLength(2));
      expect(lines.first['grn_line'], 'gl1');
      expect(lines.first['billed_quantity'], 10);
      expect(lines.first['invoice_unit_price'], 100);
      expect(lines.last['grn_line'], 'gl2');
      expect(lines.last['billed_quantity'], 4);
      final adjustments = body['adjustments'] as List;
      expect(adjustments.single['po_adjustment'], 'adj9');
      expect(adjustments.single['amount'], 120);
      expect(find.text('Vendor Bill created'), findsOneWidget);
      // The new bill's page opens.
      await settleToasts(tester);
      expect(
        find.textContaining('opened ${AppRoutes.vendorBillDetails}'),
        findsOneWidget,
      );
    });

    testWidgets('sends only what is typed over the PO\'s figures', (
      tester,
    ) async {
      final api = FakeBillApi();
      await _openCreate(tester, api);
      await _fillHeader(tester);
      await _formTab(tester, 'GRN Lines');
      await tap(tester, find.byType(Checkbox).first);

      await _tapForToast(
        tester,
        find.widgetWithText(ElevatedButton, 'Create Draft'),
      );

      final line = (_body(api)['line_items'] as List).single as Map;
      // Discount, VAT and AIT follow the PO unless typed.
      expect(line.containsKey('discount_amount'), isFalse);
      expect(line.containsKey('vat_percentage'), isFalse);
      expect(line.containsKey('ait_percentage'), isFalse);
      expect(_body(api)['adjustments'], anyOf(isNull, isEmpty));
      await settleToasts(tester);
    });

    testWidgets('keeps the form when the server refuses', (tester) async {
      final api = FakeBillApi()
        ..failures[ApiEndpoints.vendorBillCreate] = 'Invoice already billed.';
      await _openCreate(tester, api);
      await _fillHeader(tester);
      await _formTab(tester, 'GRN Lines');
      await tap(tester, find.byType(Checkbox).first);

      await _tapForToast(
        tester,
        find.widgetWithText(ElevatedButton, 'Create Draft'),
      );

      expect(find.text('Invoice already billed.'), findsOneWidget);
      expect(find.text('New Vendor Bill'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('says so when the billable lines cannot be read', (
      tester,
    ) async {
      final api = FakeBillApi()
        ..failures[ApiEndpoints.vendorBillBillableGrns] = 'Receipts are down';
      await _openCreate(tester, api);
      await _pickSupplier(tester, 'Delta Traders');
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.text('Nothing left to bill'), findsOneWidget);
      await settleToasts(tester);
    });
  });

  group('Edit Vendor Bill', () {
    testWidgets('starts from the bill as it is', (tester) async {
      final api = FakeBillApi();
      await _openEdit(tester, api);

      expect(
        find.text('Edit Vendor Bill TCL-BILL-261210-0001'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<EditableText>(_field('Supplier Invoice No'))
            .controller
            .text,
        'SUP-INV-100',
      );
      expect(find.text('10 Dec 2026'), findsWidgets);
      await _formTab(tester, 'Lines');
      expect(find.text('#1 Steel Rod 12mm'), findsOneWidget);
      expect(find.text('#2 Cement 50kg'), findsOneWidget);
      expect(
        find.textContaining('reject this draft and raise a new bill'),
        findsOneWidget,
      );
      await _formTab(tester, 'Adjustments');
      expect(find.text('+ Freight'), findsOneWidget);
    });

    testWidgets('says nothing changed, and sends nothing', (tester) async {
      final api = FakeBillApi();
      await _openEdit(tester, api);

      await _expectRefused(
        tester,
        api,
        'Save Changes',
        'Nothing has changed.',
        confirm: true,
      );
    });

    testWidgets('asks before saving, and sends only what changed', (
      tester,
    ) async {
      final api = FakeBillApi();
      await _openEdit(tester, api);
      await _enter(tester, 'Supplier Invoice No', 'SUP-INV-200');

      await _submit(tester, 'Save Changes');
      await _confirm(tester, 'Cancel');
      expect(api.writes, isEmpty);

      await _submit(tester, 'Save Changes');
      await _tapForToast(tester, _confirmButton('Save'));

      expect(api.writes.single.method, 'PUT');
      expect(
        api.writes.single.endpoint,
        ApiEndpoints.vendorBillUpdate(vendorBillId),
      );
      expect(_body(api), {'supplier_invoice_no': 'SUP-INV-200'});
      expect(find.text('Vendor Bill updated'), findsOneWidget);
      // The page reads the bill again.
      expect(api.callsTo(_detailsEndpoint), hasLength(2));
      await settleToasts(tester);
    });

    testWidgets('changes a line and a PO charge', (tester) async {
      final api = FakeBillApi();
      await _openEdit(tester, api);
      await _formTab(tester, 'Lines');
      await tester.enterText(_field('Bill Qty').first, '8');
      await tester.pumpAndSettle();
      await _formTab(tester, 'Adjustments');
      await tester.enterText(_field('Invoiced').first, '150');
      await tester.pumpAndSettle();

      await _submit(tester, 'Save Changes');
      await _tapForToast(tester, _confirmButton('Save'));

      final body = _body(api);
      final line = (body['line_items'] as List).single as Map;
      expect(line['id'], '101');
      expect(line['billed_quantity'], 8);
      final adjustment = (body['adjustments'] as List).single as Map;
      expect(adjustment['id'], '61');
      expect(adjustment['amount'], 150);
      await settleToasts(tester);
    });

    testWidgets('refuses an empty invoice number', (tester) async {
      final api = FakeBillApi();
      await _openEdit(tester, api);
      await _enter(tester, 'Supplier Invoice No', '');

      await _expectRefused(
        tester,
        api,
        'Save Changes',
        'Supplier invoice no is required.',
        confirm: true,
      );
    });

    testWidgets('refuses a line with no quantity', (tester) async {
      final api = FakeBillApi();
      await _openEdit(tester, api);
      await _formTab(tester, 'Lines');
      await tester.enterText(_field('Bill Qty').first, '0');
      await tester.pumpAndSettle();

      await _expectRefused(
        tester,
        api,
        'Save Changes',
        'Line 1: billed quantity must be greater than zero.',
        confirm: true,
      );
    });

    testWidgets('refuses a PO charge that is not a number', (tester) async {
      final api = FakeBillApi();
      await _openEdit(tester, api);
      await _formTab(tester, 'Adjustments');
      await tester.enterText(_field('Invoiced').first, '1.2.3');
      await tester.pumpAndSettle();

      await _expectRefused(
        tester,
        api,
        'Save Changes',
        'Freight: amount must be zero or more.',
        confirm: true,
      );
    });

    testWidgets('keeps the form when the server refuses', (tester) async {
      final api = FakeBillApi()
        ..failures[ApiEndpoints.vendorBillUpdate(vendorBillId)] =
            'The bill is no longer a draft.';
      await _openEdit(tester, api);
      await _enter(tester, 'Supplier Invoice No', 'SUP-INV-200');

      await _submit(tester, 'Save Changes');
      await _tapForToast(tester, _confirmButton('Save'));

      expect(find.text('The bill is no longer a draft.'), findsOneWidget);
      expect(
        find.text('Edit Vendor Bill TCL-BILL-261210-0001'),
        findsOneWidget,
      );
      await settleToasts(tester);
    });

    testWidgets('is not offered on a bill past draft', (tester) async {
      final api = FakeBillApi()..bill = billJson(status: 'PENDING_APPROVAL');
      await openBillPage(tester, api, _details);

      expect(find.byTooltip('Open Actions'), findsOneWidget);
      await tap(tester, find.byTooltip('Open Actions'));
      expect(find.byTooltip('Edit Draft Bill'), findsNothing);
    });

    testWidgets('reads the bill itself when opened from the list', (
      tester,
    ) async {
      final api = FakeBillApi();
      await openBillPage(tester, api, _list);

      await tap(tester, find.byTooltip('Actions for Delta Traders'));
      await tap(tester, find.text('Edit Draft Bill'));
      await _enter(tester, 'Supplier Invoice No', 'SUP-INV-300');
      await _submit(tester, 'Save Changes');
      await _tapForToast(tester, _confirmButton('Save'));

      expect(
        api.writes.single.endpoint,
        ApiEndpoints.vendorBillUpdate(vendorBillId),
      );
      expect(find.text('Vendor Bill updated'), findsOneWidget);
      // The list is read again.
      expect(api.callsTo(ApiEndpoints.vendorBillList), hasLength(2));
      await settleToasts(tester);
    });
  });
}
