// The steps the ERP pages' flows share: forms that are taller than the window,
// expandable buttons and dropdowns.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/erp/erp_widgets.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';

import 'app_flows.dart';

/// Scrolls the form sheet, if one is open, until [finder] is on it: a tall
/// form builds its lower part only once it is scrolled to.
Future<void> revealInForm(WidgetTester tester, Finder finder) async {
  final sheet = find.descendant(
    of: find.byType(ErpFormSheet),
    matching: find.byType(Scrollable),
  );
  if (finder.evaluate().isEmpty && sheet.evaluate().isNotEmpty) {
    await tester.scrollUntilVisible(finder, 200, scrollable: sheet.first);
  }
}

Future<void> tapStep(WidgetTester tester, Finder finder) async {
  // A toast from the last step may sit over what is tapped next.
  await clearToasts(tester);
  // A field still being typed in pulls a tall form back to itself.
  FocusManager.instance.primaryFocus?.unfocus();
  await settle(tester);
  await revealInForm(tester, finder);
  await tester.ensureVisible(finder);
  await settle(tester);
  await tester.tap(finder);
  await settle(tester);
}

/// Opens the expandable button if it is shut, then picks [tooltip] from it.
Future<void> fabStep(WidgetTester tester, String tooltip) async {
  await clearToasts(tester);
  if (find.byTooltip('Collapse Actions').evaluate().isEmpty) {
    await tester.tap(find.byTooltip('Open Actions'));
    await settle(tester);
  }
  await tester.tap(find.byTooltip(tooltip));
  await settle(tester);
}

/// The open button's backdrop covers the page: a tap beside it closes it.
Future<void> closeFabStep(WidgetTester tester) async {
  if (find.byTooltip('Collapse Actions').evaluate().isEmpty) return;
  await tester.tapAt(const Offset(200, 400));
  await settle(tester);
}

/// Opens the dropdown showing [shown] and picks [option].
Future<void> chooseOption(
  WidgetTester tester,
  String shown,
  String option,
) async {
  await tapStep(tester, find.text(shown).first);
  await tester.tap(find.text(option).last);
  await settle(tester);
}

Finder formField(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is CustomTextFormField && w.label == label,
  ),
  matching: find.byType(EditableText),
);

Finder submitButton(String label) => find.widgetWithText(ElevatedButton, label);

Finder dialogButton(String label) => find
    .descendant(of: find.byType(AlertDialog), matching: find.text(label))
    .last;
