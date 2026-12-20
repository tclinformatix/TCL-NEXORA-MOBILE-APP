// WorkshiftDetailsProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:nexora/providers/attendanceProviders/workshift_details_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('WorkshiftDetailsProvider answers every call', (
    w,
    backend,
  ) async {
    final p = w.read<WorkshiftDetailsProvider>();
    await w.attempt(
      () => p.checkPermissions(context: w.context, forceRefresh: true),
    );
    await w.attempt(() => p.fetchDetails(1, force: true));
    await w.attempt(() => p.updateWorkshift(1, const {}));
    await w.attempt(() => p.deleteWorkshift(1));
    await w.attempt(() => p.fetchEmployees(1));
    await w.attempt(() => p.searchEmployees(1, 'a'));
    await w.attempt(() => p.employeesList.loadMore());
    await w.attempt(() => p.fetchHistoryById(1, force: true));
    await w.attempt(() async => p.resetState());
  });
}
