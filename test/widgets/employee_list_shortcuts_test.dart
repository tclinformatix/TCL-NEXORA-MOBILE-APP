import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/app/app_shortcuts.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/employees/employee_list_screen.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';

import '../helpers/employee_app.dart';

Future<void> _key(WidgetTester tester, LogicalKeyboardKey key, {bool ctrl = false}) async {
  if (ctrl) await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(key);
  if (ctrl) await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pumpAndSettle();
}

/// The employee list is a pilot of the screen shortcuts (Phase 2.4).
void main() {
  tearDown(AppShortcutTargets.resetForTest);

  testWidgets('Ctrl+R and F5 reload the list', (tester) async {
    final fakes = await openEmployees(tester, const EmployeeListScreen());
    final before = fakes.employees.listQueries.length;
    await _key(tester, LogicalKeyboardKey.keyR, ctrl: true);
    final afterOne = fakes.employees.listQueries.length;
    expect(afterOne, greaterThan(before));
    await _key(tester, LogicalKeyboardKey.f5);
    expect(fakes.employees.listQueries.length, greaterThan(afterOne));
  });

  testWidgets('Ctrl+F focuses the search box', (tester) async {
    await openEmployees(tester, const EmployeeListScreen());
    await _key(tester, LogicalKeyboardKey.keyF, ctrl: true);
    final field = find.descendant(
      of: find.byType(CustomTextFormField),
      matching: find.byType(EditableText),
    );
    expect(tester.widget<EditableText>(field.first).focusNode.hasFocus, isTrue);
  });

  testWidgets('Ctrl+N opens Add Employee, only with the add permission', (tester) async {
    final fakes = await openEmployees(tester, const EmployeeListScreen());
    await _key(tester, LogicalKeyboardKey.keyN, ctrl: true);
    expect(fakes.pushed.map((s) => s.name), contains(AppRoutes.employeesAddEmployee));
  });

  testWidgets('Ctrl+N does nothing without the add permission', (tester) async {
    final fakes = await openEmployees(
      tester,
      const EmployeeListScreen(),
      denied: const {'create'},
    );
    await _key(tester, LogicalKeyboardKey.keyN, ctrl: true);
    expect(fakes.pushed.map((s) => s.name), isNot(contains(AppRoutes.employeesAddEmployee)));
  });

  testWidgets('Esc closes the filter panel opened by a click', (tester) async {
    await openEmployees(tester, const EmployeeListScreen());
    await tester.tap(find.byTooltip('Employee Filters'), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    final scaffold = tester.state<ScaffoldState>(find.byType(Scaffold).first);
    expect(scaffold.isEndDrawerOpen, isTrue);
    await _key(tester, LogicalKeyboardKey.escape);
    expect(scaffold.isEndDrawerOpen, isFalse);
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));
}
