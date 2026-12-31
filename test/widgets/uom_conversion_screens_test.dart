import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/inventoryManagement/uom_conversion_details_screen.dart';
import 'package:nexora/screens/inventoryManagement/uom_conversion_screen.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';

import '../helpers/requisition_fixtures.dart' show ApiCall;
import '../helpers/requisition_test_app.dart'
    show settleToasts, tap, tapFabAction;
import '../helpers/uom_conversion_fixtures.dart';
import '../helpers/uom_fixtures.dart' show openUomPage;

Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is CustomTextFormField && w.label == label,
  ),
  matching: find.byType(EditableText),
);

Finder _button(String label) => find.widgetWithText(ElevatedButton, label);

Iterable<ApiCall> _writes(FakeUomConversionApi api) =>
    api.calls.where((c) => c.method != 'GET');

Iterable<ApiCall> _reads(FakeUomConversionApi api, String endpoint) =>
    api.calls.where((c) => c.method == 'GET' && c.endpoint == endpoint);

/// Opens the dropdown showing [hint] and picks [option].
Future<void> _choose(WidgetTester tester, String hint, String option) async {
  await tester.ensureVisible(find.text(hint));
  await tap(tester, find.text(hint));
  await tap(tester, find.text(option).last);
}

/// Taps and pumps only while the toast it raises is still up.
Future<void> _tapForToast(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// The confirmation dialog's own button, not one behind it.
Finder _confirm(String label) => find
    .descendant(of: find.byType(AlertDialog), matching: find.text(label))
    .last;

/// Brings [finder] into view in the form sheet and taps it.
Future<void> _press(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tap(tester, finder);
}

/// The toolbox key labelled [label].
Finder _key(String label) => find.byKey(ValueKey('formula-key:$label'));

String _textOf(WidgetTester tester, String label) =>
    tester.widget<EditableText>(_field(label)).controller.text;

/// The colour of each part of the text in the field [label], by the part.
Map<String, Color?> _colours(WidgetTester tester, String label) {
  final field = _field(label);
  final span = tester
      .widget<EditableText>(field)
      .controller
      .buildTextSpan(context: tester.element(field), withComposing: false);
  return {
    for (final part in span.children!.cast<TextSpan>())
      part.text!.trim(): part.style!.color,
  };
}

/// The colour of the label on the toolbox key [label].
Color? _keyColour(WidgetTester tester, String label) => tester
    .widget<RichText>(
      find.descendant(of: _key(label), matching: find.byType(RichText)),
    )
    .text
    .style!
    .color;

const _kilogramCard = 'Kilogram (kg) → Gram (g)';
const _celsiusCard = 'Celsius (C) → Fahrenheit (F)';

void main() {
  late FakeUomConversionApi api;

  setUp(() => api = FakeUomConversionApi());

  Future<void> openList(WidgetTester tester, {Set<String> denied = const {}}) =>
      openUomPage(tester, api, const UomConversionScreen(), denied: denied);

  Future<void> openDetails(
    WidgetTester tester, {
    String id = conversionId,
    Set<String> denied = const {},
  }) => openUomPage(
    tester,
    api,
    UomConversionDetailsScreen(id: id),
    denied: denied,
  );

  Future<void> openCreate(WidgetTester tester) async {
    await openList(tester);
    await tapFabAction(tester, 'Create Conversion');
  }

  group('the list', () {
    testWidgets('shows the own company\'s rules, by factor and by formula', (
      tester,
    ) async {
      await openList(tester);

      expect(find.text('UOM Conversion'), findsOneWidget);
      expect(find.text(_kilogramCard), findsOneWidget);
      expect(find.text('Linear factor'), findsOneWidget);
      expect(find.textContaining('1000', findRichText: true), findsOneWidget);
      expect(find.text(_celsiusCard), findsOneWidget);
      expect(
        find.textContaining('x * 1.8 + 32', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.textContaining('(x - 32) / 1.8', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('Active'), findsOneWidget);
      expect(find.text('Inactive'), findsOneWidget);
      final query = _reads(api, ApiEndpoints.uomConversionList).single.query;
      expect(query['company_id'], ownCompanyId);
      expect(query['page'], 1);
    });

    testWidgets('has no search box, as the server searches nothing', (
      tester,
    ) async {
      await openList(tester);

      expect(find.byType(CustomTextFormField), findsNothing);
      expect(find.byTooltip('Filters'), findsOneWidget);
    });

    testWidgets('filters by the two units, and resets', (tester) async {
      await openList(tester);

      await tap(tester, find.byTooltip('Filters'));
      await _choose(tester, 'All From UOMs', 'Celsius (C)');

      expect(
        _reads(api, ApiEndpoints.uomConversionList).last.query['from_uom'],
        celsiusId,
      );
      expect(find.text(_celsiusCard), findsOneWidget);
      expect(find.text(_kilogramCard), findsNothing);

      await _choose(tester, 'All To UOMs', 'Gram (g)');
      final query = _reads(api, ApiEndpoints.uomConversionList).last.query;
      expect(query['from_uom'], celsiusId);
      expect(query['to_uom'], gramId);
      expect(find.text('No conversions match these filters.'), findsOneWidget);

      await tap(tester, find.text('Reset Filters'));
      final reset = _reads(api, ApiEndpoints.uomConversionList).last.query;
      expect(reset.containsKey('from_uom'), isFalse);
      expect(reset.containsKey('to_uom'), isFalse);
      expect(find.text(_kilogramCard), findsOneWidget);
    });

    testWidgets('says when the company has no rules', (tester) async {
      api.rows = [];
      await openList(tester);

      expect(find.text('No UOM Conversions Found.'), findsOneWidget);
    });

    testWidgets('shows the server\'s refusal and reads again on retry', (
      tester,
    ) async {
      api.failures[ApiEndpoints.uomConversionList] = 'Conversions are down.';
      await openList(tester);

      expect(find.text('Conversions are down.'), findsOneWidget);

      api.failures.clear();
      await tap(tester, find.text('Retry'));
      expect(find.text(_kilogramCard), findsOneWidget);
    });

    testWidgets('a card opens the rule, and the list reads again after', (
      tester,
    ) async {
      await openList(tester);

      await tap(tester, find.text(_kilogramCard));
      expect(
        find.text('opened ${AppRoutes.uomConversionDetails} $conversionId'),
        findsOneWidget,
      );

      api.rows = [conversionJson(factor: '999.500')];
      AppRoutes.navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
      expect(find.textContaining('999.5', findRichText: true), findsOneWidget);
    });

    testWidgets('a user who may not view sees no rules and no actions', (
      tester,
    ) async {
      await openList(tester, denied: {'view'});

      expect(find.text(_kilogramCard), findsNothing);
      expect(find.byTooltip('Filters'), findsNothing);
      expect(find.byTooltip('Open Actions'), findsNothing);
      expect(_reads(api, ApiEndpoints.uomConversionList), isEmpty);
    });

    testWidgets('deletes from the card menu after asking', (tester) async {
      await openList(tester);

      await tap(tester, find.byTooltip('Actions for $_kilogramCard'));
      await tap(tester, find.text('Delete'));
      expect(
        find.text(
          'Are you sure you want to delete the conversion from "Kilogram" '
          'to "Gram"?',
        ),
        findsOneWidget,
      );
      await tap(tester, find.text('Cancel'));
      expect(_writes(api), isEmpty);

      await tap(tester, find.byTooltip('Actions for $_kilogramCard'));
      await tap(tester, find.text('Delete'));
      api.rows = [formulaConversionJson()];
      await _tapForToast(tester, _confirm('Delete'));

      expect(
        _writes(api).single.endpoint,
        ApiEndpoints.uomConversionDelete(conversionId),
      );
      expect(find.text('UOM Conversion deleted successfully.'), findsOneWidget);
      expect(find.text(_kilogramCard), findsNothing);
      await settleToasts(tester);
    });

    testWidgets('a rule that is referenced stays, with the reason', (
      tester,
    ) async {
      api.failures[ApiEndpoints.uomConversionDelete(conversionId)] =
          'Cannot delete this conversion. It is referenced by other records.';
      await openList(tester);

      await tap(tester, find.byTooltip('Actions for $_kilogramCard'));
      await tap(tester, find.text('Delete'));
      await _tapForToast(tester, _confirm('Delete'));

      expect(find.textContaining('is referenced by'), findsOneWidget);
      expect(find.text(_kilogramCard), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('opens one rule\'s history, and all of them', (tester) async {
      await openList(tester);

      await tap(tester, find.byTooltip('Actions for $_kilogramCard'));
      await tap(tester, find.text('View History'));
      expect(find.text('UOM Conversion History'), findsOneWidget);
      expect(
        _reads(api, ApiEndpoints.uomConversionHistoryById(conversionId)),
        hasLength(1),
      );
      await tap(tester, find.byTooltip('Close').first);

      await tapFabAction(tester, 'View All History');
      expect(_reads(api, ApiEndpoints.uomConversionHistory), hasLength(1));
    });

    testWidgets('offers only what the user may do', (tester) async {
      await openList(
        tester,
        denied: {'create', 'delete', 'audit-view', 'audit-view-model'},
      );

      expect(find.text(_kilogramCard), findsOneWidget);
      expect(find.byTooltip('Actions for $_kilogramCard'), findsNothing);
      expect(find.byTooltip('Open Actions'), findsNothing);
      expect(find.byTooltip('Create Conversion'), findsNothing);
      expect(find.byTooltip('View All History'), findsNothing);
    });
  });

  group('creating by a factor', () {
    testWidgets('sends the units, type and factor, then opens the rule', (
      tester,
    ) async {
      await openCreate(tester);

      await _choose(tester, 'Select From UOM', 'Kilogram (kg)');
      await _choose(tester, 'Select To UOM', 'Gram (g)');
      await tester.enterText(_field('Factor'), '1000');
      await tester.pump();
      expect(find.text('1 kg = 1000 g'), findsOneWidget);
      await _press(tester, _button('Create Conversion'));

      final write = _writes(api).single;
      expect(write.method, 'POST');
      expect(write.endpoint, ApiEndpoints.uomConversionCreate);
      expect(write.data, {
        'company': ownCompanyId,
        'from_uom': kilogramId,
        'to_uom': gramId,
        'conversion_type': 'FACTOR',
        'is_active': true,
        'factor': 1000.0,
      });
      expect(
        find.text('opened ${AppRoutes.uomConversionDetails} conv-9'),
        findsOneWidget,
      );
      await settleToasts(tester);
    });

    testWidgets('starts from the list\'s filters', (tester) async {
      await openList(tester);
      await tap(tester, find.byTooltip('Filters'));
      await _choose(tester, 'All From UOMs', 'Kilogram (kg)');
      // Close the drawer.
      await tester.tapAt(const Offset(5, 500));
      await tester.pumpAndSettle();

      await tapFabAction(tester, 'Create Conversion');
      await _choose(tester, 'Select To UOM', 'Gram (g)');
      await tester.enterText(_field('Factor'), '1.5');
      await _press(tester, _button('Create Conversion'));

      expect(_writes(api).single.data!['from_uom'], kilogramId);
      await settleToasts(tester);
    });

    testWidgets('keeps three decimal places', (tester) async {
      await openCreate(tester);

      await tester.enterText(_field('Factor'), '1.2345');

      expect(_textOf(tester, 'Factor'), '1.234');
    });

    testWidgets('a cleared unit is no longer picked', (tester) async {
      await openCreate(tester);
      await _choose(tester, 'Select From UOM', 'Kilogram (kg)');
      await _choose(tester, 'Select To UOM', 'Gram (g)');
      await tester.enterText(_field('Factor'), '2');

      await _press(tester, find.byTooltip('Clear').first);
      await _tapForToast(tester, _button('Create Conversion'));

      expect(find.text('Please select both From and To UOMs.'), findsOneWidget);
      expect(_writes(api), isEmpty);
      await settleToasts(tester);
    });

    testWidgets('can be made inactive', (tester) async {
      await openCreate(tester);
      await _choose(tester, 'Select From UOM', 'Kilogram (kg)');
      await _choose(tester, 'Select To UOM', 'Gram (g)');
      await tester.enterText(_field('Factor'), '2');
      await _press(tester, find.byType(Switch));
      await _press(tester, _button('Create Conversion'));

      expect(_writes(api).single.data!['is_active'], isFalse);
      await settleToasts(tester);
    });

    for (final (name, from, to, factor, message) in const [
      (
        'both units',
        'Kilogram (kg)',
        null,
        '2',
        'Please select both From and To UOMs.',
      ),
      (
        'two different units',
        'Gram (g)',
        'Gram (g)',
        '2',
        'From UOM and To UOM cannot be the same.',
      ),
      (
        'a factor',
        'Kilogram (kg)',
        'Gram (g)',
        '',
        'Factor must be a valid number greater than 0.',
      ),
      (
        'a factor above zero',
        'Kilogram (kg)',
        'Gram (g)',
        '0',
        'Factor must be a valid number greater than 0.',
      ),
    ]) {
      testWidgets('needs $name', (tester) async {
        await openCreate(tester);
        await _choose(tester, 'Select From UOM', from);
        if (to != null) await _choose(tester, 'Select To UOM', to);
        await tester.enterText(_field('Factor'), factor);
        await _tapForToast(tester, _button('Create Conversion'));

        expect(find.text(message), findsOneWidget);
        expect(_writes(api), isEmpty);
        expect(_button('Create Conversion'), findsOneWidget);
        await settleToasts(tester);
      });
    }

    testWidgets('keeps the form open and says why the server refused', (
      tester,
    ) async {
      api.failures[ApiEndpoints.uomConversionCreate] =
          'A conversion between these units already exists for this company.';
      await openCreate(tester);
      await _choose(tester, 'Select From UOM', 'Kilogram (kg)');
      await _choose(tester, 'Select To UOM', 'Gram (g)');
      await tester.enterText(_field('Factor'), '1000');
      await _tapForToast(tester, _button('Create Conversion'));

      expect(find.textContaining('already exists'), findsOneWidget);
      expect(_button('Create Conversion'), findsOneWidget);
      await settleToasts(tester);
    });
  });

  group('creating by a formula', () {
    Future<void> openFormula(WidgetTester tester) async {
      await openCreate(tester);
      await _choose(tester, 'Select From UOM', 'Celsius (C)');
      await _choose(tester, 'Select To UOM', 'Fahrenheit (F)');
      await _press(tester, find.text('Algebraic formula').last);
    }

    testWidgets('sends both formulas and no factor', (tester) async {
      await openFormula(tester);

      await tester.enterText(_field('Formula (Forward)'), ' x * 1.8 + 32 ');
      await tester.enterText(_field('Inverse Formula'), '(x - 32) / 1.8');
      await tester.pump();
      await _press(tester, _button('Create Conversion'));

      expect(_writes(api).single.data, {
        'company': ownCompanyId,
        'from_uom': celsiusId,
        'to_uom': fahrenheitId,
        'conversion_type': 'FORMULA',
        'is_active': true,
        'formula': 'x * 1.8 + 32',
        'inverse_formula': '(x - 32) / 1.8',
      });
      await settleToasts(tester);
    });

    testWidgets('works both directions out as the user types', (tester) async {
      await openFormula(tester);

      expect(find.text('Empty formula'), findsNWidgets(2));
      expect(find.text('No formula entered'), findsNWidgets(2));
      expect(find.text('Use x for the Celsius value.'), findsOneWidget);
      expect(find.text('Use x for the Fahrenheit value.'), findsOneWidget);

      await tester.enterText(_field('Formula (Forward)'), 'x * 1.8 + 32');
      await tester.enterText(_field('Inverse Formula'), '(x - 32) / 1.8');
      await tester.pump();

      expect(find.text('Valid syntax'), findsNWidgets(2));
      expect(find.text('1 C → 33.8 F'), findsOneWidget);
      expect(find.text('1 * 1.8 + 32 = 33.8'), findsOneWidget);
      expect(find.text('1 F → -17.2222 C'), findsOneWidget);

      await tester.enterText(_field('Test value for x'), '100');
      await tester.pump();
      expect(find.text('100 C → 212 F'), findsOneWidget);

      // A missing sample is not a fault in the formula.
      await tester.enterText(_field('Test value for x'), '');
      await tester.pump();
      expect(find.text('Valid syntax'), findsNWidgets(2));
      expect(find.text('Enter a value in every test field.'), findsNWidgets(2));
    });

    testWidgets('asks for a value only for the measurements named', (
      tester,
    ) async {
      await openFormula(tester);
      expect(_field('Item Weight'), findsNothing);

      await tester.enterText(_field('Formula (Forward)'), 'qty * item_weight');
      await tester.pump();

      expect(_field('Item Weight'), findsOneWidget);
      expect(_field('Item Height'), findsNothing);
      expect(find.text('1 C → 2 F'), findsOneWidget);
      await tester.enterText(_field('Item Weight'), '7.5');
      await tester.pump();
      expect(find.text('1 C → 7.5 F'), findsOneWidget);
    });

    testWidgets('the toolbox types at the cursor of the field in use', (
      tester,
    ) async {
      await openFormula(tester);

      await _press(tester, _key('x'));
      await _press(tester, _key('*'));
      await _press(tester, _key('item_length'));
      expect(_textOf(tester, 'Formula (Forward)'), 'x * item_length');

      await _press(tester, _field('Inverse Formula'));
      expect(
        find.text('Tap to insert at the cursor of the inverse formula:'),
        findsOneWidget,
      );
      await _press(tester, _key('min()'));
      await _press(tester, _key('x'));
      await _press(tester, _key(','));
      await _press(tester, _key('x'));
      await _press(tester, _key(')'));
      expect(_textOf(tester, 'Inverse Formula'), 'min(x, x)');
      expect(_textOf(tester, 'Formula (Forward)'), 'x * item_length');

      // Typed where the cursor was put, not at the end.
      tester
          .widget<EditableText>(_field('Inverse Formula'))
          .controller
          .selection = const TextSelection.collapsed(
        offset: 4,
      );
      await _press(tester, _key('item_width'));
      expect(_textOf(tester, 'Inverse Formula'), 'min(item_widthx, x)');
    });

    testWidgets('colours the text as the keys that type it', (tester) async {
      await openFormula(tester);
      const text = 'min(x, item_weight) ** 2.5 + volume';
      await tester.enterText(_field('Formula (Forward)'), text);
      await tester.pump();

      final colours = _colours(tester, 'Formula (Forward)');
      for (final (part, key) in const [
        ('x', 'x'),
        ('item_weight', 'item_weight'),
        ('**', '**'),
        ('+', '+'),
        ('(', '('),
        (',', ','),
        ('min', 'min()'),
      ]) {
        expect(colours[part], _keyColour(tester, key), reason: part);
        expect(colours[part], isNotNull, reason: part);
      }
      // The three kinds differ, and what is none of them is left alone.
      expect({colours['x'], colours['**'], colours['min']}, hasLength(3));
      expect(colours['2.5'], isNull);
      expect(colours['volume'], isNull);
    });

    testWidgets('colouring loses no character, and keeps the underline', (
      tester,
    ) async {
      await openFormula(tester);
      const text = ' x ^ 2  + abs( qty ) ';
      final field = _field('Formula (Forward)');
      final controller = tester.widget<EditableText>(field).controller;
      controller.value = const TextEditingValue(
        text: text,
        // The keyboard is still composing "abs".
        composing: TextRange(start: 10, end: 13),
      );
      await tester.pump();

      final span = controller.buildTextSpan(
        context: tester.element(field),
        withComposing: true,
      );
      expect(span.toPlainText(), text);
      expect(
        [
          for (final part in span.children!.cast<TextSpan>())
            if (part.style!.decoration == TextDecoration.underline) part.text,
        ].join(),
        'abs',
      );
    });

    testWidgets('a long formula wraps, and takes no line break', (
      tester,
    ) async {
      await openFormula(tester);
      final field = _field('Formula (Forward)');
      final oneLine = tester.getSize(field).height;

      final long = List.filled(20, 'item_weight').join(' + ');
      await tester.enterText(field, long);
      await tester.pumpAndSettle();
      // All of it on screen, over several lines, with nothing to swipe.
      expect(tester.getSize(field).height, greaterThan(oneLine * 4));
      expect(
        tester
            .state<ScrollableState>(
              find.descendant(of: field, matching: find.byType(Scrollable)),
            )
            .position
            .maxScrollExtent,
        0,
      );

      await tester.enterText(field, 'x +\n2');
      await tester.pump();
      expect(_textOf(tester, 'Formula (Forward)'), 'x + 2');
    });

    testWidgets('says what is wrong with a formula', (tester) async {
      await openFormula(tester);

      await tester.enterText(_field('Formula (Forward)'), 'x * volume');
      await tester.pump();
      expect(find.text('"volume" is not a variable.'), findsWidgets);

      await tester.enterText(_field('Formula (Forward)'), 'x / (x - 1)');
      await tester.pump();
      // Readable, so only the try-out says it: the sample value is 1.
      expect(find.text('Valid syntax'), findsOneWidget);
      expect(find.text('Division by zero.'), findsOneWidget);
    });

    for (final (name, formula, inverse, message) in const [
      ('both formulas', 'x', '', 'Formula and Inverse Formula are required.'),
      ('a readable formula', 'x +', 'x', 'The formula expression has errors.'),
      (
        'a readable inverse',
        'x',
        'x ^ 2',
        'The inverse formula expression has errors.',
      ),
    ]) {
      testWidgets('needs $name', (tester) async {
        await openFormula(tester);
        await tester.enterText(_field('Formula (Forward)'), formula);
        await tester.enterText(_field('Inverse Formula'), inverse);
        await _tapForToast(tester, _button('Create Conversion'));

        expect(find.text(message), findsOneWidget);
        expect(_writes(api), isEmpty);
        await settleToasts(tester);
      });
    }

    testWidgets('leaves a result that depends on the values to the server', (
      tester,
    ) async {
      await openFormula(tester);
      // Divides by zero with the sample 1, not with every quantity.
      await tester.enterText(_field('Formula (Forward)'), 'x / (x - 1)');
      await tester.enterText(_field('Inverse Formula'), 'x');
      await _press(tester, _button('Create Conversion'));

      expect(_writes(api), hasLength(1));
      await settleToasts(tester);
    });
  });

  group('the record page', () {
    testWidgets('shows a factor rule', (tester) async {
      await openDetails(tester);

      expect(find.text('kg → g'), findsOneWidget);
      expect(find.text('Conversion Specifications'), findsOneWidget);
      expect(find.text('Kilogram (kg)'), findsOneWidget);
      expect(find.text('Gram (g)'), findsOneWidget);
      expect(find.text('Tanvir Ltd'), findsWidgets);
      expect(find.text('Linear factor'), findsOneWidget);
      expect(find.text('Active'), findsOneWidget);
      expect(find.text('1000'), findsOneWidget);
      expect(find.text('1 kg = 1000 g'), findsOneWidget);
    });

    testWidgets('shows a formula rule', (tester) async {
      api.record = formulaConversionJson();
      await openDetails(tester, id: formulaConversionId);

      expect(find.text('C → F'), findsOneWidget);
      expect(find.text('Formulas'), findsOneWidget);
      expect(find.text('x * 1.8 + 32'), findsOneWidget);
      expect(find.text('(x - 32) / 1.8'), findsOneWidget);
      expect(find.text('Inactive'), findsOneWidget);
    });

    testWidgets('changes the factor after asking, and reads it again', (
      tester,
    ) async {
      await openDetails(tester);

      await tapFabAction(tester, 'Edit Conversion');
      expect(find.text('Edit UOM Conversion'), findsOneWidget);
      // The units are shown and cannot be changed.
      expect(_textOf(tester, 'From UOM'), 'Kilogram (kg)');
      expect(tester.widget<EditableText>(_field('To UOM')).readOnly, isTrue);
      expect(_textOf(tester, 'Factor'), '1000');

      await tester.enterText(_field('Factor'), '999');
      api.record = conversionJson(factor: '999.000');
      await _press(tester, _button('Save Changes'));
      await _tapForToast(tester, _confirm('Save'));

      final write = _writes(api).single;
      expect(write.method, 'PATCH');
      expect(write.endpoint, ApiEndpoints.uomConversionUpdate(conversionId));
      expect(write.data, {
        'conversion_type': 'FACTOR',
        'is_active': true,
        'factor': 999.0,
      });
      expect(find.text('UOM Conversion updated successfully.'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('999'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('edits a formula rule from what it holds', (tester) async {
      api.record = formulaConversionJson();
      await openDetails(tester, id: formulaConversionId);

      await tapFabAction(tester, 'Edit Conversion');
      expect(_textOf(tester, 'Formula (Forward)'), 'x * 1.8 + 32');
      expect(_textOf(tester, 'Inverse Formula'), '(x - 32) / 1.8');
      await tester.enterText(_field('Formula (Forward)'), 'x * 2');
      await _press(tester, _button('Save Changes'));
      await _tapForToast(tester, _confirm('Save'));

      expect(_writes(api).single.data, {
        'conversion_type': 'FORMULA',
        'is_active': false,
        'formula': 'x * 2',
        'inverse_formula': '(x - 32) / 1.8',
      });
      await settleToasts(tester);
    });

    testWidgets('keeps the form open when the server refuses', (tester) async {
      api.failures[ApiEndpoints.uomConversionUpdate(conversionId)] =
          'Factor must be greater than zero.';
      await openDetails(tester);

      await tapFabAction(tester, 'Edit Conversion');
      await _press(tester, _button('Save Changes'));
      await _tapForToast(tester, _confirm('Save'));

      expect(find.text('Factor must be greater than zero.'), findsOneWidget);
      expect(find.text('Edit UOM Conversion'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('deletes the rule and goes back', (tester) async {
      await openList(tester);
      AppRoutes.navigatorKey.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const UomConversionDetailsScreen(id: conversionId),
        ),
      );
      await tester.pumpAndSettle();

      await tapFabAction(tester, 'Delete Conversion');
      await tap(tester, _confirm('Delete'));

      expect(
        _writes(api).single.endpoint,
        ApiEndpoints.uomConversionDelete(conversionId),
      );
      expect(find.byType(UomConversionDetailsScreen), findsNothing);
      await settleToasts(tester);
    });

    testWidgets('opens its history', (tester) async {
      await openDetails(tester);

      await tapFabAction(tester, 'Audit History');

      expect(
        _reads(api, ApiEndpoints.uomConversionHistoryById(conversionId)),
        hasLength(1),
      );
    });

    testWidgets('offers only what the user may do', (tester) async {
      await openDetails(tester, denied: {'update', 'delete', 'audit-view'});

      expect(find.text('Conversion Specifications'), findsOneWidget);
      expect(find.byTooltip('Open Actions'), findsNothing);
      expect(find.byTooltip('Edit Conversion'), findsNothing);
    });

    testWidgets('a user who may not view reads nothing', (tester) async {
      await openDetails(tester, denied: {'view'});

      expect(find.text('Conversion Specifications'), findsNothing);
      expect(
        _reads(api, ApiEndpoints.uomConversionDetails(conversionId)),
        isEmpty,
      );
    });

    testWidgets('shows why it could not be read, and retries', (tester) async {
      api.failures[ApiEndpoints.uomConversionDetails(conversionId)] =
          'UoM Conversion not found.';
      await openDetails(tester);

      expect(find.text('UoM Conversion not found.'), findsOneWidget);

      api.failures.clear();
      await tap(tester, find.text('Retry'));
      expect(find.text('Conversion Specifications'), findsOneWidget);
    });
  });
}
