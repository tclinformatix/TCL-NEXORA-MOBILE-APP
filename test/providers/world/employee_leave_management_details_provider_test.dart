// EmployeeLeaveManagementDetailsProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/leaveManagementProviders/employee_leave_management_details_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('EmployeeLeaveManagementDetailsProvider answers every call', (w, backend) async {
    final p = w.read<EmployeeLeaveManagementDetailsProvider>();
    await w.attempt(() => p.checkPermissions(context: w.context, forceRefresh: true));
    await w.attempt(() => p.fetchDetails(1, force: true));
    await w.attempt(
      () => p.fetchPreview(leavePolicyId: 1, employeeId: '1', leaveStartDate: '2026-12-01', leaveEndDate: '2026-12-01'),
    );
    await w.attempt(() async => p.clearPreview());
    await w.attempt(
      () => p.updateLeaveRequest(
        1,
        employeeId: '1',
        leavePolicyId: 1,
        leaveStartDate: '2026-12-01',
        leaveEndDate: '2026-12-01',
        leaveReason: '1',
      ),
    );
    await w.attempt(() => p.cancelLeaveRequest(1));
    await w.attempt(() => p.fetchHistoryById(1, force: true));
    await w.attempt(() async => p.resetState());
    expect(p.hasListeners, isTrue, reason: 'still mounted in the app');
  });
}
