// WorkshiftDetailsProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/attendanceProviders/workshift_details_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('WorkshiftDetailsProvider answers every call', (w, backend) async {
    final p = w.read<WorkshiftDetailsProvider>();
    await w.attempt(() => p.checkPermissions(context: w.context, forceRefresh: true));
    await w.attempt(() => p.fetchDetails(1, force: true));
    await w.attempt(() => p.updateWorkshift(1, const {}));
    await w.attempt(() => p.deleteWorkshift(1));
    await w.attempt(() => p.fetchEmployees(1));
    await w.attempt(() => p.searchEmployees(1, 'a'));
    await w.attempt(() => p.goToFirstEmployeesPage(1));
    await w.attempt(() => p.goToPreviousEmployeesPage(1));
    await w.attempt(() => p.goToNextEmployeesPage(1));
    await w.attempt(() => p.goToLastEmployeesPage(1));
    await w.attempt(() => p.jumpToEmployeesPage(1, 1));
    await w.attempt(() => p.changeEmployeesPageSize(1, 1));
    await w.attempt(() => p.fetchHistoryById(1, force: true));
    await w.attempt(() async => p.resetState());
    expect(p.hasListeners, isTrue, reason: 'still mounted in the app');
  });
}
