// LeaveBalanceProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/leaveManagementProviders/leave_balance_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('LeaveBalanceProvider answers every call', (w, backend) async {
    final p = w.read<LeaveBalanceProvider>();
    await w.attempt(() => p.checkActionPermissions(context: w.context, forceRefresh: true));
    await w.attempt(() => p.fetchUtils(force: true));
    await w.attempt(() => p.selectCompany(1));
    await w.attempt(() => p.selectYear(1));
    await w.attempt(() => p.selectLeavePolicy(1));
    await w.attempt(() => p.selectEmployee('1'));
    await w.attempt(() => p.searchFilterPolicies('a'));
    await w.attempt(() => p.loadMoreFilterPolicies());
    await w.attempt(() => p.loadMoreFilterEmployees());
    await w.attempt(() => p.resetFilters());
    await w.attempt(() => p.fetchLeaveBalances(force: true));
    await w.attempt(() => p.handleSearch('a'));
    await w.attempt(() => p.clearSearch());
    await w.attempt(() => p.goToFirstPage());
    await w.attempt(() => p.goToPreviousPage());
    await w.attempt(() => p.goToNextPage());
    await w.attempt(() => p.goToLastPage());
    await w.attempt(() => p.jumpToPage(1));
    await w.attempt(() => p.changePageSize(1));
    await w.attempt(() => p.createBalance(const {}));
    await w.attempt(() => p.carryForward(1));
    await w.attempt(() => p.bulkCarryForward(companyId: 1, sourceYear: 1));
    await w.attempt(() => p.loadFormOptions(companyId: 1));
    await w.attempt(() => p.searchFormPolicies(companyId: 1, query: 'a'));
    await w.attempt(() => p.loadMoreFormPolicies(companyId: 1));
    await w.attempt(() => p.loadMoreFormEmployees(companyId: 1));
    await w.attempt(() async => p.resetFormOptions());
    await w.attempt(() => p.fetchHistoryById(1, force: true));
    await w.attempt(() async => p.clearHistoryById());
    await w.attempt(() async => p.restoreNavigationState(const {}));
    await w.attempt(() async => p.resetDataAndState());
    expect(p.hasListeners, isTrue, reason: 'still mounted in the app');
  });
}
