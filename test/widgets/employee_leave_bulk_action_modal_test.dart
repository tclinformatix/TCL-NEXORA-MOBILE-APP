import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/leaveManagement/employee_leave_management_models.dart';
import 'package:nexora/screens/leaveManagement/modals/employee_leave_bulk_action_dialogs.dart';
import 'package:nexora/theme/app_theme.dart';

const _person = EmployeeLeavePersonModel(
  employeeId: 'EMP-001',
  fullName: 'Test Employee',
  designation: 'Engineer',
  department: 'Technology',
  workingLocation: 'Head Office',
);

const _request = EmployeeLeaveRequestListItemModel(
  id: 1,
  employee: _person,
  leavePolicy: EmployeeLeavePolicyRefModel(id: 1, leaveType: 'Annual Leave'),
  leaveStartDate: null,
  leaveEndDate: null,
  leaveDays: 2,
  status: 'Pending',
  createdAt: null,
  createdBy: _person,
);

Future<void> _openModal(
  WidgetTester tester,
  EmployeeLeaveBulkAction action,
) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () => showModalBottomSheet<String>(
                context: context,
                useSafeArea: true,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (context) => EmployeeLeaveBulkActionConfirmationModal(
                  action: action,
                  requests: const [_request],
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.widgetWithText(ElevatedButton, 'Open'));
  await tester.pumpAndSettle();
  expect(
    find.byType(EmployeeLeaveBulkActionConfirmationModal),
    findsOneWidget,
  );
}

void main() {
  testWidgets('bulk reject modal stays overflow-free above the keyboard', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);

    await _openModal(tester, EmployeeLeaveBulkAction.reject);

    expect(
      find.textContaining(
        'Rejection Reason',
        findRichText: true,
        skipOffstage: false,
      ),
      findsOneWidget,
    );
    expect(find.text('Reject Selected'), findsOneWidget);
    expect(tester.takeException(), isNull);

    tester.view.viewInsets = const FakeViewPadding(bottom: 320);
    await tester.pumpAndSettle();

    expect(find.text('Cancel'), findsOneWidget);
    expect(find.text('Reject Selected'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('bulk approval comments are optional', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);

    await _openModal(tester, EmployeeLeaveBulkAction.approve);

    expect(
      find.textContaining(
        'Comments (Optional)',
        findRichText: true,
        skipOffstage: false,
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Approve Selected'));
    await tester.pumpAndSettle();

    expect(find.text('Bulk Approve Leave Requests'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
