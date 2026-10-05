import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/leaveManagement/my_leave_request_models.dart';
import 'package:nexora/screens/leaveManagement/utils/my_leave_balance_widgets.dart';

const _casual = MyLeaveBalanceModel(
  id: 1,
  year: 2026,
  policyName: 'Casual Leave',
  totalUsedDays: 1,
  annualLeaveEntitlement: 10,
  carryForwardBalance: 0,
  leaveBalance: 9,
  pendingLeaveDays: 9,
  usableLeaveDays: 0,
);
const _medical = MyLeaveBalanceModel(
  id: 2,
  year: 2026,
  policyName: 'Medical Leave',
  totalUsedDays: 1,
  annualLeaveEntitlement: 14,
  carryForwardBalance: 0,
  leaveBalance: 13,
  pendingLeaveDays: 9,
  usableLeaveDays: 4,
);

Future<void> _pump(WidgetTester tester, Widget child, {double width = 360}) {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  return tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: child,
        ),
      ),
    ),
  );
}

void main() {
  test('day formatting drops trailing zeros and pluralises', () {
    expect(formatLeaveDays(4), '4');
    expect(formatLeaveDays(2.5), '2.5');
    expect(formatLeaveDays(0.75), '0.75');
    expect(formatLeaveDaysLabel(1), '1 Day');
    expect(formatLeaveDaysLabel(0), '0 Days');
    expect(formatLeaveDaysLabel(14), '14 Days');
  });

  testWidgets(
    'policy card shows quota, bookable badge and figures on a phone',
    (tester) async {
      await _pump(
        tester,
        const Column(
          children: [
            LeavePolicyBalanceCard(balance: _casual, index: 0),
            SizedBox(height: 12),
            LeavePolicyBalanceCard(balance: _medical, index: 1),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Casual Leave'), findsOneWidget);
      expect(find.text('Quota: 10 Days'), findsOneWidget);
      expect(find.text('0% Bookable'), findsOneWidget);
      expect(find.text('29% Bookable'), findsOneWidget);
      expect(find.text('9 pending'), findsNWidgets(2));
      expect(find.text('4 usable'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('matrix lists every policy with its utilization', (tester) async {
    await _pump(
      tester,
      const LeaveBalanceMatrix(balances: [_casual, _medical], year: 2026),
    );
    await tester.pumpAndSettle();

    expect(find.text('Comprehensive Leave Balance Matrix'), findsOneWidget);
    expect(find.text('Casual Leave'), findsOneWidget);
    expect(find.text('Medical Leave'), findsOneWidget);
    expect(find.text('10%'), findsOneWidget);
    expect(find.text('7%'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('kpi tile renders label, value and caption', (tester) async {
    await _pump(
      tester,
      const LeaveBalanceKpiTile(
        label: 'Usable Now',
        value: '4 Days',
        caption: '22 days balance, 18 held by pending requests',
        color: Colors.green,
        icon: Icons.account_balance_wallet_outlined,
      ),
    );

    expect(find.text('USABLE NOW'), findsOneWidget);
    expect(find.text('4 Days'), findsOneWidget);
    expect(find.textContaining('22 days balance'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
