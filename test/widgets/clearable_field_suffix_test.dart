import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/widgets/filters/searchable_dropdown.dart';
import 'package:nexora/widgets/forms/clearable_field_suffix.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';

Future<void> _pump(WidgetTester tester, Widget field) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(body: Column(children: [field])),
    ),
  );
  await tester.pumpAndSettle();
}

Finder get _clear => find.byTooltip('Clear');

void main() {
  for (final dense in [false, true]) {
    final kind = dense ? 'compact' : 'normal';

    testWidgets('a $kind dropdown keeps its size once it has a value', (
      tester,
    ) async {
      final search = TextEditingController();
      addTearDown(search.dispose);
      String? picked;
      Widget field() => SearchableDropdown(
        label: 'Category',
        defaultValue: 'All',
        selectedValue: picked,
        values: const ['Labor'],
        isDense: dense,
        searchController: search,
        onChanged: (value) => picked = value,
      );
      Rect box() => tester.getRect(find.byType(InputDecorator));
      Offset arrow() =>
          tester.getCenter(find.byIcon(Icons.keyboard_arrow_down_rounded));

      await _pump(tester, field());
      final (emptyBox, emptyArrow) = (box(), arrow());
      expect(_clear, findsNothing);

      picked = 'Labor';
      await _pump(tester, field());

      // Nothing on the label's row, so the field starts where it did.
      expect(box(), emptyBox);
      expect(arrow(), emptyArrow);
      expect(find.byType(TextButton), findsNothing);
      expect(emptyBox.contains(tester.getCenter(_clear)), isTrue);
      expect(tester.getSize(find.byType(IconButton)), const Size(48, 48));
    });
  }

  testWidgets('clearing a dropdown does not open it', (tester) async {
    final search = TextEditingController();
    addTearDown(search.dispose);
    final changes = <String?>[];
    await _pump(
      tester,
      SearchableDropdown(
        label: 'Category',
        defaultValue: 'All',
        selectedValue: 'Labor',
        values: const ['Labor'],
        searchHint: 'Search categories',
        searchController: search,
        onChanged: changes.add,
      ),
    );

    await tester.tap(_clear);
    await tester.pumpAndSettle();

    expect(changes, [null]);
    expect(find.text('Search categories'), findsNothing);
    expect(find.text('All'), findsOneWidget);
  });

  testWidgets('clearing a date field does not open its picker', (tester) async {
    var opened = 0;
    var cleared = 0;
    final date = TextEditingController(text: '01-12-2026');
    addTearDown(date.dispose);
    await _pump(
      tester,
      CustomTextFormField(
        label: 'Date From',
        controller: date,
        isReadOnly: true,
        onTap: () => opened++,
        suffixIcon: ClearableFieldSuffix(
          onClear: () => cleared++,
          icon: const Icon(Icons.calendar_month_rounded, size: 20),
        ),
      ),
    );

    await tester.tap(_clear);
    await tester.pumpAndSettle();

    expect((cleared, opened), (1, 0));
    // The rest of the field still opens it.
    await tester.tap(find.byIcon(Icons.calendar_month_rounded));
    expect(opened, 1);
  });
}
