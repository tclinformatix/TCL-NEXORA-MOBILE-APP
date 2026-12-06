// WorkspaceProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/dashboardProviders/workspace_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('WorkspaceProvider answers every call', (w, backend) async {
    final p = w.read<WorkspaceProvider>();
    await w.attempt(() => p.checkPermissions(context: w.context, forceRefresh: true));
    await w.attempt(() => p.loadSummary());
    await w.attempt(() => p.loadRequests());
    await w.attempt(() => p.loadCalendar());
    await w.attempt(() => p.showMonth(DateTime(2026, 12, 1)));
    await w.attempt(() async => p.selectDay(DateTime(2026, 12, 1)));
    await w.attempt(() => p.loadAttendance());
    await w.attempt(() async => p.setStatusFilter('pending'));
    await w.attempt(() => p.loadLeave());
    await w.attempt(() => p.leaveCompanies());
    await w.attempt(
      () => p.createLeaveRequest(
        leavePolicyId: 1,
        leaveStartDate: '2026-12-01',
        leaveEndDate: '2026-12-01',
        leaveReason: '1',
      ),
    );
    await w.attempt(() => p.loadPay());
    await w.attempt(() => p.selectPayPeriod(1));
    await w.attempt(() => p.loadPayslips());
    await w.attempt(() => p.loadOverview());
    await w.attempt(() => p.refreshStarted());
    await w.attempt(() => p.refreshAfterRequest());
    await w.attempt(() async => p.reset());
    expect(p.hasListeners, isTrue, reason: 'still mounted in the app');
  });
}
