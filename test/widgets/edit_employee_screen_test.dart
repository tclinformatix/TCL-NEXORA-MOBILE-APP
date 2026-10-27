import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/employee/add_employee_models.dart';
import 'package:nexora/models/employee/employee_details_models.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/employees/edit_employee_screen.dart';
import 'package:nexora/widgets/general/no_permission.dart';

import '../helpers/employee_app.dart';
import '../helpers/employee_fixtures.dart';

Finder _dialogButton(String label) =>
    find.descendant(of: find.byType(AlertDialog), matching: find.text(label));

String _fieldText(WidgetTester tester, String label) =>
    tester.widget<TextField>(employeeField(label)).controller?.text ?? '';

/// Opens Edit Employee on top of a host page, so it can pop itself.
Future<EmployeeFakes> _openEdit(
  WidgetTester tester, {
  EmployeeFakes? fakes,
  Set<String> denied = const {},
  AddEmployeeStep step = AddEmployeeStep.personal,
}) async {
  sizeForEmployees(tester);
  final f = fakes ?? EmployeeFakes();
  await tester.pumpWidget(
    employeeApp(
      f,
      denied: denied,
      home: Scaffold(
        body: Center(
          child: TextButton(
            key: const Key('open'),
            onPressed: () => AppRoutes.navigatorKey.currentState!.push(
              MaterialPageRoute<void>(
                builder: (_) => EditEmployeeScreen(
                  args: EmployeeEditArgs(employeeId: 'EMP-001', step: step),
                ),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(const Key('open')));
  await tester.pumpAndSettle();
  return f;
}

void main() {
  group('Edit Employee', () {
    testWidgets('opens on the step it was asked for, filled in', (
      tester,
    ) async {
      final fakes = await _openEdit(tester);

      expect(find.text('Edit Employee'), findsOneWidget);
      expect(find.text('Jane Doe · EMP-001'), findsOneWidget);
      expect(fakes.details.detailRequests, ['EMP-001']);
      expect(_fieldText(tester, "Father's Name"), 'Rahim Doe');
      expect(find.text('All changes saved'), findsOneWidget);
    });

    testWidgets('a change is flagged until it is saved', (tester) async {
      await _openEdit(tester);

      await tester.enterText(employeeField("Father's Name"), 'Karim Doe');
      await tester.pump();

      expect(find.textContaining('Unsaved changes in'), findsOneWidget);
      expect(find.text('Discard'), findsOneWidget);
    });

    testWidgets('Discard puts the step back', (tester) async {
      await _openEdit(tester);
      await tester.enterText(employeeField("Father's Name"), 'Karim Doe');
      await tester.pump();

      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();

      expect(_fieldText(tester, "Father's Name"), 'Rahim Doe');
      expect(find.text('All changes saved'), findsOneWidget);
    });

    testWidgets('Save writes that step alone', (tester) async {
      final fakes = await _openEdit(tester);
      await tester.enterText(employeeField("Father's Name"), 'Karim Doe');
      await tester.pump();

      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();

      final write = fakes.details.writes.single;
      expect(write.subsection, EmployeeSubsection.personal);
      expect(write.id, 'EMP-001');
      expect(write.fields['employee_fathers_name'], 'Karim Doe');
      expect(find.text('All changes saved'), findsOneWidget);
      await settleEmployeeToasts(tester);
    });

    testWidgets('there is nothing to save until something changes', (
      tester,
    ) async {
      await _openEdit(tester);

      final save = tester.widget<ElevatedButton>(
        find.ancestor(
          of: find.text('Save Changes'),
          matching: find.byType(ElevatedButton),
        ),
      );

      expect(save.onPressed, isNull);
    });

    testWidgets('leaving with unsaved changes asks first', (tester) async {
      await _openEdit(tester);
      await tester.enterText(employeeField("Father's Name"), 'Karim Doe');
      await tester.pump();

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Discard unsaved changes?'), findsOneWidget);
      expect(find.byType(EditEmployeeScreen), findsOneWidget);

      await tester.tap(_dialogButton('Discard'));
      await tester.pumpAndSettle();

      expect(find.byType(EditEmployeeScreen), findsNothing);
    });

    testWidgets('leaving with nothing unsaved does not ask', (tester) async {
      await _openEdit(tester);

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();

      expect(find.text('Discard unsaved changes?'), findsNothing);
      expect(find.byType(EditEmployeeScreen), findsNothing);
    });

    testWidgets('a step the employee lacks says it will be added', (
      tester,
    ) async {
      await _openEdit(tester, step: AddEmployeeStep.bank);

      expect(find.textContaining('has no'), findsOneWidget);
      expect(
        find.textContaining('Fill it in and save to add it'),
        findsOneWidget,
      );
    });

    testWidgets('an employee that cannot be read says so and retries', (
      tester,
    ) async {
      final fakes = EmployeeFakes();
      fakes.details.detailError = employeeError('Employee not found');
      await _openEdit(tester, fakes: fakes);
      expect(find.text('Employee not found'), findsOneWidget);

      fakes.details.detailError = null;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(_fieldText(tester, "Father's Name"), 'Rahim Doe');
    });

    testWidgets('without the right to update there is only the refusal', (
      tester,
    ) async {
      final fakes = await _openEdit(tester, denied: const {'update'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(fakes.details.detailRequests, isEmpty);
    });
  });
}
