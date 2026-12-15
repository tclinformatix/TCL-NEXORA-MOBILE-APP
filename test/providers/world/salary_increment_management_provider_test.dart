// SalaryIncrementManagementProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:nexora/providers/salaryAppraisalProviders/salary_increment_management_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('SalaryIncrementManagementProvider answers every call', (
    w,
    backend,
  ) async {
    final p = w.read<SalaryIncrementManagementProvider>();
    await w.attempt(
      () => p.checkActionPermissions(context: w.context, forceRefresh: true),
    );
    await w.attempt(() => p.fetchUtils(force: true));
    await w.attempt(() => p.selectCompany(1));
    await w.attempt(() => p.selectEmployee('1'));
    await w.attempt(() => p.selectStatus('pending'));
    await w.attempt(() => p.resetFilters());
    await w.attempt(() => p.searchFilterEmployees('a'));
    await w.attempt(() => p.loadMoreFilterEmployees());
    await w.attempt(() => p.handleSearch('a'));
    await w.attempt(() => p.clearSearch());
    await w.attempt(() => p.fetchRequests());
    await w.attempt(() => p.refreshAfterChange());
    await w.attempt(() => p.list.loadMore());
    await w.attempt(() => p.createRequest(const {}));
    await w.attempt(() => p.fetchHistoryById(id: 1, force: true));
    await w.attempt(() async => p.restoreNavigationState(const {}));
    await w.attempt(() async => p.resetDataAndState());
  });
}
