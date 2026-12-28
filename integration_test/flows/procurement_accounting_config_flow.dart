// Procurement accounting configuration, end to end: a company with none sets
// it up, reads it on the page, changes an account and the tolerance, and looks
// at its history. A fake ERP keeps the configuration between the steps.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/procurementManagement/procurement_accounting_config_models.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/widgets/erp/erp_widgets.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';

import '../../test/helpers/fake_server.dart';
import '../../test/helpers/procurement_config_fixtures.dart';
import 'app_flows.dart';

/// An ERP whose company has no configuration yet, and which takes one.
class ProcurementConfigBackend {
  Map<String, dynamic>? config;
  final writes = <RecordedRequest>[];
  var historyReads = 0;

  Map<String, dynamic> _page(List<Map<String, dynamic>> all, String? search) {
    final shown = [
      for (final row in all)
        if (search == null ||
            '${row['code']} ${row['name']}'.toLowerCase().contains(
              search.toLowerCase(),
            ))
          row,
    ];
    return {'count': shown.length, 'next': null, 'results': shown};
  }

  /// What the ERP answers for what was sent, with names filled in.
  Map<String, dynamic> _record(Map body) {
    final json = <String, dynamic>{
      'id': configId,
      'company': 'c-1',
      'company_name': 'TCL',
      'price_tolerance_percentage': body['price_tolerance_percentage'],
      'created_at': '2026-12-23T09:00:00+06:00',
      'updated_at': '2026-12-23T09:00:00+06:00',
    };
    for (final field in accountingConfigFields) {
      final id = body[field.key];
      if (id == null) continue;
      final source = (field.isJournal ? configJournals : configAccounts)
          .firstWhere((row) => '${row['id']}' == '$id');
      json[field.key] = source['id'];
      json['${field.key}_name'] = source['name'];
      if (field.isJournal) {
        json['${field.key}_category'] = 'PURCHASE';
      } else {
        json['${field.key}_code'] = source['code'];
      }
    }
    return json;
  }

  FakeResponse? _answer(RecordedRequest r) {
    const base = '/procurement/procurement-accounting-config';
    final query = r.uri.queryParameters;
    if (r.path.endsWith('$base/utils/')) {
      return FakeResponse(200, {
        if (query['static'] == 'true')
          'companies': [
            {'id': 'c-1', 'reference_id': 1, 'company_name': 'TCL'},
          ],
        if (query['accounts'] == 'true')
          'accounts': _page(configAccounts, query['accounts_search']),
        if (query['journal'] == 'true')
          'journal': _page(configJournals, query['journal_search']),
      });
    }
    if (r.method == 'GET' && r.path.endsWith('$base/get-config/')) {
      final saved = config;
      // The server's way of saying there is none.
      return saved == null
          ? const FakeResponse(400, {
              'error': 'No procurement accounting config.',
            })
          : FakeResponse(200, saved);
    }
    if (r.method == 'POST' && r.path.endsWith('$base/set-config/')) {
      writes.add(r);
      final created = config == null;
      config = _record(r.body as Map);
      return FakeResponse(created ? 201 : 200, config);
    }
    if (r.path.endsWith('get-procurement-accounting-config-history/')) {
      historyReads++;
      return const FakeResponse(200, {'history': [], 'total_changes': 0});
    }
    return null;
  }

  void install(FakeServer server) => server.handle(_answer);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  // A toast from the last step may sit over what is tapped next.
  await clearToasts(tester);
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await settle(tester);
}

/// Opens the expandable button, then picks [tooltip] from it.
Future<void> _fab(WidgetTester tester, String tooltip) async {
  await clearToasts(tester);
  if (find.byTooltip('Collapse Actions').evaluate().isEmpty) {
    await tester.tap(find.byTooltip('Open Actions'));
    await settle(tester);
  }
  await tester.tap(find.byTooltip(tooltip));
  await settle(tester);
}

/// Scrolls the page until [finder] is built: a long page builds only what is
/// in view.
Future<void> _see(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    300,
    scrollable: find.byType(Scrollable).first,
  );
  await settle(tester);
}

Finder _picker(String label) =>
    find.byWidgetPredicate((w) => w is ErpPickerField && w.label == label);

/// Opens [label]'s dropdown, searches for the account and picks it.
Future<void> _pick(WidgetTester tester, String label, String option) async {
  await _tap(tester, _picker(label));
  await tester.enterText(
    find.byWidgetPredicate(
      (w) =>
          w is TextField &&
          w.decoration?.hintText == 'Search ${label.toLowerCase()}',
    ),
    option.split(' - ').first,
  );
  await settle(tester);
  // The menu is short on a phone and builds only the rows in view.
  final row = find.text(option).last;
  await tester.scrollUntilVisible(
    row,
    40,
    scrollable: find.byType(Scrollable).last,
  );
  await tester.tap(row);
  await settle(tester);
}

Finder get _tolerance => find.descendant(
  of: find.byWidgetPredicate(
    (w) =>
        w is CustomTextFormField &&
        (w.label?.startsWith('Price Tolerance') ?? false),
  ),
  matching: find.byType(EditableText),
);

/// Types the tolerance, scrolling the sheet to it first: the sheet builds only
/// the fields in view.
Future<void> _enterTolerance(WidgetTester tester, String text) async {
  await tester.scrollUntilVisible(
    _tolerance,
    300,
    scrollable: find.byType(Scrollable).last,
  );
  await tester.enterText(_tolerance, text);
  await settle(tester);
}

void procurementAccountingConfigFlows() {
  testWidgets('a company sets up, reads, changes and audits its configuration', (
    tester,
  ) async {
    final backend = ProcurementConfigBackend();
    await startApp(tester, signedIn: true, configure: backend.install);

    AppRoutes.navigatorKey.currentState!.pushNamed(
      AppRoutes.procurementAccountingConfig,
    );
    await settle(tester);
    expect(
      find.text(
        'This company has no procurement accounting configuration yet.',
      ),
      findsOneWidget,
    );

    // ── Set it up ───────────────────────────────────────────────────────────
    await _tap(tester, find.text('Initialize Configuration'));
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
    await _enterTolerance(tester, '3.5');
    await _tap(
      tester,
      find.widgetWithText(ElevatedButton, 'Save Configuration'),
    );

    expect(backend.writes.single.method, 'POST');
    final created = backend.writes.single.body as Map;
    expect(created['company'], 'c-1');
    expect(created['default_ap_account'], '11');
    expect(created['vendor_bill_journal'], '23');
    expect(created['employee_purchase_account'], isNull);
    expect(created['price_tolerance_percentage'], '3.500');

    // ── Read it ─────────────────────────────────────────────────────────────
    expect(find.text('Configured'), findsOneWidget);
    expect(find.text('1.01.001 - GR-IR Clearing'), findsOneWidget);
    expect(find.text('2.01.002 - Landed Cost Clearing'), findsOneWidget);
    expect(find.text('VB - Vendor Bill Journal'), findsNothing);
    expect(find.text('Vendor Bill Journal (PURCHASE)'), findsOneWidget);
    await _see(tester, find.text('3.500 %'));
    expect(find.text('3.500 %'), findsOneWidget);

    // ── Change an account and the tolerance ─────────────────────────────────
    await _fab(tester, 'Edit Configuration');
    // On a phone the open menu of a field that already has a value has no
    // room for a second row (the widget tests pick through the menu), so the
    // choice is made on the field.
    tester
        .widget<ErpPickerField>(_picker('Accounts Payable (real AP)'))
        .onChanged('15');
    await settle(tester);
    await _enterTolerance(tester, '0.0571');
    await _tap(tester, find.widgetWithText(ElevatedButton, 'Save Changes'));
    await _tap(
      tester,
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Save'),
      ),
    );

    expect(backend.writes, hasLength(2));
    final changed = backend.writes.last.body as Map;
    expect(changed['grni_ap_account'], '15');
    expect(changed['landed_cost_clearing_account'], '15');
    expect(changed['price_tolerance_percentage'], '0.058');
    expect(find.text('2.01.002 - Landed Cost Clearing'), findsNWidgets(2));
    expect(find.text('2.01.001 - Accounts Payable'), findsNothing);
    await _see(tester, find.text('0.058 %'));
    expect(find.text('0.058 %'), findsOneWidget);

    // ── Look at its history ─────────────────────────────────────────────────
    await _fab(tester, 'Audit History');
    expect(backend.historyReads, 1);
  });
}
