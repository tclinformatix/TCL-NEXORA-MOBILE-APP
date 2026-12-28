import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/procurementManagement/vendor_adjustment_details_screen.dart';
import 'package:nexora/screens/procurementManagement/vendor_adjustment_screen.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/widgets/erp/erp_widgets.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/no_permission.dart';

import '../helpers/asset_setup_fixtures.dart' show otherCompanyId, ownCompanyId;
import '../helpers/requisition_test_app.dart'
    show openTab, settleToasts, tap, tapFabAction;
import '../helpers/vendor_adjustment_fixtures.dart';

const _list = VendorAdjustmentScreen();
const _details = VendorAdjustmentDetailsScreen(id: vendorAdjustmentId);
final _detailsEndpoint = ApiEndpoints.vendorAdjustmentDetails(
  vendorAdjustmentId,
);

const _advanceOption = 'ADV-0001 · Advance · PO PO-2026-0041 · available 1,200';
const _creditOption = 'CR-0007 · AP credit · available 500';
const _billOption = 'TCL-BILL-261210-0001 · 2026-12-10 · available 1,520.5';

Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is CustomTextFormField && (w.label?.startsWith(label) ?? false),
  ),
  matching: find.byType(EditableText),
);

Finder _picker(String label) =>
    find.byWidgetPredicate((w) => w is ErpPickerField && w.label == label);

/// The box that opens [label]'s menu. The middle of the whole picker can fall
/// between the box and the label row, which is as tall as its Clear button.
Finder _pickerBox(String label) =>
    find.descendant(of: _picker(label), matching: find.byType(InputDecorator));

Future<void> _enter(WidgetTester tester, String label, String text) async {
  await tester.enterText(_field(label), text);
  await tester.pumpAndSettle();
}

/// Opens the supplier dropdown and picks [option] from it.
Future<void> _pickSupplier(WidgetTester tester, String option) async {
  await tap(tester, _pickerBox('Supplier').last);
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
  FakeAdjustmentApi api,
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

Map<String, dynamic> _body(FakeAdjustmentApi api) =>
    api.writes.single.data as Map<String, dynamic>;

Future<void> _openCreate(WidgetTester tester, FakeAdjustmentApi api) async {
  await openAdjustmentPage(tester, api, _list);
  await tapFabAction(tester, 'Create Vendor Adjustment');
}

Future<void> _openEdit(WidgetTester tester, FakeAdjustmentApi api) async {
  await openAdjustmentPage(tester, api, _details);
  await tapFabAction(tester, 'Edit Draft');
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

/// Starts a new adjustment for Delta Traders, on the Lines tab.
Future<void> _startLines(WidgetTester tester, FakeAdjustmentApi api) async {
  await _openCreate(tester, api);
  await _pickSupplier(tester, 'Delta Traders');
  await _formTab(tester, 'Lines');
}

/// Fills the first line of the open form with a credit, a bill and an amount.
Future<void> _fillLine(
  WidgetTester tester, {
  String credit = _advanceOption,
  String bill = _billOption,
  String amount = '1000',
  int index = 0,
}) async {
  await tester.ensureVisible(find.text('Select a credit').first);
  await _choose(tester, 'Select a credit', credit);
  await _choose(tester, 'Select a bill', bill);
  await tester.enterText(_field('Amount').at(index), amount);
  await tester.pumpAndSettle();
}

void main() {
  group('Vendor Adjustments list', () {
    testWidgets('shows the adjustments of the company with their status', (
      tester,
    ) async {
      final api = FakeAdjustmentApi()
        ..adjustments = [
          adjustmentRowJson(),
          adjustmentRowJson(
            id: '62',
            adjustmentNo: 'TCL-VADJ-261216-0002',
            status: 'POSTED',
            supplier: 'Omega Supplies',
            total: '820.5',
            suggested: true,
          ),
        ];
      await openAdjustmentPage(tester, api, _list);

      expect(find.text('Vendor Adjustments'), findsOneWidget);
      expect(find.text('TCL-VADJ-261215-0001'), findsOneWidget);
      expect(find.text('Delta Traders'), findsOneWidget);
      expect(find.text('Omega Supplies'), findsOneWidget);
      expect(find.text('Draft'), findsOneWidget);
      expect(find.text('Posted'), findsOneWidget);
      expect(find.text('Suggested by system'), findsOneWidget);
      expect(find.textContaining('1,500', findRichText: true), findsWidgets);
      expect(find.textContaining('820.5', findRichText: true), findsWidgets);
      expect(
        find.textContaining('15 Dec 2026', findRichText: true),
        findsWidgets,
      );
      final query = api.callsTo(ApiEndpoints.vendorAdjustmentList).single.query;
      expect(query['company'], otherCompanyId);
      expect(query['page'], 1);
    });

    testWidgets('lists the companies of the lookup in the drawer', (
      tester,
    ) async {
      final api = FakeAdjustmentApi();
      await openAdjustmentPage(tester, api, _list);
      await tap(tester, find.byTooltip('Filters'));

      expect(find.text('Other Ltd'), findsWidgets);
      expect(
        api.callsTo(ApiEndpoints.vendorAdjustmentLookupCompanies),
        isNotEmpty,
      );
    });

    testWidgets('opens an adjustment', (tester) async {
      await openAdjustmentPage(tester, FakeAdjustmentApi(), _list);

      await tap(tester, find.text('Delta Traders'));

      expect(
        find.textContaining(
          'opened ${AppRoutes.vendorAdjustmentDetails} '
          '(companyId: $otherCompanyId, id: $vendorAdjustmentId)',
        ),
        findsOneWidget,
      );
    });

    testWidgets('filters by everything in the drawer, and clears it', (
      tester,
    ) async {
      final api = FakeAdjustmentApi();
      await openAdjustmentPage(tester, api, _list);
      await tap(tester, find.byTooltip('Filters'));

      await _choose(tester, 'All Statuses', 'Posted');
      await _pickSupplier(tester, 'Delta Traders');
      await tap(tester, _field('From Date'));
      await tap(tester, find.text('OK'));
      await tap(tester, _field('To Date'));
      await tap(tester, find.text('OK'));

      final query = api.callsTo(ApiEndpoints.vendorAdjustmentList).last.query;
      expect(query['status'], 'POSTED');
      expect(query['supplier'], '31');
      expect(query['date_from'], matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
      expect(query['date_to'], matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));

      await tap(tester, find.text('Reset Filters'));
      expect(
        api.callsTo(ApiEndpoints.vendorAdjustmentList).last.query.keys,
        unorderedEquals(['company', 'page', 'page_size']),
      );
    });

    testWidgets('offers every status of the web', (tester) async {
      await openAdjustmentPage(tester, FakeAdjustmentApi(), _list);
      await tap(tester, find.byTooltip('Filters'));

      await tap(tester, find.text('All Statuses'));
      await tester.scrollUntilVisible(
        find.text('Cancelled'),
        100,
        scrollable: find
            .ancestor(
              of: find.text('Draft').last,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      for (final status in [
        'Draft',
        'Submitted',
        'Approved',
        'Posted',
        'Reversed',
        'Rejected',
        'Cancelled',
      ]) {
        expect(find.text(status), findsWidgets, reason: status);
      }
    });

    testWidgets('reads the next page when scrolled to the end', (tester) async {
      final api = FakeAdjustmentApi()..moreAdjustments = true;
      await openAdjustmentPage(tester, api, _list);

      for (var i = 0; i < 4; i++) {
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
        await tester.pump(const Duration(milliseconds: 50));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpAndSettle();

      expect(
        api.callsTo(ApiEndpoints.vendorAdjustmentList).last.query['page'],
        2,
      );
      expect(find.text('Second Page Ltd'), findsOneWidget);
    });

    testWidgets('edits a draft from the card, reading the draft first', (
      tester,
    ) async {
      final api = FakeAdjustmentApi();
      await openAdjustmentPage(tester, api, _list);

      await tap(tester, find.byTooltip('Actions for Delta Traders'));
      await tap(tester, find.text('Edit Draft'));

      expect(find.text('Edit TCL-VADJ-261215-0001'), findsOneWidget);
      expect(api.callsTo(_detailsEndpoint), hasLength(1));
    });

    testWidgets('saves a draft changed from the card and reads the list', (
      tester,
    ) async {
      final api = FakeAdjustmentApi();
      await openAdjustmentPage(tester, api, _list);

      await tap(tester, find.byTooltip('Actions for Delta Traders'));
      await tap(tester, find.text('Edit Draft'));
      await _enter(tester, 'Narration', 'Changed');
      await _tapForToast(
        tester,
        find.widgetWithText(ElevatedButton, 'Save Changes'),
      );

      expect(api.writes.single.method, 'POST');
      expect(
        api.writes.single.endpoint,
        ApiEndpoints.vendorAdjustmentUpdate(vendorAdjustmentId),
      );
      expect(find.text('Vendor Adjustment updated.'), findsOneWidget);
      expect(api.callsTo(ApiEndpoints.vendorAdjustmentList), hasLength(2));
      await settleToasts(tester);
    });

    testWidgets('says so when the draft cannot be read for editing', (
      tester,
    ) async {
      final api = FakeAdjustmentApi()
        ..failures[_detailsEndpoint] = 'Adjustment is gone';
      await openAdjustmentPage(tester, api, _list);

      await tap(tester, find.byTooltip('Actions for Delta Traders'));
      await tester.tap(find.text('Edit Draft'));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(find.text('Adjustment is gone'), findsOneWidget);
      expect(find.text('Edit TCL-VADJ-261215-0001'), findsNothing);
      await settleToasts(tester);
    });

    testWidgets('only offers history for an adjustment past draft', (
      tester,
    ) async {
      final api = FakeAdjustmentApi()
        ..adjustments = [adjustmentRowJson(status: 'POSTED')];
      await openAdjustmentPage(tester, api, _list);

      await tap(tester, find.byTooltip('Actions for Delta Traders'));

      expect(find.text('Edit Draft'), findsNothing);
      expect(find.text('View History'), findsOneWidget);
    });

    testWidgets("shows an adjustment's history", (tester) async {
      final api = FakeAdjustmentApi();
      await openAdjustmentPage(tester, api, _list);

      await tap(tester, find.byTooltip('Actions for Delta Traders'));
      await tap(tester, find.text('View History'));

      expect(
        api.callsTo(
          ApiEndpoints.vendorAdjustmentHistoryById(vendorAdjustmentId),
        ),
        hasLength(1),
      );
    });

    testWidgets('has no history of every change: the server has none', (
      tester,
    ) async {
      await openAdjustmentPage(tester, FakeAdjustmentApi(), _list);

      expect(find.byTooltip('Feature Audit History'), findsNothing);
      // Creating is the only action, so it is a button of its own.
      expect(find.byTooltip('Create Vendor Adjustment'), findsOneWidget);
      expect(find.byTooltip('Open Actions'), findsNothing);
    });

    testWidgets('says so when there are none', (tester) async {
      await openAdjustmentPage(
        tester,
        FakeAdjustmentApi()..adjustments = [],
        _list,
      );

      expect(find.text('No Vendor Adjustments found.'), findsOneWidget);
    });

    testWidgets('offers a retry when the list fails', (tester) async {
      final api = FakeAdjustmentApi()
        ..failures[ApiEndpoints.vendorAdjustmentList] = 'ERP is down';
      await openAdjustmentPage(tester, api, _list);

      expect(find.text('ERP is down'), findsOneWidget);
      api.failures.clear();
      await tap(tester, find.text('Retry'));

      expect(find.text('Delta Traders'), findsOneWidget);
    });

    testWidgets('reads an ERP without the utils refactor', (tester) async {
      await openAdjustmentPage(tester, FakeAdjustmentApi(legacy: true), _list);

      expect(find.text('Delta Traders'), findsOneWidget);
    });

    testWidgets('shows nothing without permission to view', (tester) async {
      final api = FakeAdjustmentApi();
      await openAdjustmentPage(
        tester,
        api,
        _list,
        denied: {'vendor-adjustment:view'},
      );

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(api.callsTo(ApiEndpoints.vendorAdjustmentList), isEmpty);
    });

    testWidgets('leaves out what the user may not do', (tester) async {
      await openAdjustmentPage(
        tester,
        FakeAdjustmentApi(),
        _list,
        denied: {'vendor-adjustment:create', 'vendor-adjustment:audit-view'},
      );

      expect(find.byType(ExpandableFab), findsNothing);
      expect(find.byTooltip('Create Vendor Adjustment'), findsNothing);
      expect(find.byTooltip('Actions for Delta Traders'), findsNothing);
    });
  });

  group('Vendor Adjustment page', () {
    testWidgets('shows the adjustment, its amounts and its record', (
      tester,
    ) async {
      final api = FakeAdjustmentApi();
      await openAdjustmentPage(tester, api, _details);

      expect(find.text('TCL-VADJ-261215-0001'), findsWidgets);
      expect(find.text('Delta Traders'), findsWidgets);
      for (final title in ['Adjustment', 'Amounts', 'Narration', 'Record']) {
        expect(find.text(title), findsOneWidget, reason: title);
      }
      expect(find.text('Draft'), findsOneWidget);
      expect(find.text('15 Dec 2026'), findsOneWidget);
      expect(find.text('Manual adjustment'), findsOneWidget);
      expect(find.text('Use the advance paid on the PO'), findsOneWidget);
      // What the two lines add up to.
      expect(find.text('1,500\n2 allocation lines'), findsOneWidget);
      expect(find.text('1,450\nReduces open bill payables'), findsOneWidget);
      expect(find.text('50\nPrevents double AIT withholding'), findsOneWidget);
      expect(api.callsTo(_detailsEndpoint), hasLength(1));
    });

    testWidgets('says when the system suggested it', (tester) async {
      final api = FakeAdjustmentApi()
        ..adjustment = adjustmentJson(suggested: true);
      await openAdjustmentPage(tester, api, _details);

      expect(find.text('Suggested by system'), findsOneWidget);
    });

    testWidgets('says where a posted adjustment was booked', (tester) async {
      final api = FakeAdjustmentApi()
        ..adjustment = adjustmentJson(
          status: 'POSTED',
          journalEntryNo: 'JV-99',
        );
      await openAdjustmentPage(tester, api, _details);

      expect(find.text('Posted'), findsOneWidget);
      expect(find.text('JV-99'), findsOneWidget);
      expect(find.text('Posted At'), findsOneWidget);
    });

    testWidgets('opens the voucher it was booked in', (tester) async {
      final api = FakeAdjustmentApi()
        ..adjustment = adjustmentJson(
          status: 'POSTED',
          journalEntryNo: 'JV-99',
        );
      await openAdjustmentPage(tester, api, _details);

      await tap(tester, find.text('Open Voucher'));

      expect(
        find.textContaining('opened ${AppRoutes.accountingVoucherDetails}'),
        findsOneWidget,
      );
      expect(find.textContaining('88'), findsOneWidget);
    });

    testWidgets('has no voucher link without a voucher or its permission', (
      tester,
    ) async {
      await openAdjustmentPage(
        tester,
        FakeAdjustmentApi()..adjustment = adjustmentJson(status: 'POSTED'),
        _details,
      );
      expect(find.text('Open Voucher'), findsNothing);

      await openAdjustmentPage(
        tester,
        FakeAdjustmentApi()
          ..adjustment = adjustmentJson(
            status: 'POSTED',
            journalEntryNo: 'JV-99',
          ),
        _details,
        denied: {'voucher-management:view'},
      );
      expect(find.text('Open Voucher'), findsNothing);
    });

    testWidgets('says a posted adjustment with no voucher moved no money', (
      tester,
    ) async {
      final api = FakeAdjustmentApi()
        ..adjustment = adjustmentJson(status: 'POSTED');
      await openAdjustmentPage(tester, api, _details);

      expect(
        find.text('No GL movement (AP credit on same cost center)'),
        findsOneWidget,
      );
    });

    testWidgets('gives the reason an adjustment was rejected', (tester) async {
      final api = FakeAdjustmentApi()
        ..adjustment = adjustmentJson(
          status: 'REJECTED',
          rejectionReason: 'Wrong bill',
        );
      await openAdjustmentPage(tester, api, _details);

      expect(find.text('Rejection Reason'), findsOneWidget);
      expect(find.text('Wrong bill'), findsOneWidget);
    });

    testWidgets('shows each line with its credit, its bill and its split', (
      tester,
    ) async {
      await openAdjustmentPage(tester, FakeAdjustmentApi(), _details);
      await openTab(tester, 'Lines');

      expect(find.text('ADV-0001'), findsOneWidget);
      expect(find.text('CR-0007'), findsOneWidget);
      expect(find.text('Advance'), findsOneWidget);
      expect(find.text('AP credit'), findsOneWidget);
      expect(find.text('#1'), findsOneWidget);
      expect(find.text('#2'), findsOneWidget);
      expect(
        find.textContaining('TCL-BILL-261210-0001', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.textContaining('SUP-INV-100', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.textContaining('PO-2026-0041', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('Totals'), findsOneWidget);
      expect(find.text('Total Credit Used'), findsOneWidget);
      expect(find.text('Total AP Settled'), findsOneWidget);
      expect(find.text('1,500'), findsOneWidget);
      expect(find.text('1,450'), findsOneWidget);
    });

    testWidgets('opens the bill of a line', (tester) async {
      await openAdjustmentPage(tester, FakeAdjustmentApi(), _details);
      await openTab(tester, 'Lines');

      await tap(tester, find.text('ADV-0001'));

      expect(
        find.textContaining(
          'opened ${AppRoutes.vendorBillDetails} '
          '(companyId: $ownCompanyId, id: 7)',
        ),
        findsOneWidget,
      );
    });

    testWidgets('says an adjustment has no lines', (tester) async {
      final api = FakeAdjustmentApi()
        ..adjustment = {...adjustmentJson(), 'lines': <Object>[]};
      await openAdjustmentPage(tester, api, _details);
      await openTab(tester, 'Lines');

      expect(find.text('No adjustment lines.'), findsOneWidget);
    });

    testWidgets('shows the steps it went through', (tester) async {
      final api = FakeAdjustmentApi()
        ..adjustment = adjustmentJson(status: 'APPROVED');
      await openAdjustmentPage(tester, api, _details);
      await openTab(tester, 'Status History');

      expect(find.text('Draft'), findsWidgets);
      expect(find.text('Draft → Approved'), findsOneWidget);
      expect(find.text('Moved on'), findsOneWidget);
      expect(find.text('Approved'), findsWidgets);
    });

    testWidgets('says no step is recorded', (tester) async {
      final api = FakeAdjustmentApi()
        ..adjustment = {...adjustmentJson(), 'status_history': <Object>[]};
      await openAdjustmentPage(tester, api, _details);
      await openTab(tester, 'Status History');

      expect(find.text('No status transitions recorded.'), findsOneWidget);
    });

    testWidgets('offers the actions of a draft', (tester) async {
      await openAdjustmentPage(tester, FakeAdjustmentApi(), _details);
      await tap(tester, find.byTooltip('Open Actions'));

      for (final action in [
        'Audit History',
        'Edit Draft',
        'Submit for Approval',
        'Cancel Adjustment',
      ]) {
        expect(find.byTooltip(action), findsOneWidget, reason: action);
      }
      for (final action in [
        'Approve Adjustment',
        'Post to Ledger',
        'Reject Adjustment',
        'Reverse Adjustment',
      ]) {
        expect(find.byTooltip(action), findsNothing, reason: action);
      }
    });

    testWidgets('offers the actions of a submitted adjustment', (tester) async {
      final api = FakeAdjustmentApi()
        ..adjustment = adjustmentJson(status: 'SUBMITTED');
      await openAdjustmentPage(tester, api, _details);
      await tap(tester, find.byTooltip('Open Actions'));

      for (final action in [
        'Approve Adjustment',
        'Reject Adjustment',
        'Cancel Adjustment',
      ]) {
        expect(find.byTooltip(action), findsOneWidget, reason: action);
      }
      for (final action in [
        'Edit Draft',
        'Submit for Approval',
        'Post to Ledger',
        'Reverse Adjustment',
      ]) {
        expect(find.byTooltip(action), findsNothing, reason: action);
      }
    });

    testWidgets('offers the actions of an approved adjustment', (tester) async {
      final api = FakeAdjustmentApi()
        ..adjustment = adjustmentJson(status: 'APPROVED');
      await openAdjustmentPage(tester, api, _details);
      await tap(tester, find.byTooltip('Open Actions'));

      for (final action in [
        'Post to Ledger',
        'Reject Adjustment',
        'Cancel Adjustment',
      ]) {
        expect(find.byTooltip(action), findsOneWidget, reason: action);
      }
      expect(find.byTooltip('Approve Adjustment'), findsNothing);
    });

    testWidgets('offers only a reversal on a posted adjustment', (
      tester,
    ) async {
      final api = FakeAdjustmentApi()
        ..adjustment = adjustmentJson(status: 'POSTED');
      await openAdjustmentPage(tester, api, _details);
      await tap(tester, find.byTooltip('Open Actions'));

      expect(find.byTooltip('Reverse Adjustment'), findsOneWidget);
      expect(find.byTooltip('Cancel Adjustment'), findsNothing);
      expect(find.byTooltip('Edit Draft'), findsNothing);
      expect(find.byTooltip('Post to Ledger'), findsNothing);
    });

    testWidgets('offers nothing but history once it is over', (tester) async {
      for (final status in ['REJECTED', 'CANCELLED', 'REVERSED']) {
        final api = FakeAdjustmentApi()
          ..adjustment = adjustmentJson(status: status);
        await openAdjustmentPage(tester, api, _details);

        // History is the only action, so it is a button of its own.
        expect(find.byTooltip('Open Actions'), findsNothing, reason: status);
        expect(find.byTooltip('Audit History'), findsOneWidget, reason: status);
      }
    });

    testWidgets('leaves the decision to the signatories when there are some', (
      tester,
    ) async {
      final api = FakeAdjustmentApi()
        ..adjustment = adjustmentJson(status: 'SUBMITTED', signatories: true);
      await openAdjustmentPage(tester, api, _details);
      await tap(tester, find.byTooltip('Open Actions'));

      expect(find.byTooltip('Approve Adjustment'), findsNothing);
      expect(find.byTooltip('Reject Adjustment'), findsNothing);
      expect(find.byTooltip('Cancel Adjustment'), findsOneWidget);
      expect(find.byTooltip('Signatories'), findsOneWidget);
    });

    testWidgets('keeps the submit for the signatories too', (tester) async {
      final api = FakeAdjustmentApi()
        ..adjustment = adjustmentJson(signatories: true);
      await openAdjustmentPage(tester, api, _details);
      await tap(tester, find.byTooltip('Open Actions'));

      expect(find.byTooltip('Submit for Approval'), findsNothing);
      expect(find.byTooltip('Edit Draft'), findsOneWidget);
    });

    testWidgets('is approved from the signatories', (tester) async {
      final api = FakeAdjustmentApi()
        ..adjustment = adjustmentJson(status: 'SUBMITTED', signatories: true);
      await openAdjustmentPage(tester, api, _details);

      await tap(tester, find.byTooltip('Signatories'));
      expect(find.text('Vendor Adjustment Signatories'), findsOneWidget);
      expect(find.textContaining('Karim Mia'), findsWidgets);
      await tap(tester, find.text('Approve'));
      await _confirm(tester, 'Approve');

      expect(api.writes.single.endpoint, ApiEndpoints.erpSignatoryApprove('5'));
      await settleToasts(tester);
    });

    testWidgets('leaves out what the user may not do', (tester) async {
      final api = FakeAdjustmentApi()
        ..adjustment = adjustmentJson(status: 'APPROVED');
      await openAdjustmentPage(
        tester,
        api,
        _details,
        denied: {
          'vendor-adjustment:create',
          'vendor-adjustment:submit',
          'vendor-adjustment:approve',
          'vendor-adjustment:reject',
          'vendor-adjustment:cancel',
          'vendor-adjustment:post',
          'vendor-adjustment:reverse',
          'vendor-adjustment:audit-view',
        },
      );

      expect(find.byType(ExpandableFab), findsNothing);
      expect(find.byTooltip('Open Actions'), findsNothing);
      for (final action in [
        'Post to Ledger',
        'Reject Adjustment',
        'Cancel Adjustment',
        'Audit History',
      ]) {
        expect(find.byTooltip(action), findsNothing, reason: action);
      }
    });

    testWidgets('does not offer a post without permission to post', (
      tester,
    ) async {
      final api = FakeAdjustmentApi()
        ..adjustment = adjustmentJson(status: 'APPROVED');
      await openAdjustmentPage(
        tester,
        api,
        _details,
        denied: {'vendor-adjustment:post'},
      );
      await tap(tester, find.byTooltip('Open Actions'));

      expect(find.byTooltip('Post to Ledger'), findsNothing);
      expect(find.byTooltip('Reject Adjustment'), findsOneWidget);
    });

    testWidgets('shows the history', (tester) async {
      final api = FakeAdjustmentApi();
      await openAdjustmentPage(tester, api, _details);

      await tapFabAction(tester, 'Audit History');

      expect(
        api.callsTo(
          ApiEndpoints.vendorAdjustmentHistoryById(vendorAdjustmentId),
        ),
        hasLength(1),
      );
    });

    testWidgets('offers a retry when it cannot load', (tester) async {
      final api = FakeAdjustmentApi()
        ..failures[_detailsEndpoint] = 'ERP is down';
      await openAdjustmentPage(tester, api, _details);

      expect(find.text('ERP is down'), findsOneWidget);
      api.failures.clear();
      await tap(tester, find.text('Retry'));

      expect(find.text('Delta Traders'), findsWidgets);
    });

    testWidgets('shows nothing without permission to view', (tester) async {
      final api = FakeAdjustmentApi();
      await openAdjustmentPage(
        tester,
        api,
        _details,
        denied: {'vendor-adjustment:view'},
      );

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(api.callsTo(_detailsEndpoint), isEmpty);
    });
  });

  group('Vendor Adjustment actions', () {
    testWidgets('submits after asking', (tester) async {
      final api = FakeAdjustmentApi();
      await openAdjustmentPage(tester, api, _details);

      await tapFabAction(tester, 'Submit for Approval');
      expect(
        find.text(
          'Submit this adjustment for approval? The approver must be '
          'someone other than you.',
        ),
        findsOneWidget,
      );
      await _confirm(tester, 'Cancel');
      expect(api.writes, isEmpty);

      await tapFabAction(tester, 'Submit for Approval');
      await _tapForToast(tester, _confirmButton('Submit'));

      expect(api.writes.single.method, 'POST');
      expect(
        api.writes.single.endpoint,
        ApiEndpoints.vendorAdjustmentSubmit(vendorAdjustmentId),
      );
      expect(find.text('Vendor Adjustment submitted.'), findsOneWidget);
      // The adjustment is read again.
      expect(api.callsTo(_detailsEndpoint), hasLength(2));
      await settleToasts(tester);
    });

    testWidgets('keeps the page when a submit is refused', (tester) async {
      final api = FakeAdjustmentApi()
        ..failures[ApiEndpoints.vendorAdjustmentSubmit(vendorAdjustmentId)] =
            'Add at least one line.';
      await openAdjustmentPage(tester, api, _details);

      await tapFabAction(tester, 'Submit for Approval');
      await _tapForToast(tester, _confirmButton('Submit'));

      expect(find.text('Add at least one line.'), findsOneWidget);
      expect(api.callsTo(_detailsEndpoint), hasLength(1));
      await settleToasts(tester);
    });

    testWidgets('approves after asking', (tester) async {
      final api = FakeAdjustmentApi()
        ..adjustment = adjustmentJson(status: 'SUBMITTED');
      await openAdjustmentPage(tester, api, _details);

      await tapFabAction(tester, 'Approve Adjustment');
      await _confirm(tester, 'Cancel');
      expect(api.writes, isEmpty);

      await tapFabAction(tester, 'Approve Adjustment');
      await _tapForToast(tester, _confirmButton('Approve'));

      expect(
        api.writes.single.endpoint,
        ApiEndpoints.vendorAdjustmentApprove(vendorAdjustmentId),
      );
      expect(find.text('Vendor Adjustment approved.'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('says why an approval was refused', (tester) async {
      final api = FakeAdjustmentApi()
        ..adjustment = adjustmentJson(status: 'SUBMITTED')
        ..failures[ApiEndpoints.vendorAdjustmentApprove(vendorAdjustmentId)] =
            'The approver must differ from the submitter.';
      await openAdjustmentPage(tester, api, _details);

      await tapFabAction(tester, 'Approve Adjustment');
      await _tapForToast(tester, _confirmButton('Approve'));

      expect(
        find.text('The approver must differ from the submitter.'),
        findsOneWidget,
      );
      await settleToasts(tester);
    });

    testWidgets('posts after asking', (tester) async {
      final api = FakeAdjustmentApi()
        ..adjustment = adjustmentJson(status: 'APPROVED');
      await openAdjustmentPage(tester, api, _details);

      await tapFabAction(tester, 'Post to Ledger');
      expect(
        find.text(
          'Post this adjustment to the general ledger? It settles the bills '
          'from the advances and cannot be edited afterwards.',
        ),
        findsOneWidget,
      );
      await _confirm(tester, 'Cancel');
      expect(api.writes, isEmpty);

      await tapFabAction(tester, 'Post to Ledger');
      await _tapForToast(tester, _confirmButton('Post'));

      expect(
        api.writes.single.endpoint,
        ApiEndpoints.vendorAdjustmentPost(vendorAdjustmentId),
      );
      expect(find.text('Vendor Adjustment posted.'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('says why a post was refused', (tester) async {
      final api = FakeAdjustmentApi()
        ..adjustment = adjustmentJson(status: 'APPROVED')
        ..failures[ApiEndpoints.vendorAdjustmentPost(vendorAdjustmentId)] =
            'Procurement accounting config is missing.';
      await openAdjustmentPage(tester, api, _details);

      await tapFabAction(tester, 'Post to Ledger');
      await _tapForToast(tester, _confirmButton('Post'));

      expect(
        find.text('Procurement accounting config is missing.'),
        findsOneWidget,
      );
      expect(api.callsTo(_detailsEndpoint), hasLength(1));
      await settleToasts(tester);
    });

    testWidgets('rejects with a reason', (tester) async {
      final api = FakeAdjustmentApi()
        ..adjustment = adjustmentJson(status: 'SUBMITTED');
      await openAdjustmentPage(tester, api, _details);
      await tapFabAction(tester, 'Reject Adjustment');

      expect(find.text('Reject TCL-VADJ-261215-0001'), findsOneWidget);
      expect(
        find.text(
          'Rejecting stops it: it cannot be approved or posted afterwards.',
        ),
        findsOneWidget,
      );
      await _enter(tester, 'Rejection Reason', 'Wrong bill');
      await _tapForToast(
        tester,
        find.widgetWithText(ElevatedButton, 'Reject Adjustment'),
      );

      expect(
        api.writes.single.endpoint,
        ApiEndpoints.vendorAdjustmentReject(vendorAdjustmentId),
      );
      expect(_body(api), {'rejection_reason': 'Wrong bill'});
      expect(find.text('Vendor Adjustment rejected.'), findsOneWidget);
      expect(api.callsTo(_detailsEndpoint), hasLength(2));
      await settleToasts(tester);
    });

    testWidgets('does not reject without a reason', (tester) async {
      final api = FakeAdjustmentApi()
        ..adjustment = adjustmentJson(status: 'SUBMITTED');
      await openAdjustmentPage(tester, api, _details);
      await tapFabAction(tester, 'Reject Adjustment');

      await _expectRefused(
        tester,
        api,
        'Reject Adjustment',
        'Reason is required.',
      );
    });

    testWidgets('cancels with a reason', (tester) async {
      final api = FakeAdjustmentApi();
      await openAdjustmentPage(tester, api, _details);
      await tapFabAction(tester, 'Cancel Adjustment');

      expect(find.text('Cancel TCL-VADJ-261215-0001'), findsOneWidget);
      await _enter(tester, 'Cancellation Reason', 'Not needed');
      await _tapForToast(
        tester,
        find.widgetWithText(ElevatedButton, 'Cancel Adjustment'),
      );

      expect(
        api.writes.single.endpoint,
        ApiEndpoints.vendorAdjustmentCancel(vendorAdjustmentId),
      );
      expect(_body(api), {'reason': 'Not needed'});
      expect(find.text('Vendor Adjustment cancelled.'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('does not cancel without a reason', (tester) async {
      final api = FakeAdjustmentApi();
      await openAdjustmentPage(tester, api, _details);
      await tapFabAction(tester, 'Cancel Adjustment');

      await _expectRefused(
        tester,
        api,
        'Cancel Adjustment',
        'Reason is required.',
      );
    });

    testWidgets('reverses with the date and a reason', (tester) async {
      final api = FakeAdjustmentApi()
        ..adjustment = adjustmentJson(status: 'POSTED');
      await openAdjustmentPage(tester, api, _details);
      await tapFabAction(tester, 'Reverse Adjustment');

      expect(find.text('Reverse TCL-VADJ-261215-0001'), findsOneWidget);
      expect(_field('Reversal Date'), findsOneWidget);
      expect(
        find.text(
          'Posts a mirror voucher and puts the amounts back on the bills and '
          'credits.',
        ),
        findsOneWidget,
      );
      await _enter(tester, 'Reversal Reason', 'Duplicate');
      await _tapForToast(
        tester,
        find.widgetWithText(ElevatedButton, 'Reverse Adjustment'),
      );

      expect(
        api.writes.single.endpoint,
        ApiEndpoints.vendorAdjustmentReverse(vendorAdjustmentId),
      );
      final body = _body(api);
      expect(body['reason'], 'Duplicate');
      expect(body['reversal_date'], matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
      expect(find.text('Vendor Adjustment reversed.'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('does not reverse without a reason', (tester) async {
      final api = FakeAdjustmentApi()
        ..adjustment = adjustmentJson(status: 'POSTED');
      await openAdjustmentPage(tester, api, _details);
      await tapFabAction(tester, 'Reverse Adjustment');

      await _expectRefused(
        tester,
        api,
        'Reverse Adjustment',
        'Reason is required.',
      );
    });

    testWidgets('does not reverse without a date', (tester) async {
      final api = FakeAdjustmentApi()
        ..adjustment = adjustmentJson(status: 'POSTED');
      await openAdjustmentPage(tester, api, _details);
      await tapFabAction(tester, 'Reverse Adjustment');
      await _enter(tester, 'Reversal Reason', 'Duplicate');
      await tap(
        tester,
        find.descendant(
          of: find.byWidgetPredicate(
            (w) =>
                w is CustomTextFormField &&
                (w.label?.startsWith('Reversal Date') ?? false),
          ),
          matching: find.byIcon(Icons.close_rounded),
        ),
      );

      await _expectRefused(
        tester,
        api,
        'Reverse Adjustment',
        'Reversal Date is required.',
      );
    });

    testWidgets('keeps the sheet when a reversal is refused', (tester) async {
      final api = FakeAdjustmentApi()
        ..adjustment = adjustmentJson(status: 'POSTED')
        ..failures[ApiEndpoints.vendorAdjustmentReverse(vendorAdjustmentId)] =
            'A bill was paid since.';
      await openAdjustmentPage(tester, api, _details);
      await tapFabAction(tester, 'Reverse Adjustment');
      await _enter(tester, 'Reversal Reason', 'Duplicate');
      await _tapForToast(
        tester,
        find.widgetWithText(ElevatedButton, 'Reverse Adjustment'),
      );

      expect(find.text('A bill was paid since.'), findsOneWidget);
      expect(find.text('Reverse TCL-VADJ-261215-0001'), findsOneWidget);
      await settleToasts(tester);
    });
  });

  group('New Vendor Adjustment form', () {
    testWidgets('starts on the details, dated today', (tester) async {
      await _openCreate(tester, FakeAdjustmentApi());

      expect(find.text('New Vendor Adjustment'), findsOneWidget);
      expect(
        find.textContaining('Uses advances already paid', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.text('Suppliers holding an advance or credit'),
        findsOneWidget,
      );
      expect(find.textContaining('Open Bills'), findsOneWidget);
      expect(find.textContaining('Lines'), findsOneWidget);
      expect(find.text('Total used'), findsOneWidget);
      expect(find.text('0'), findsOneWidget);
      expect(find.text('Create Draft'), findsOneWidget);
    });

    testWidgets('offers the suppliers of the chosen company', (tester) async {
      final api = FakeAdjustmentApi();
      await _openCreate(tester, api);

      await tap(tester, _pickerBox('Supplier').last);

      expect(find.text('Delta Traders'), findsWidgets);
      expect(find.text('Omega Supplies'), findsWidgets);
      expect(
        api
            .callsTo(ApiEndpoints.vendorAdjustmentLookupSuppliers)
            .last
            .query['company_id'],
        otherCompanyId,
      );
    });

    testWidgets('reads what the supplier holds and owes', (tester) async {
      final api = FakeAdjustmentApi();
      await _openCreate(tester, api);
      await _pickSupplier(tester, 'Delta Traders');

      final credits = api
          .callsTo(ApiEndpoints.vendorAdjustmentLookupOpenCredits)
          .single
          .query;
      final bills = api
          .callsTo(ApiEndpoints.vendorAdjustmentLookupOpenBills)
          .single
          .query;
      expect(credits['supplier'], '31');
      expect(bills['supplier'], '31');
      // A new adjustment holds nothing of its own to leave out.
      expect(credits.containsKey('exclude_adjustment'), isFalse);
      expect(bills.containsKey('exclude_adjustment'), isFalse);
    });

    testWidgets('asks for a supplier before listing bills and lines', (
      tester,
    ) async {
      await _openCreate(tester, FakeAdjustmentApi());

      await _formTab(tester, 'Open Bills');
      expect(
        find.text('Select a supplier to list their open bills.'),
        findsOneWidget,
      );
      await _formTab(tester, 'Lines');
      expect(find.text('Select a supplier to add lines.'), findsOneWidget);
    });

    testWidgets('lists the open bills of the supplier', (tester) async {
      await _openCreate(tester, FakeAdjustmentApi());
      await _pickSupplier(tester, 'Delta Traders');
      await _formTab(tester, 'Open Bills');

      expect(find.text('TCL-BILL-261210-0001'), findsOneWidget);
      expect(find.text('TCL-BILL-261211-0002'), findsOneWidget);
      expect(
        find.text(
          'Invoice 2026-12-10 · PO PO-2026-0041 · open 1,520.5 · '
          'available 1,520.5',
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          'Invoice 2026-12-11 · open 800 · available 0 · on payment hold',
        ),
        findsOneWidget,
      );
    });

    testWidgets('says when the supplier has no bill to settle', (tester) async {
      await _openCreate(tester, FakeAdjustmentApi()..bills = []);
      await _pickSupplier(tester, 'Delta Traders');
      await _formTab(tester, 'Open Bills');

      expect(
        find.text(
          'No posted bill of this supplier has anything left to settle.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('offers no suggestion for a bill with nothing available', (
      tester,
    ) async {
      final api = FakeAdjustmentApi();
      await _openCreate(tester, api);
      await _pickSupplier(tester, 'Delta Traders');
      await _formTab(tester, 'Open Bills');

      final held = tester.widget<IconButton>(
        find.byWidgetPredicate(
          (w) =>
              w is IconButton &&
              w.tooltip == 'Suggest for TCL-BILL-261211-0002',
        ),
      );
      expect(held.onPressed, isNull);
      await tester.tap(find.byTooltip('Suggest for TCL-BILL-261211-0002'));
      await tester.pumpAndSettle();
      expect(api.callsTo(ApiEndpoints.vendorAdjustmentSuggest), isEmpty);
    });

    testWidgets("fills the lines from the server's suggestion", (tester) async {
      final api = FakeAdjustmentApi();
      await _openCreate(tester, api);
      await _pickSupplier(tester, 'Delta Traders');
      await _formTab(tester, 'Open Bills');

      await tap(tester, find.byTooltip('Suggest for TCL-BILL-261210-0001'));

      expect(
        api.callsTo(ApiEndpoints.vendorAdjustmentSuggest).single.query['bill'],
        '7',
      );
      // The lines tab opens with what was proposed.
      expect(find.text('Line 1'), findsOneWidget);
      expect(find.text(_advanceOption), findsOneWidget);
      expect(find.text(_billOption), findsOneWidget);
      expect(
        tester.widget<EditableText>(_field('Amount')).controller.text,
        '1000',
      );
      expect(find.text('1,000'), findsOneWidget);
    });

    testWidgets('replaces the lines of that bill only', (tester) async {
      final api = FakeAdjustmentApi();
      await _startLines(tester, api);
      await tap(tester, find.text('Add Line'));
      await _fillLine(
        tester,
        credit: _creditOption,
        bill: 'TCL-BILL-261211-0002 · 2026-12-11 · available 0',
        amount: '200',
      );
      await tap(tester, find.text('Add Line'));
      await _fillLine(tester, amount: '5', index: 1);
      expect(find.text('Line 2'), findsOneWidget);

      await _formTab(tester, 'Open Bills');
      await tap(tester, find.byTooltip('Suggest for TCL-BILL-261210-0001'));

      // The line on the other bill stays, the one on this bill is replaced.
      expect(find.text('Line 1'), findsOneWidget);
      expect(find.text('Line 2'), findsOneWidget);
      expect(find.text('Line 3'), findsNothing);
      final amounts = [
        for (final e in tester.widgetList<EditableText>(_field('Amount')))
          e.controller.text,
      ];
      expect(amounts, ['200', '1000']);
    });

    testWidgets('says when nothing can be used on a bill', (tester) async {
      final api = FakeAdjustmentApi()..suggestion = [];
      await _openCreate(tester, api);
      await _pickSupplier(tester, 'Delta Traders');
      await _formTab(tester, 'Open Bills');

      await _tapForToast(
        tester,
        find.byTooltip('Suggest for TCL-BILL-261210-0001'),
      );

      expect(
        find.text('No advance or credit can be used on that bill.'),
        findsOneWidget,
      );
      await settleToasts(tester);
    });

    testWidgets('says when a suggestion cannot be had', (tester) async {
      final api = FakeAdjustmentApi()
        ..failures[ApiEndpoints.vendorAdjustmentSuggest] = 'Bill is on hold.';
      await _openCreate(tester, api);
      await _pickSupplier(tester, 'Delta Traders');
      await _formTab(tester, 'Open Bills');

      await _tapForToast(
        tester,
        find.byTooltip('Suggest for TCL-BILL-261210-0001'),
      );

      expect(find.text('Bill is on hold.'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('says when the credits and bills cannot be read', (
      tester,
    ) async {
      final api = FakeAdjustmentApi()
        ..failures[ApiEndpoints.vendorAdjustmentLookupOpenBills] =
            'Lookup failed.';
      await _openCreate(tester, api);
      await tap(tester, _pickerBox('Supplier').last);
      await tester.tap(find.text('Delta Traders').last);
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(find.text('Lookup failed.'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('starts with no line and adds and removes them', (
      tester,
    ) async {
      await _startLines(tester, FakeAdjustmentApi());

      expect(find.text('No lines yet.'), findsOneWidget);
      await tap(tester, find.text('Add Line'));
      await tap(tester, find.text('Add Line'));
      expect(find.text('Line 1'), findsOneWidget);
      expect(find.text('Line 2'), findsOneWidget);
      expect(find.text('No lines yet.'), findsNothing);

      await tap(tester, find.byTooltip('Remove line 1'));
      expect(find.text('Line 1'), findsOneWidget);
      expect(find.text('Line 2'), findsNothing);
    });

    testWidgets('shows what a bill has available beside its line', (
      tester,
    ) async {
      await _startLines(tester, FakeAdjustmentApi());
      await tap(tester, find.text('Add Line'));
      expect(find.text('Pick a credit, a bill and an amount.'), findsOneWidget);

      await _choose(tester, 'Select a bill', _billOption);

      expect(find.text('Bill available 1,520.5'), findsOneWidget);
    });

    testWidgets('totals what the complete lines use', (tester) async {
      await _startLines(tester, FakeAdjustmentApi());
      await tap(tester, find.text('Add Line'));
      await _fillLine(tester, amount: '1000');
      expect(find.text('1,000'), findsOneWidget);

      // A line with no credit does not count.
      await tap(tester, find.text('Add Line'));
      await tester.enterText(_field('Amount').at(1), '300');
      await tester.pumpAndSettle();
      expect(find.text('1,000'), findsOneWidget);
    });

    testWidgets('forgets the lines when the supplier changes', (tester) async {
      final api = FakeAdjustmentApi();
      await _startLines(tester, api);
      await tap(tester, find.text('Add Line'));
      await _fillLine(tester);

      await _formTab(tester, 'Details');
      await _pickSupplier(tester, 'Omega Supplies');
      await _formTab(tester, 'Lines');

      expect(find.text('No lines yet.'), findsOneWidget);
      expect(
        api
            .callsTo(ApiEndpoints.vendorAdjustmentLookupOpenCredits)
            .last
            .query['supplier'],
        '32',
      );
    });

    testWidgets('needs a supplier', (tester) async {
      final api = FakeAdjustmentApi();
      await _openCreate(tester, api);

      await _expectRefused(tester, api, 'Create Draft', 'Select a supplier.');
    });

    testWidgets('needs a date', (tester) async {
      final api = FakeAdjustmentApi();
      await _openCreate(tester, api);
      await _pickSupplier(tester, 'Delta Traders');
      await tap(
        tester,
        find.descendant(
          of: find.byWidgetPredicate(
            (w) =>
                w is CustomTextFormField &&
                (w.label?.startsWith('Adjustment Date') ?? false),
          ),
          matching: find.byIcon(Icons.close_rounded),
        ),
      );

      await _expectRefused(
        tester,
        api,
        'Create Draft',
        'Adjustment date is required.',
      );
    });

    testWidgets('needs a line', (tester) async {
      final api = FakeAdjustmentApi();
      await _openCreate(tester, api);
      await _pickSupplier(tester, 'Delta Traders');

      await _expectRefused(
        tester,
        api,
        'Create Draft',
        'Add at least one line: a credit, a bill and an amount.',
      );
    });

    testWidgets('does not count a line missing its bill or amount', (
      tester,
    ) async {
      final api = FakeAdjustmentApi();
      await _startLines(tester, api);
      await tap(tester, find.text('Add Line'));
      await _choose(tester, 'Select a credit', _advanceOption);

      await _expectRefused(
        tester,
        api,
        'Create Draft',
        'Add at least one line: a credit, a bill and an amount.',
      );
    });

    testWidgets('does not take an amount that is not a number', (tester) async {
      final api = FakeAdjustmentApi();
      await _startLines(tester, api);
      await tap(tester, find.text('Add Line'));
      await _fillLine(tester, amount: '1.2.3');

      await _expectRefused(
        tester,
        api,
        'Create Draft',
        'Amounts must be numbers.',
      );
    });

    testWidgets('does not use more of a credit than it has', (tester) async {
      final api = FakeAdjustmentApi();
      await _startLines(tester, api);
      await tap(tester, find.text('Add Line'));
      await _fillLine(tester, amount: '800');
      await tap(tester, find.text('Add Line'));
      await _fillLine(tester, amount: '500', index: 1);

      await _expectRefused(
        tester,
        api,
        'Create Draft',
        'ADV-0001 only has 1,200 available.',
      );
    });

    testWidgets('creates the draft and opens it', (tester) async {
      final api = FakeAdjustmentApi();
      await _startLines(tester, api);
      await tap(tester, find.text('Add Line'));
      await _fillLine(tester, amount: '1000');
      await tap(tester, find.text('Add Line'));
      await _fillLine(
        tester,
        credit: _creditOption,
        bill: 'TCL-BILL-261211-0002 · 2026-12-11 · available 0',
        amount: '250.5',
        index: 1,
      );
      await _formTab(tester, 'Details');
      await _enter(tester, 'Narration', '  Settle the PO  ');

      await _tapForToast(
        tester,
        find.widgetWithText(ElevatedButton, 'Create Draft'),
      );

      expect(api.writes.single.method, 'POST');
      expect(api.writes.single.endpoint, ApiEndpoints.vendorAdjustmentCreate);
      final body = _body(api);
      expect(body['supplier'], '31');
      expect(body['adjustment_date'], matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
      expect(body['narration'], 'Settle the PO');
      final lines = body['lines'] as List;
      expect(lines, hasLength(2));
      expect(lines.first, {
        'advance': '71',
        'vendor_bill': '7',
        'amount': 1000,
      });
      expect(lines.last, {
        'advance': '72',
        'vendor_bill': '8',
        'amount': 250.5,
      });
      expect(find.text('Vendor Adjustment draft created.'), findsOneWidget);
      // The new adjustment's page opens.
      await settleToasts(tester);
      expect(
        find.textContaining('opened ${AppRoutes.vendorAdjustmentDetails}'),
        findsOneWidget,
      );
      expect(find.textContaining('id: 63'), findsOneWidget);
    });

    testWidgets('keeps the form when the server refuses', (tester) async {
      final api = FakeAdjustmentApi()
        ..failures[ApiEndpoints.vendorAdjustmentCreate] = 'Bill is not posted.';
      await _startLines(tester, api);
      await tap(tester, find.text('Add Line'));
      await _fillLine(tester);

      await _tapForToast(
        tester,
        find.widgetWithText(ElevatedButton, 'Create Draft'),
      );

      expect(find.text('Bill is not posted.'), findsOneWidget);
      expect(find.text('New Vendor Adjustment'), findsOneWidget);
      await settleToasts(tester);
    });
  });

  group('Edit Vendor Adjustment form', () {
    testWidgets('starts from the draft as it is', (tester) async {
      final api = FakeAdjustmentApi();
      await _openEdit(tester, api);

      expect(find.text('Edit TCL-VADJ-261215-0001'), findsOneWidget);
      expect(find.text('Save Changes'), findsOneWidget);
      expect(
        tester.widget<EditableText>(_field('Narration')).controller.text,
        'Use the advance paid on the PO',
      );
      expect(find.text('15 Dec 2026'), findsWidgets);
      expect(find.text('1,500'), findsOneWidget);
      await _formTab(tester, 'Lines');
      expect(find.text('Line 1'), findsOneWidget);
      expect(find.text('Line 2'), findsOneWidget);
      expect(find.text(_advanceOption), findsOneWidget);
      expect(find.text(_creditOption), findsOneWidget);
      final amounts = [
        for (final e in tester.widgetList<EditableText>(_field('Amount')))
          e.controller.text,
      ];
      expect(amounts, ['1000', '500']);
    });

    testWidgets('leaves out what the draft itself holds', (tester) async {
      final api = FakeAdjustmentApi();
      await _openEdit(tester, api);

      for (final endpoint in [
        ApiEndpoints.vendorAdjustmentLookupOpenCredits,
        ApiEndpoints.vendorAdjustmentLookupOpenBills,
      ]) {
        final query = api.callsTo(endpoint).single.query;
        expect(query['supplier'], '31');
        expect(query['exclude_adjustment'], vendorAdjustmentId);
      }
    });

    testWidgets('does not let the supplier be changed', (tester) async {
      final api = FakeAdjustmentApi();
      await _openEdit(tester, api);

      expect(find.text('Delta Traders'), findsWidgets);
      await tester.tap(_picker('Supplier').last, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(
        find.byWidgetPredicate(
          (w) => w is TextField && w.decoration?.hintText == 'Search supplier',
        ),
        findsNothing,
      );
    });

    testWidgets('saves what changed through the page and reads it again', (
      tester,
    ) async {
      final api = FakeAdjustmentApi();
      await _openEdit(tester, api);
      await _enter(tester, 'Narration', 'Changed');
      await _formTab(tester, 'Lines');
      await tester.enterText(_field('Amount').first, '900');
      await tester.pumpAndSettle();

      await _tapForToast(
        tester,
        find.widgetWithText(ElevatedButton, 'Save Changes'),
      );

      expect(api.writes.single.method, 'POST');
      expect(
        api.writes.single.endpoint,
        ApiEndpoints.vendorAdjustmentUpdate(vendorAdjustmentId),
      );
      final body = _body(api);
      expect(body['supplier'], '31');
      expect(body['narration'], 'Changed');
      final lines = body['lines'] as List;
      expect(lines, hasLength(2));
      expect(lines.first, {'advance': '71', 'vendor_bill': '7', 'amount': 900});
      expect(lines.last, {'advance': '72', 'vendor_bill': '8', 'amount': 500});
      expect(find.text('Vendor Adjustment updated.'), findsOneWidget);
      expect(api.callsTo(_detailsEndpoint), hasLength(2));
      await settleToasts(tester);
    });

    testWidgets('lets a line be taken out', (tester) async {
      final api = FakeAdjustmentApi();
      await _openEdit(tester, api);
      await _formTab(tester, 'Lines');
      await tap(tester, find.byTooltip('Remove line 2'));

      await _tapForToast(
        tester,
        find.widgetWithText(ElevatedButton, 'Save Changes'),
      );

      expect((_body(api)['lines'] as List), hasLength(1));
      await settleToasts(tester);
    });

    testWidgets('refuses a draft with no line left', (tester) async {
      final api = FakeAdjustmentApi();
      await _openEdit(tester, api);
      await _formTab(tester, 'Lines');
      await tap(tester, find.byTooltip('Remove line 1'));
      await tap(tester, find.byTooltip('Remove line 1'));

      await _expectRefused(
        tester,
        api,
        'Save Changes',
        'Add at least one line: a credit, a bill and an amount.',
      );
    });

    testWidgets('keeps the form when the server refuses', (tester) async {
      final api = FakeAdjustmentApi()
        ..failures[ApiEndpoints.vendorAdjustmentUpdate(vendorAdjustmentId)] =
            'Only a draft can be edited.';
      await _openEdit(tester, api);

      await _tapForToast(
        tester,
        find.widgetWithText(ElevatedButton, 'Save Changes'),
      );

      expect(find.text('Only a draft can be edited.'), findsOneWidget);
      expect(find.text('Edit TCL-VADJ-261215-0001'), findsOneWidget);
      expect(api.callsTo(_detailsEndpoint), hasLength(1));
      await settleToasts(tester);
    });

    testWidgets('is not offered once it is past draft', (tester) async {
      final api = FakeAdjustmentApi()
        ..adjustment = adjustmentJson(status: 'SUBMITTED');
      await openAdjustmentPage(tester, api, _details);
      await tap(tester, find.byTooltip('Open Actions'));

      expect(find.byTooltip('Edit Draft'), findsNothing);
    });

    testWidgets('is not offered without permission to create', (tester) async {
      await openAdjustmentPage(
        tester,
        FakeAdjustmentApi(),
        _details,
        denied: {'vendor-adjustment:create'},
      );
      await tap(tester, find.byTooltip('Open Actions'));

      expect(find.byTooltip('Edit Draft'), findsNothing);
    });
  });
}
