// WorkshiftsProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/attendanceProviders/workshifts_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('WorkshiftsProvider answers every call', (w, backend) async {
    final p = w.read<WorkshiftsProvider>();
    await w.attempt(() => p.checkActionPermissions(context: w.context, forceRefresh: true));
    await w.attempt(() => p.fetchUtils(force: true));
    await w.attempt(() => p.selectCompany(1));
    await w.attempt(() => p.resetFilters());
    await w.attempt(() => p.selectLocation(1));
    await w.attempt(() => p.searchFilterLocations('a'));
    await w.attempt(() => p.loadMoreFilterLocations());
    await w.attempt(() => p.selectDepartment(1));
    await w.attempt(() => p.searchFilterDepartments('a'));
    await w.attempt(() => p.loadMoreFilterDepartments());
    await w.attempt(() => p.loadFormEntities(companyId: 1));
    await w.attempt(() => p.searchFormLocations(companyId: 1, query: 'a'));
    await w.attempt(() => p.loadMoreFormLocations(companyId: 1));
    await w.attempt(() => p.loadFormDepartments(companyId: 1));
    await w.attempt(() => p.searchFormDepartments(companyId: 1, query: 'a'));
    await w.attempt(() => p.loadMoreFormDepartments(companyId: 1));
    await w.attempt(() => p.handleSearch('a'));
    await w.attempt(() => p.clearSearch());
    await w.attempt(() => p.goToFirstPage());
    await w.attempt(() => p.goToPreviousPage());
    await w.attempt(() => p.goToNextPage());
    await w.attempt(() => p.goToLastPage());
    await w.attempt(() => p.jumpToPage(1));
    await w.attempt(() => p.changePageSize(1));
    await w.attempt(() => p.fetchWorkshifts());
    await w.attempt(() => p.createWorkshift(const {}));
    await w.attempt(() => p.updateWorkshift(1, const {}));
    await w.attempt(() => p.deleteWorkshift(1));
    await w.attempt(() => p.fetchWorkshiftDetail(1));
    await w.attempt(() => p.fetchHistoryById(id: 1, force: true));
    await w.attempt(() async => p.clearHistoryById());
    await w.attempt(() async => p.restoreNavigationState(const {}));
    await w.attempt(() async => p.resetDataAndState());
    expect(p.hasListeners, isTrue, reason: 'still mounted in the app');
  });
}
