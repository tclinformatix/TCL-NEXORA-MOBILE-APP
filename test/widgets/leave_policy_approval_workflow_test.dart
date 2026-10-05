import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/screens/leaveManagement/utils/leave_policy_approval_workflow.dart';

void main() {
  testWidgets('approval workflow renders at a narrow width and updates', (
    tester,
  ) async {
    var lineManager = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SizedBox(
              width: 360,
              child: StatefulBuilder(
                builder: (context, setState) => LeavePolicyApprovalWorkflow(
                  lineManagerEnabled: lineManager,
                  departmentLeadEnabled: false,
                  skipLineManagerIfSignatory: false,
                  skipDepartmentLeadIfSignatory: false,
                  onLineManagerChanged: (value) =>
                      setState(() => lineManager = value),
                  onDepartmentLeadChanged: (_) {},
                  onSkipLineManagerChanged: (_) {},
                  onSkipDepartmentLeadChanged: (_) {},
                ),
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Signatories Final Sanction'), findsOneWidget);
    expect(find.text('Employee Request'), findsOneWidget);
    expect(find.text('Line Manager'), findsNothing);

    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Line Manager'), findsOneWidget);
    expect(
      find.text('Skip if Line Manager is also a Signatory'),
      findsOneWidget,
    );
  });
}
