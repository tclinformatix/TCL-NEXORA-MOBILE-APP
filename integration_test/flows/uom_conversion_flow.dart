// Unit conversions, end to end: a formula rule is built with the toolbox and
// tried out, read on its own page, changed to a factor, found through the
// list's filters and deleted. A fake ERP keeps the rules between the steps.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/inventoryManagement/uom_conversion_details_screen.dart';
import 'package:nexora/widgets/erp/erp_widgets.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';

import '../../test/helpers/fake_server.dart';
import 'app_flows.dart';

/// An ERP with three units and one rule between two of them.
class UomConversionBackend {
  static const _units = {
    'u-kg': ('Kilogram', 'kg'),
    'u-g': ('Gram', 'g'),
    'u-lb': ('Pound', 'lb'),
  };

  final rules = <Map<String, dynamic>>[
    _rule('r-1', {
      'from_uom': 'u-kg',
      'to_uom': 'u-g',
      'conversion_type': 'FACTOR',
      'factor': 1000,
      'is_active': true,
    }),
  ];
  final writes = <RecordedRequest>[];
  var _next = 2;

  /// A rule as the serializer sends it, from what was posted.
  static Map<String, dynamic> _rule(String id, Map<String, dynamic> body) {
    final (fromName, fromSymbol) = _units[body['from_uom']]!;
    final (toName, toSymbol) = _units[body['to_uom']]!;
    final factor = body['factor'];
    return {
      'id': id,
      'company': 'c-1',
      'company_name': 'TCL',
      'from_uom': body['from_uom'],
      'from_uom_name': fromName,
      'from_uom_symbol': fromSymbol,
      'to_uom': body['to_uom'],
      'to_uom_name': toName,
      'to_uom_symbol': toSymbol,
      'conversion_type': body['conversion_type'],
      'conversion_type_display': body['conversion_type'] == 'FACTOR'
          ? 'Linear factor'
          : 'Algebraic formula',
      'factor': factor == null ? null : (factor as num).toStringAsFixed(3),
      'formula': body['formula'] ?? '',
      'inverse_formula': body['inverse_formula'] ?? '',
      'is_active': body['is_active'],
    };
  }

  FakeResponse? _answer(RecordedRequest r) {
    const base = '/inventory-management/uom-conversion';
    if (r.path.endsWith('$base/utils/')) {
      if (r.uri.queryParameters['uom'] == 'true') {
        return FakeResponse(200, {
          'uom': {
            'count': _units.length,
            'next': null,
            'results': [
              for (final entry in _units.entries)
                {
                  'id': entry.key,
                  'name': entry.value.$1,
                  'symbol': entry.value.$2,
                },
            ],
          },
        });
      }
      return const FakeResponse(200, {
        'companies': [
          {'id': 'c-1', 'reference_id': 1, 'company_name': 'TCL'},
        ],
      });
    }
    if (r.path.endsWith('$base/fetch-conversions/')) {
      final query = r.uri.queryParameters;
      final found = [
        for (final rule in rules)
          if ((query['from_uom'] == null ||
                  rule['from_uom'] == query['from_uom']) &&
              (query['to_uom'] == null || rule['to_uom'] == query['to_uom']))
            rule,
      ];
      return FakeResponse(200, {
        'count': found.length,
        'total_pages': 1,
        'current_page': 1,
        'next': null,
        'results': found,
      });
    }
    if (r.method == 'POST' && r.path.endsWith('$base/create-conversion/')) {
      writes.add(r);
      final body = Map<String, dynamic>.from(r.body as Map);
      if (rules.any(
        (rule) =>
            rule['from_uom'] == body['from_uom'] &&
            rule['to_uom'] == body['to_uom'],
      )) {
        return const FakeResponse(400, {
          'error':
              'A conversion between these units already exists for this '
              'company.',
        });
      }
      final rule = _rule('r-${_next++}', body);
      rules.add(rule);
      return FakeResponse(201, rule);
    }
    final record = RegExp(
      '$base/([^/]+)/(details|update-conversion|delete-conversion)/\$',
    ).firstMatch(r.path);
    if (record == null) return null;
    final id = record.group(1)!;
    final index = rules.indexWhere((rule) => rule['id'] == id);
    if (index < 0) {
      return const FakeResponse(404, {'error': 'UoM Conversion not found.'});
    }
    switch ((r.method, record.group(2))) {
      case ('GET', 'details'):
        return FakeResponse(200, rules[index]);
      case ('PATCH', 'update-conversion'):
        writes.add(r);
        final before = rules[index];
        rules[index] = _rule(id, {
          ...before,
          'factor': null,
          ...r.body as Map<String, dynamic>,
        });
        return FakeResponse(200, {'message': 'ok', 'data': rules[index]});
      case ('DELETE', 'delete-conversion'):
        writes.add(r);
        rules.removeAt(index);
        return const FakeResponse(200, {'message': 'Deleted'});
    }
    return null;
  }

  void install(FakeServer server) => server.handle(_answer);
}

/// Scrolls the form sheet, if one is open, until [finder] is on it: a tall
/// form builds its lower part only once it is scrolled to.
Future<void> _reveal(WidgetTester tester, Finder finder) async {
  final sheet = find.descendant(
    of: find.byType(ErpFormSheet),
    matching: find.byType(Scrollable),
  );
  if (finder.evaluate().isEmpty && sheet.evaluate().isNotEmpty) {
    await tester.scrollUntilVisible(finder, 200, scrollable: sheet.first);
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  // A toast from the last step may sit over what is tapped next.
  await clearToasts(tester);
  await _reveal(tester, finder);
  await tester.ensureVisible(finder);
  await settle(tester);
  await tester.tap(finder);
  await settle(tester);
}

/// Opens the expandable button if it is shut, then picks [tooltip] from it.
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

/// Opens the dropdown showing [shown] and picks [option].
Future<void> _choose(WidgetTester tester, String shown, String option) async {
  await _tap(tester, find.text(shown).last);
  await tester.tap(find.text(option).last);
  await settle(tester);
}

Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is CustomTextFormField && w.label == label,
  ),
  matching: find.byType(EditableText),
);

Finder _button(String label) => find.widgetWithText(ElevatedButton, label);

Finder _key(String label) => find.byKey(ValueKey('formula-key:$label'));

Finder _confirm(String label) => find
    .descendant(of: find.byType(AlertDialog), matching: find.text(label))
    .last;

void uomConversionFlows() {
  testWidgets('a rule is built, changed, found and deleted', (tester) async {
    final backend = UomConversionBackend();
    await startApp(tester, signedIn: true, configure: backend.install);

    AppRoutes.navigatorKey.currentState!.pushNamed(AppRoutes.uomConversion);
    await settle(tester);
    expect(find.text('Kilogram (kg) → Gram (g)'), findsOneWidget);

    // ── A second rule between the same units is refused ─────────────────────
    await _fab(tester, 'Create Conversion');
    await _choose(tester, 'Select From UOM', 'Kilogram (kg)');
    await _choose(tester, 'Select To UOM', 'Gram (g)');
    await tester.enterText(_field('Factor'), '999');
    await clearToasts(tester);
    await _reveal(tester, _button('Create Conversion'));
    await tester.ensureVisible(_button('Create Conversion'));
    await settle(tester);
    await tester.tap(_button('Create Conversion'));
    await settle(tester);
    expect(find.textContaining('already exists'), findsOneWidget);

    // ── The same form, now pounds by a formula, typed with the toolbox ──────
    await _choose(tester, 'Gram (g)', 'Pound (lb)');
    await _tap(tester, find.text('Algebraic formula'));
    for (final part in ['x', '*']) {
      await _tap(tester, _key(part));
    }
    await tester.enterText(
      _field('Formula (Forward)'),
      '${tester.widget<EditableText>(_field('Formula (Forward)')).controller.text}2.2',
    );
    await tester.enterText(_field('Inverse Formula'), 'x / 2.2');
    await settle(tester);
    expect(find.text('1 kg → 2.2 lb'), findsOneWidget);
    expect(find.text('1 lb → 0.4545 kg'), findsOneWidget);
    await _tap(tester, _button('Create Conversion'));

    expect(backend.writes.last.body, {
      'company': 'c-1',
      'from_uom': 'u-kg',
      'to_uom': 'u-lb',
      'conversion_type': 'FORMULA',
      'is_active': true,
      'formula': 'x * 2.2',
      'inverse_formula': 'x / 2.2',
    });
    expect(find.byType(UomConversionDetailsScreen), findsOneWidget);
    expect(find.text('kg → lb'), findsOneWidget);

    // ── Changed to a factor and switched off, after being asked ─────────────
    await _fab(tester, 'Edit Conversion');
    await _tap(tester, find.text('Linear factor').last);
    await tester.enterText(_field('Factor'), '2.205');
    await _tap(tester, find.byType(Switch));
    await _tap(tester, _button('Save Changes'));
    await _tap(tester, _confirm('Save'));

    expect(backend.writes.last.method, 'PATCH');
    expect(backend.writes.last.body, {
      'conversion_type': 'FACTOR',
      'is_active': false,
      'factor': 2.205,
    });
    expect(find.text('1 kg = 2.205 lb'), findsOneWidget);
    expect(find.text('Inactive'), findsOneWidget);

    // The list behind has read it again.
    await clearToasts(tester);
    await _closeFab(tester);
    AppRoutes.navigatorKey.currentState!.pop();
    await settle(tester);
    expect(find.text('Kilogram (kg) → Pound (lb)'), findsOneWidget);
    await _closeFab(tester);

    // ── Found by its unit, and deleted ──────────────────────────────────────
    await _tap(tester, find.byTooltip('Filters'));
    await _choose(tester, 'All To UOMs', 'Pound (lb)');
    await tester.tapAt(const Offset(5, 400));
    await settle(tester);
    expect(find.text('Kilogram (kg) → Gram (g)'), findsNothing);

    await _tap(
      tester,
      find.byTooltip('Actions for Kilogram (kg) → Pound (lb)'),
    );
    await _tap(tester, find.text('Delete'));
    await _tap(tester, _confirm('Delete'));

    expect(backend.writes.last.method, 'DELETE');
    expect(find.text('No conversions match these filters.'), findsOneWidget);
    expect(backend.rules.map((r) => r['id']), ['r-1']);
    await clearToasts(tester);
  });
}
