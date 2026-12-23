// Terms and conditions, end to end: procurement writes a template (bold text,
// one supplier), reads it on its own page, rewrites it and switches it off,
// then deletes it. A fake ERP keeps the templates between the steps.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/procurementManagement/terms_and_conditions_details_screen.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/rich_text/rich_text_editor.dart';

import '../../test/helpers/fake_server.dart';
import '../../test/helpers/terms_fixtures.dart';
import 'app_flows.dart';

/// An ERP that holds one template already and takes more.
class TermsBackend {
  final templates = <Map<String, dynamic>>[
    termsRecordJson(
      id: 'terms-1',
      title: 'Import Terms',
      text: '<p>Letter of credit</p>',
      suppliers: const [],
      updated: false,
    ),
  ];
  final writes = <RecordedRequest>[];

  static const _suppliers = [
    {'id': 'sup-1', 'supplier_name': 'Acme Traders'},
    {'id': 'sup-2', 'supplier_name': 'Bright Supplies'},
  ];

  Map<String, dynamic> _row(Map<String, dynamic> record) => termsRowJson(
    id: record['id'] as String,
    title: record['title'] as String,
    active: record['is_active'] as bool,
  );

  Map<String, dynamic> _supplierRows(List ids) => {
    'for_supplier': [
      for (final supplier in _suppliers)
        if (ids.contains(supplier['id'])) supplier,
    ],
  };

  FakeResponse? _answer(RecordedRequest r) {
    const base = '/procurement/terms-and-conditions';
    if (r.path.endsWith('$base/utility-informations/')) {
      final query = r.uri.queryParameters;
      return FakeResponse(200, {
        if (query['static'] == 'true')
          'companies': [
            {'id': 'c-1', 'reference_id': 1, 'company_name': 'TCL'},
          ],
        if (query['suppliers'] == 'true')
          'suppliers': {'count': 2, 'next': null, 'results': _suppliers},
      });
    }
    if (r.method == 'GET' && r.path.endsWith('$base/list/')) {
      final active = r.uri.queryParameters['is_active'];
      final rows = [
        for (final t in templates)
          if (active == null || '${t['is_active']}' == active) _row(t),
      ];
      return FakeResponse(200, {
        'count': rows.length,
        'total_pages': 1,
        'current_page': 1,
        'next': null,
        'results': rows,
      });
    }
    if (r.method == 'POST' && r.path.endsWith('$base/create/')) {
      writes.add(r);
      final body = r.body as Map;
      final record = {
        ...termsRecordJson(id: 'terms-9', updated: false),
        'title': body['title'],
        'terms_and_conditions': body['terms_and_conditions'],
        'is_active': body['is_active'],
        ..._supplierRows(body['for_supplier'] as List),
      };
      templates.add(record);
      return FakeResponse(200, record);
    }
    final record = RegExp(
      '$base/([^/]+)/(details|update|delete)/\$',
    ).firstMatch(r.path);
    if (record == null) return null;
    final id = record.group(1)!;
    final index = templates.indexWhere((t) => t['id'] == id);
    if (index < 0) return const FakeResponse(404, {'detail': 'Gone'});
    switch ((r.method, record.group(2))) {
      case ('GET', 'details'):
        return FakeResponse(200, templates[index]);
      case ('PATCH', 'update'):
        writes.add(r);
        final body = r.body as Map;
        templates[index] = {
          ...templates[index],
          'title': body['title'],
          'terms_and_conditions': body['terms_and_conditions'],
          'is_active': body['is_active'],
          ..._supplierRows(body['for_supplier'] as List),
          'updated_at': '2026-12-23T10:00:00+06:00',
          'updated_by_name': 'Salma Akter',
        };
        return const FakeResponse(200, {'message': 'Updated'});
      case ('DELETE', 'delete'):
        writes.add(r);
        templates.removeAt(index);
        return const FakeResponse(200, {'success': 'Deleted'});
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

/// The open button's backdrop covers the page: a tap beside it closes it.
Future<void> _closeFab(WidgetTester tester) async {
  if (find.byTooltip('Collapse Actions').evaluate().isEmpty) return;
  await tester.tapAt(const Offset(200, 400));
  await settle(tester);
}

Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is CustomTextFormField && (w.label?.startsWith(label) ?? false),
  ),
  matching: find.byType(EditableText),
);

Finder get _terms => find.descendant(
  of: find.byType(RichTextEditor),
  matching: find.byType(EditableText),
);

void termsAndConditionsFlows() {
  testWidgets('a template is written, read, rewritten, switched off and deleted', (
    tester,
  ) async {
    final backend = TermsBackend();
    await startApp(tester, signedIn: true, configure: backend.install);

    AppRoutes.navigatorKey.currentState!.pushNamed(
      AppRoutes.termsAndConditions,
    );
    await settle(tester);
    expect(find.text('Import Terms'), findsOneWidget);

    // ── Write one: bold text and a supplier ─────────────────────────────────
    await _fab(tester, 'Create Terms & Conditions');
    await tester.enterText(_field('Title'), 'Local Purchase Terms');
    await tester.enterText(_terms, 'Net 30 days');
    await settle(tester);
    tester.widget<EditableText>(_terms).controller.selection =
        const TextSelection(baseOffset: 0, extentOffset: 6);
    await _tap(tester, find.byTooltip('Bold'));
    await _tap(tester, find.text('Every supplier'));
    await _tap(tester, find.text('Acme Traders').last);
    await tester.tapAt(const Offset(5, 5));
    await settle(tester);
    await _tap(tester, find.widgetWithText(ElevatedButton, 'Create Template'));

    expect(backend.writes.single.method, 'POST');
    final created = backend.writes.single.body as Map;
    expect(
      created['terms_and_conditions'],
      '<p><strong>Net 30</strong> days</p>',
    );
    expect(created['for_supplier'], ['sup-1']);
    // The new template opens on its own page.
    expect(find.byType(TermsAndConditionsDetailsScreen), findsOneWidget);
    expect(find.text('Local Purchase Terms'), findsWidgets);
    expect(
      find.textContaining('Net 30 days', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('Acme Traders'), findsOneWidget);
    expect(find.text('Active'), findsOneWidget);

    // ── Rewrite it and switch it off ────────────────────────────────────────
    await _fab(tester, 'Edit Terms & Conditions');
    await tester.enterText(_terms, 'Cash on delivery');
    await settle(tester);
    await _tap(tester, find.byType(Switch));
    await _tap(tester, find.widgetWithText(ElevatedButton, 'Save Changes'));
    await _tap(
      tester,
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Save'),
      ),
    );
    expect(
      find.textContaining('Cash on delivery', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('Inactive'), findsOneWidget);
    expect(find.text('Updated By'), findsOneWidget);

    // ── Back on the list the filter finds it among the inactive ─────────────
    await _closeFab(tester);
    await _tap(tester, find.byTooltip('Back'));
    expect(find.text('Local Purchase Terms'), findsOneWidget);
    // The list's button is still open too.
    await _closeFab(tester);
    await _tap(tester, find.byTooltip('Filters'));
    await _tap(tester, find.text('All Statuses'));
    await _tap(tester, find.text('Inactive').last);
    expect(find.text('Local Purchase Terms'), findsOneWidget);
    expect(find.text('Import Terms'), findsNothing);
    await _tap(tester, find.text('Reset Filters'));
    // The filter sheet stays open: close it.
    await tester.tapAt(const Offset(5, 5));
    await settle(tester);
    expect(find.text('Import Terms'), findsOneWidget);

    // ── Delete it from its card ─────────────────────────────────────────────
    await _tap(tester, find.byTooltip('Actions for Local Purchase Terms'));
    await _tap(tester, find.text('Delete'));
    await _tap(
      tester,
      find
          .descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Delete'),
          )
          .last,
    );
    expect(backend.writes.map((w) => w.method), ['POST', 'PATCH', 'DELETE']);
    expect(backend.templates.map((t) => t['id']), ['terms-1']);
    expect(find.text('Local Purchase Terms'), findsNothing);
    expect(find.text('Import Terms'), findsOneWidget);
    await clearToasts(tester);
  });
}
