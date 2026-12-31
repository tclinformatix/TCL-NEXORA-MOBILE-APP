import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/repositories/employeeRepositories/employee_repository.dart';
import 'package:nexora/screens/employees/modals/employee_export_modal.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:provider/provider.dart';

import '../helpers/employee_fixtures.dart';

Future<void> _open(
  WidgetTester tester, {
  List<String> statuses = const [],
}) async {
  tester.view.physicalSize = const Size(420, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    Provider<EmployeeRepository>.value(
      value: FakeEmployeeRepository(),
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: EmployeeExportModal(
            companyId: 7,
            companyName: 'Acme',
            statusLabels: const {'Active': 'Active', 'Inactive': 'Inactive'},
            canExportPdf: true,
            canExportExcel: true,
            initialStatuses: statuses,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder get _clear => find.widgetWithText(TextButton, 'Clear');

Finder _chip(String label) => find.widgetWithText(FilterChip, label);

void main() {
  testWidgets('the statuses\' Clear follows the last chip', (tester) async {
    await _open(tester, statuses: ['Active']);

    final last = tester.getRect(_chip('Inactive'));
    final clear = tester.getRect(_clear);
    // Beside the last chip, not up on the label's row.
    expect(clear.center.dy, moreOrLessEquals(last.center.dy, epsilon: 1));
    expect(clear.left, greaterThan(last.right));

    await tester.tap(_clear);
    await tester.pumpAndSettle();

    expect(find.text('All employee statuses are included'), findsOneWidget);
    expect(_clear, findsNothing);
  });

  testWidgets('picking a status does not move the chips', (tester) async {
    await _open(tester);
    expect(_clear, findsNothing);
    final before = tester.getRect(_chip('Active'));

    await tester.tap(_chip('Active'));
    await tester.pumpAndSettle();

    expect(_clear, findsOneWidget);
    expect(tester.getRect(_chip('Active')).top, before.top);
  });
}
