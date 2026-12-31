import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/screens/procurementManagement/procurement_accounting_config_screen.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/widgets/erp/erp_widgets.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/no_permission.dart';

import '../helpers/asset_setup_fixtures.dart' show ownCompanyId, otherCompanyId;
import '../helpers/procurement_config_fixtures.dart';
import '../helpers/requisition_test_app.dart'
    show settleToasts, tap, tapFabAction;

const _page = ProcurementAccountingConfigScreen();
final _setEndpoint = ApiEndpoints.procurementConfigSet;

Finder _picker(String label) =>
    find.byWidgetPredicate((w) => w is ErpPickerField && w.label == label);

/// The box that opens [label]'s menu. The middle of the whole picker can fall
/// between the box and the label row, which is as tall as its Clear button.
Finder _pickerBox(String label) =>
    find.descendant(of: _picker(label), matching: find.byType(InputDecorator));

Finder _toleranceInput() => find.descendant(
  of: find.byWidgetPredicate(
    (w) =>
        w is CustomTextFormField &&
        (w.label?.startsWith('Price Tolerance') ?? false),
  ),
  matching: find.byType(EditableText),
);

/// Opens [label]'s dropdown and picks [option] from it.
Future<void> _pick(WidgetTester tester, String label, String option) async {
  await tap(tester, _pickerBox(label));
  // The menu builds only the rows in view, so the list is narrowed to the
  // one wanted, on the server as a user would.
  await tester.enterText(
    find.byWidgetPredicate(
      (w) =>
          w is TextField &&
          w.decoration?.hintText == 'Search ${label.toLowerCase()}',
    ),
    option.split(' - ').first,
  );
  await tester.pump(const Duration(milliseconds: 700));
  await tester.pumpAndSettle();
  // The menu is not in the form's scroll view.
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

Future<void> _clear(WidgetTester tester, String label) => tap(
  tester,
  find.descendant(of: _picker(label), matching: find.byTooltip('Clear')),
);

Future<void> _submit(WidgetTester tester, String label) =>
    tap(tester, find.widgetWithText(ElevatedButton, label));

Finder _confirmButton(String label) => find
    .descendant(of: find.byType(AlertDialog), matching: find.text(label))
    .last;

Future<void> _tapForToast(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Saves an edit: asks first, then sends.
Future<void> _save(WidgetTester tester) async {
  await _submit(tester, 'Save Changes');
  await _tapForToast(tester, _confirmButton('Save'));
}

/// Submits and expects the form's own refusal, with nothing sent.
Future<void> _expectRefused(
  WidgetTester tester,
  FakeConfigApi api,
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

Future<void> _openEdit(WidgetTester tester, FakeConfigApi api) async {
  await openConfigPage(tester, api, _page);
  await tapFabAction(tester, 'Edit Configuration');
}

Future<void> _openInitialize(WidgetTester tester, FakeConfigApi api) async {
  await openConfigPage(tester, api, _page);
  await tap(tester, find.text('Initialize Configuration'));
}

Map<String, dynamic> _body(FakeConfigApi api) =>
    api.writes.single.data as Map<String, dynamic>;

/// Fills the ten required fields of an empty form.
Future<void> _fillRequired(WidgetTester tester) async {
  await _pick(
    tester,
    'GR-IR Clearing (Goods Received, Not Invoiced)',
    '1.01.001 - GR-IR Clearing',
  );
  await _pick(
    tester,
    'Accounts Payable (real AP)',
    '2.01.001 - Accounts Payable',
  );
  await _pick(
    tester,
    'Rejected Goods Loss Account',
    '5.02.001 - Rejected Goods Loss',
  );
  await _pick(
    tester,
    'Purchase Price Variance Account',
    '5.02.002 - Purchase Price Variance',
  );
  await _pick(
    tester,
    'Landed Cost Clearing Account',
    '2.01.002 - Landed Cost Clearing',
  );
  await _pick(tester, 'Input VAT Account', '1.02.001 - Input VAT');
  await _pick(tester, 'AIT Payable Account', '2.02.001 - AIT Payable');
  await _pick(tester, 'Default GRN Journal', 'GRN - GRN Journal');
  await _pick(tester, 'Debit Note Journal', 'DBN - Debit Note Journal');
  await _pick(tester, 'Vendor Bill Journal', 'VB - Vendor Bill Journal');
}

void main() {
  group('Procurement Accounting Config page', () {
    testWidgets('shows the configuration of the user\'s company', (
      tester,
    ) async {
      final api = FakeConfigApi();
      await openConfigPage(tester, api, _page);

      expect(find.text('Procurement Accounting Config'), findsOneWidget);
      expect(find.text('Tanvir Ltd'), findsWidgets);
      expect(find.text('Configured'), findsOneWidget);
      for (final title in [
        'Configuration',
        'AP & Purchase Accounts',
        'Tax & VAT Accounts',
        'Journals',
        'Controls & Tolerances',
      ]) {
        expect(find.text(title), findsOneWidget, reason: title);
      }
      expect(find.text('1.01.001 - GR-IR Clearing'), findsOneWidget);
      expect(find.text('2.01.001 - Accounts Payable'), findsOneWidget);
      expect(find.text('1.03.001 - Employee Purchase Advance'), findsOneWidget);
      expect(find.text('GRN Journal (PURCHASE)'), findsOneWidget);
      expect(find.text('5.000 %'), findsOneWidget);
      // The two accounts that are not set.
      expect(find.text('—'), findsWidgets);
      expect(find.textContaining('5 Dec 2026'), findsOneWidget);
      expect(api.callsTo(ApiEndpoints.procurementConfigGet).single.query, {
        'company_id': ownCompanyId,
      });
    });

    testWidgets('asks for the accounts only to know the company has a chart', (
      tester,
    ) async {
      final api = FakeConfigApi();
      await openConfigPage(tester, api, _page);

      final accountCalls = api
          .callsTo(ApiEndpoints.procurementConfigUtils)
          .where((c) => c.query['accounts'] == 'true');
      expect(accountCalls, hasLength(1));
      expect(
        api
            .callsTo(ApiEndpoints.procurementConfigUtils)
            .where((c) => c.query['journal'] == 'true'),
        isEmpty,
      );
    });

    testWidgets('says the employee sub-ledger policy is in place', (
      tester,
    ) async {
      await openConfigPage(tester, FakeConfigApi(), _page);

      expect(find.text('Employee Sub-ledger'), findsOneWidget);
      expect(
        find.textContaining('policy active on the Employee Purchase Account'),
        findsOneWidget,
      );
      expect(find.textContaining('(required)'), findsOneWidget);
    });

    testWidgets('warns when the employee account has no policy', (
      tester,
    ) async {
      final api = FakeConfigApi()..config = configJson(subledgerReady: false);
      await openConfigPage(tester, api, _page);

      expect(
        find.textContaining('has no active EMPLOYEE sub-ledger policy'),
        findsOneWidget,
      );
      expect(find.textContaining('policy active on'), findsNothing);
    });

    testWidgets('says nothing of the sub-ledger without an employee account', (
      tester,
    ) async {
      final api = FakeConfigApi()..config = configJson(withEmployee: false);
      await openConfigPage(tester, api, _page);

      expect(find.text('Employee Sub-ledger'), findsNothing);
    });

    testWidgets('offers to initialize a company with none', (tester) async {
      final api = FakeConfigApi()..withoutConfig();
      await openConfigPage(tester, api, _page);

      expect(
        find.text(
          'This company has no procurement accounting configuration yet.',
        ),
        findsOneWidget,
      );
      expect(find.text('Initialize Configuration'), findsOneWidget);
      expect(find.text('Configured'), findsNothing);
      expect(find.text('No Accounting Configuration Found'), findsNothing);
    });

    testWidgets('warns that the company has no accounting configuration', (
      tester,
    ) async {
      final api = FakeConfigApi()
        ..withoutConfig()
        ..noAccounting = true;
      await openConfigPage(tester, api, _page);

      expect(find.text('No Accounting Configuration Found'), findsOneWidget);
      expect(find.text('Open Accounting Configuration'), findsOneWidget);
    });

    testWidgets('does not warn when the company has a chart of accounts', (
      tester,
    ) async {
      await openConfigPage(tester, FakeConfigApi(), _page);

      expect(find.text('No Accounting Configuration Found'), findsNothing);
    });

    testWidgets('shows another company\'s configuration from the filters', (
      tester,
    ) async {
      final api = FakeConfigApi();
      await openConfigPage(tester, api, _page);

      await tap(tester, find.byTooltip('Filters'));
      await tap(tester, find.text('Tanvir Ltd').last);
      await tap(tester, find.text('Other Ltd'));

      final asked = api
          .callsTo(ApiEndpoints.procurementConfigGet)
          .map((c) => c.query['company_id']);
      expect(asked, [ownCompanyId, otherCompanyId]);
    });

    testWidgets('offers a retry when the configuration cannot be read', (
      tester,
    ) async {
      final api = FakeConfigApi()..configBroken = true;
      await openConfigPage(tester, api, _page);

      expect(
        find.text('Network error. Please check your connection and try again.'),
        findsOneWidget,
      );
      // A dropped connection is not "no configuration yet".
      expect(find.text('Initialize Configuration'), findsNothing);
      api.configBroken = false;
      await tap(tester, find.text('Retry'));

      expect(find.text('Configured'), findsOneWidget);
    });

    testWidgets('offers a retry when the page cannot start', (tester) async {
      final api = FakeConfigApi()
        ..failures[ApiEndpoints.procurementConfigUtils] = 'ERP is down';
      await openConfigPage(tester, api, _page);

      expect(find.text('ERP is down'), findsOneWidget);
      api.failures.clear();
      await tap(tester, find.text('Retry'));

      expect(find.text('Configured'), findsOneWidget);
    });

    testWidgets('shows nothing without permission to view', (tester) async {
      final api = FakeConfigApi();
      await openConfigPage(
        tester,
        api,
        _page,
        denied: {'procurement-accounting-config:view'},
      );

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(api.callsTo(ApiEndpoints.procurementConfigGet), isEmpty);
    });

    testWidgets('works with an ERP that sends plain lists', (tester) async {
      final api = FakeConfigApi(legacy: true);
      await _openEdit(tester, api);

      // The list comes whole and is narrowed here, not by the server.
      await _pick(
        tester,
        'PO Charges Not in Item Cost Account',
        '5.03.001 - Other PO Charges',
      );
      await _save(tester);

      expect(_body(api)['other_po_charges_account'], '19');
      await settleToasts(tester);
    });
  });

  group('Procurement Accounting Config actions', () {
    testWidgets('offers history, the feature\'s history and editing', (
      tester,
    ) async {
      await openConfigPage(tester, FakeConfigApi(), _page);
      await tap(tester, find.byTooltip('Open Actions'));

      expect(find.byTooltip('Feature Audit History'), findsOneWidget);
      expect(find.byTooltip('Audit History'), findsOneWidget);
      expect(find.byTooltip('Edit Configuration'), findsOneWidget);
      expect(find.byTooltip('View All History'), findsNothing);
    });

    testWidgets('shows the history of the configuration', (tester) async {
      final api = FakeConfigApi();
      await openConfigPage(tester, api, _page);

      await tapFabAction(tester, 'Audit History');

      expect(
        api.callsTo(ApiEndpoints.procurementConfigHistoryById(configId)),
        hasLength(1),
      );
    });

    testWidgets('shows the history of every change', (tester) async {
      final api = FakeConfigApi();
      await openConfigPage(tester, api, _page);

      await tapFabAction(tester, 'Feature Audit History');

      expect(api.callsTo(ApiEndpoints.procurementConfigHistory), hasLength(1));
    });

    testWidgets('offers Initialize, not Edit, to a company with none', (
      tester,
    ) async {
      final api = FakeConfigApi()..withoutConfig();
      await openConfigPage(tester, api, _page);
      await tap(tester, find.byTooltip('Open Actions'));

      expect(find.byTooltip('Initialize Configuration'), findsOneWidget);
      expect(find.byTooltip('Edit Configuration'), findsNothing);
      // There is no record to have a history of.
      expect(find.byTooltip('Audit History'), findsNothing);
    });

    testWidgets('leaves out what the user may not do', (tester) async {
      await openConfigPage(
        tester,
        FakeConfigApi(),
        _page,
        denied: {
          'procurement-accounting-config:create',
          'procurement-accounting-config:update',
          'procurement-accounting-config:audit-view',
          'procurement-accounting-config:audit-view-model',
        },
      );

      expect(find.byType(ExpandableFab), findsNothing);
      expect(find.byType(FloatingActionButton), findsNothing);
    });

    testWidgets('either create or update is enough to save', (tester) async {
      await openConfigPage(
        tester,
        FakeConfigApi(),
        _page,
        denied: {'procurement-accounting-config:create'},
      );
      await tap(tester, find.byTooltip('Open Actions'));
      expect(find.byTooltip('Edit Configuration'), findsOneWidget);
    });

    testWidgets('a user who may only read sees no way to initialize', (
      tester,
    ) async {
      final api = FakeConfigApi()..withoutConfig();
      await openConfigPage(
        tester,
        api,
        _page,
        denied: {
          'procurement-accounting-config:create',
          'procurement-accounting-config:update',
        },
      );

      expect(find.text('Initialize Configuration'), findsNothing);
    });
  });

  group('Edit Procurement Accounting Config', () {
    testWidgets('shows the sections, the note and the saved values', (
      tester,
    ) async {
      await _openEdit(tester, FakeConfigApi());

      expect(find.text('Edit Configuration'), findsOneWidget);
      for (final heading in [
        'AP & Purchase Accounts',
        'Tax & VAT Accounts',
        'Journals',
        'Controls & Tolerances',
      ]) {
        expect(find.text(heading), findsWidgets, reason: heading);
      }
      // The web's note, with its parts in bold.
      expect(
        find.textContaining('Two-account GR/IR flow:', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('1.01.001 - GR-IR Clearing'), findsWidgets);
      expect(find.text('GRN Journal (PURCHASE)'), findsWidgets);
      expect(find.text('Not set'), findsNWidgets(2));
      expect(
        tester.widget<EditableText>(_toleranceInput()).controller.text,
        '5',
      );
    });

    testWidgets('marks ten fields required', (tester) async {
      await _openEdit(tester, FakeConfigApi());

      final fields = tester
          .widgetList<ErpPickerField>(find.byType(ErpPickerField))
          .toList();
      expect(fields, hasLength(13));
      expect(fields.where((f) => f.isRequired), hasLength(10));
    });

    testWidgets('loads a dropdown\'s accounts only when it is opened', (
      tester,
    ) async {
      final api = FakeConfigApi();
      await _openEdit(tester, api);
      int accountCalls() => api
          .callsTo(ApiEndpoints.procurementConfigUtils)
          .where((c) => c.query['accounts'] == 'true')
          .length;

      // Only the page's own check, for all thirteen fields.
      expect(accountCalls(), 1);
      await tap(tester, _pickerBox('Input VAT Account'));
      expect(accountCalls(), 2);
    });

    testWidgets('asks before saving, then sends what was there', (
      tester,
    ) async {
      final api = FakeConfigApi();
      await _openEdit(tester, api);

      await _submit(tester, 'Save Changes');
      expect(api.writes, isEmpty);
      await _tapForToast(tester, _confirmButton('Save'));

      expect(api.writes.single.method, 'POST');
      expect(api.writes.single.endpoint, _setEndpoint);
      final body = _body(api);
      expect(body['company'], ownCompanyId);
      expect(body['default_ap_account'], '11');
      expect(body['grni_ap_account'], '12');
      expect(body['employee_purchase_account'], '18');
      expect(body['other_po_charges_account'], isNull);
      expect(body['purchase_returns_account'], isNull);
      expect(body['default_grn_journal'], '21');
      expect(body['price_tolerance_percentage'], '5.000');
      expect(
        find.text('Procurement accounting configuration saved successfully.'),
        findsOneWidget,
      );
      await settleToasts(tester);
      // The sheet is closed.
      expect(find.text('Edit Configuration'), findsNothing);
    });

    testWidgets('does not save when the confirmation is cancelled', (
      tester,
    ) async {
      final api = FakeConfigApi();
      await _openEdit(tester, api);

      await _submit(tester, 'Save Changes');
      await tap(tester, _confirmButton('Cancel'));

      expect(api.writes, isEmpty);
      expect(find.text('Edit Configuration'), findsOneWidget);
    });

    testWidgets('changes an account', (tester) async {
      final api = FakeConfigApi();
      await _openEdit(tester, api);

      await _pick(
        tester,
        'Landed Cost Clearing Account',
        '5.03.001 - Other PO Charges',
      );
      await _save(tester);

      expect(_body(api)['landed_cost_clearing_account'], '19');
      expect(_body(api)['grni_ap_account'], '12');
      await settleToasts(tester);
    });

    testWidgets('sets an optional account', (tester) async {
      final api = FakeConfigApi();
      await _openEdit(tester, api);

      await _pick(
        tester,
        'PO Charges Not in Item Cost Account',
        '5.03.001 - Other PO Charges',
      );
      await _save(tester);

      expect(_body(api)['other_po_charges_account'], '19');
      await settleToasts(tester);
    });

    testWidgets('clears an optional account', (tester) async {
      final api = FakeConfigApi();
      await _openEdit(tester, api);

      await _clear(tester, 'Employee Purchase Account');
      await _save(tester);

      expect(_body(api)['employee_purchase_account'], isNull);
      expect(_body(api)['default_ap_account'], '11');
      await settleToasts(tester);
    });

    testWidgets('changes a journal', (tester) async {
      final api = FakeConfigApi();
      await _openEdit(tester, api);

      await _pick(tester, 'Vendor Bill Journal', 'GRN - GRN Journal');
      await _save(tester);

      expect(_body(api)['vendor_bill_journal'], '21');
      await settleToasts(tester);
    });

    testWidgets('searches an account on the server', (tester) async {
      final api = FakeConfigApi();
      await _openEdit(tester, api);

      await tap(tester, _pickerBox('Input VAT Account'));
      await tester.enterText(
        find.byWidgetPredicate(
          (w) =>
              w is TextField &&
              w.decoration?.hintText == 'Search input vat account',
        ),
        'Payable',
      );
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();

      expect(
        api
            .callsTo(ApiEndpoints.procurementConfigUtils)
            .where((c) => c.query['accounts_search'] == 'Payable'),
        hasLength(1),
      );
    });

    group('refuses, after the confirmation and sending nothing,', () {
      testWidgets('a required account that was cleared', (tester) async {
        final api = FakeConfigApi();
        await _openEdit(tester, api);

        await _clear(tester, 'Input VAT Account');
        await _expectRefused(
          tester,
          api,
          'Save Changes',
          'Input VAT Account is required.',
          confirm: true,
        );
      });

      testWidgets('the clearing account, in the web\'s words', (tester) async {
        final api = FakeConfigApi();
        await _openEdit(tester, api);

        await _clear(tester, 'GR-IR Clearing (Goods Received, Not Invoiced)');
        await _expectRefused(
          tester,
          api,
          'Save Changes',
          'GR-IR Clearing Account is required.',
          confirm: true,
        );
      });

      testWidgets('the payable account, in the web\'s words', (tester) async {
        final api = FakeConfigApi();
        await _openEdit(tester, api);

        await _clear(tester, 'Accounts Payable (real AP)');
        await _expectRefused(
          tester,
          api,
          'Save Changes',
          'Accounts Payable Account is required.',
          confirm: true,
        );
      });

      testWidgets('a required journal that was cleared', (tester) async {
        final api = FakeConfigApi();
        await _openEdit(tester, api);

        await _clear(tester, 'Debit Note Journal');
        await _expectRefused(
          tester,
          api,
          'Save Changes',
          'Debit Note Journal is required.',
          confirm: true,
        );
      });

      testWidgets('an empty tolerance', (tester) async {
        final api = FakeConfigApi();
        await _openEdit(tester, api);

        await tester.enterText(_toleranceInput(), '');
        await _expectRefused(
          tester,
          api,
          'Save Changes',
          'Price Tolerance Percentage is required.',
          confirm: true,
        );
      });

      testWidgets('a tolerance over 100', (tester) async {
        final api = FakeConfigApi();
        await _openEdit(tester, api);

        await tester.enterText(_toleranceInput(), '100.5');
        await _expectRefused(
          tester,
          api,
          'Save Changes',
          'Price Tolerance Percentage must be between 0 and 100.',
          confirm: true,
        );
      });
    });

    testWidgets('rounds the tolerance up to three decimals', (tester) async {
      final api = FakeConfigApi();
      await _openEdit(tester, api);

      await tester.enterText(_toleranceInput(), '0.0571');
      await _save(tester);

      expect(_body(api)['price_tolerance_percentage'], '0.058');
      await settleToasts(tester);
    });

    testWidgets('only takes digits and a point in the tolerance', (
      tester,
    ) async {
      await _openEdit(tester, FakeConfigApi());

      await tester.enterText(_toleranceInput(), '1a2,5');
      await tester.pumpAndSettle();

      expect(
        tester.widget<EditableText>(_toleranceInput()).controller.text,
        '125',
      );
    });

    testWidgets('keeps the form when the server refuses', (tester) async {
      final api = FakeConfigApi()
        ..failures[_setEndpoint] = 'Account 1.03.001 is a header account';
      await _openEdit(tester, api);

      await _submit(tester, 'Save Changes');
      await _tapForToast(tester, _confirmButton('Save'));

      expect(find.text('Account 1.03.001 is a header account'), findsOneWidget);
      expect(find.text('Edit Configuration'), findsOneWidget);
      await settleToasts(tester);
    });
  });

  group('Initialize Procurement Accounting Config', () {
    testWidgets('opens an empty form', (tester) async {
      await _openInitialize(tester, FakeConfigApi()..withoutConfig());

      expect(find.text('Initialize Configuration'), findsWidgets);
      expect(
        find.widgetWithText(ElevatedButton, 'Save Configuration'),
        findsOneWidget,
      );
      expect(find.textContaining('Select '), findsWidgets);
      expect(find.text('Not set'), findsNWidgets(3));
      expect(
        tester.widget<EditableText>(_toleranceInput()).controller.text,
        '0',
      );
    });

    testWidgets('refuses an empty form, naming the first account', (
      tester,
    ) async {
      final api = FakeConfigApi()..withoutConfig();
      await _openInitialize(tester, api);

      // A new configuration is not asked about first.
      await _expectRefused(
        tester,
        api,
        'Save Configuration',
        'GR-IR Clearing Account is required.',
      );
    });

    testWidgets('creates the configuration and shows it', (tester) async {
      final api = FakeConfigApi()..withoutConfig();
      await _openInitialize(tester, api);

      await _fillRequired(tester);
      await tester.enterText(_toleranceInput(), '2.5');
      await _tapForToast(
        tester,
        find.widgetWithText(ElevatedButton, 'Save Configuration'),
      );

      final body = _body(api);
      expect(body['company'], ownCompanyId);
      expect(body['default_ap_account'], '11');
      expect(body['grni_ap_account'], '12');
      expect(body['rejected_goods_loss_account'], '13');
      expect(body['purchase_price_variance_account'], '14');
      expect(body['landed_cost_clearing_account'], '15');
      expect(body['input_vat_account'], '16');
      expect(body['ait_payable_account'], '17');
      expect(body['default_grn_journal'], '21');
      expect(body['debit_note_journal'], '22');
      expect(body['vendor_bill_journal'], '23');
      expect(body['employee_purchase_account'], isNull);
      expect(body['price_tolerance_percentage'], '2.500');
      expect(
        find.text('Procurement accounting configuration saved successfully.'),
        findsOneWidget,
      );
      await settleToasts(tester);
      // What the server answered is on the page.
      expect(find.text('Configured'), findsOneWidget);
      expect(find.text('Initialize Configuration'), findsNothing);
    });

    testWidgets('sets the optional accounts too', (tester) async {
      final api = FakeConfigApi()..withoutConfig();
      await _openInitialize(tester, api);

      await _fillRequired(tester);
      await _pick(
        tester,
        'Employee Purchase Account',
        '1.03.001 - Employee Purchase Advance',
      );
      await _pick(
        tester,
        'Purchase Returns Account (not used)',
        '5.03.001 - Other PO Charges',
      );
      await _tapForToast(
        tester,
        find.widgetWithText(ElevatedButton, 'Save Configuration'),
      );

      expect(_body(api)['employee_purchase_account'], '18');
      expect(_body(api)['purchase_returns_account'], '19');
      await settleToasts(tester);
    });

    testWidgets('keeps the form when the server refuses', (tester) async {
      final api = FakeConfigApi()
        ..withoutConfig()
        ..failures[_setEndpoint] = 'Validation failed: bad account';
      await _openInitialize(tester, api);

      await _fillRequired(tester);
      await _tapForToast(
        tester,
        find.widgetWithText(ElevatedButton, 'Save Configuration'),
      );

      expect(find.text('Validation failed: bad account'), findsOneWidget);
      expect(
        find.widgetWithText(ElevatedButton, 'Save Configuration'),
        findsOneWidget,
      );
      await settleToasts(tester);
    });

    testWidgets('will not save for a company with no accounting setup', (
      tester,
    ) async {
      final api = FakeConfigApi()
        ..withoutConfig()
        ..noAccounting = true;
      await _openInitialize(tester, api);

      expect(
        find.textContaining('has no Accounting Configuration yet'),
        findsOneWidget,
      );
      await _expectRefused(
        tester,
        api,
        'Save Configuration',
        'Company Accounting Configuration must be created before saving '
            'procurement accounts.',
      );
    });
  });
}
