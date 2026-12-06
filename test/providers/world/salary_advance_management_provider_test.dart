// SalaryAdvanceManagementProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/salaryAdvanceProviders/salary_advance_management_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('SalaryAdvanceManagementProvider answers every call', (w, backend) async {
    final p = w.read<SalaryAdvanceManagementProvider>();
    await w.attempt(() => p.checkActionPermissions(context: w.context, forceRefresh: true));
    await w.attempt(() async => p.toggleSelectAll());
    await w.attempt(() => p.disburseSelected(const {}));
    await w.attempt(() => p.fetchOverview(companyId: 1, force: true));
    await w.attempt(() async => p.clearOverview());
    await w.attempt(() => p.fetchUtils(force: true));
    await w.attempt(() => p.selectCompany(1));
    await w.attempt(() => p.resetFilters());
    await w.attempt(() => p.selectEmployee('1'));
    await w.attempt(() => p.searchFilterEmployees('a'));
    await w.attempt(() => p.loadMoreFilterEmployees());
    await w.attempt(() => p.selectPayPeriod(1));
    await w.attempt(() => p.searchFilterPayPeriods('a'));
    await w.attempt(() => p.loadMoreFilterPayPeriods());
    await w.attempt(() => p.selectStatus('pending'));
    await w.attempt(() => p.selectStartDate('2026-12-01'));
    await w.attempt(() => p.selectEndDate('2026-12-01'));
    await w.attempt(() => p.loadFormEntities(companyId: 1));
    await w.attempt(() => p.searchFormEmployees(companyId: 1, query: 'a'));
    await w.attempt(() => p.loadMoreFormEmployees(companyId: 1));
    await w.attempt(() => p.reloadFormPayPeriods(companyId: 1));
    await w.attempt(() => p.searchFormPayPeriods(companyId: 1, query: 'a'));
    await w.attempt(() => p.loadMoreFormPayPeriods(companyId: 1));
    await w.attempt(() => p.fetchAdvanceHeadroom(employeeId: '1', payPeriodId: 1));
    await w.attempt(() async => p.clearAdvanceHeadroom());
    await w.attempt(() => p.fetchPayPeriodStatistics(force: true));
    await w.attempt(() async => p.clearPayPeriodStatistics());
    await w.attempt(() => p.handleSearch('a'));
    await w.attempt(() => p.clearSearch());
    await w.attempt(() => p.goToFirstPage());
    await w.attempt(() => p.goToPreviousPage());
    await w.attempt(() => p.goToNextPage());
    await w.attempt(() => p.goToLastPage());
    await w.attempt(() => p.jumpToPage(1));
    await w.attempt(() => p.changePageSize(1));
    await w.attempt(() => p.fetchSalaryAdvances());
    await w.attempt(() => p.createSalaryAdvance(const {}));
    await w.attempt(() => p.deleteSalaryAdvance(1));
    await w.attempt(() => p.fetchHistoryById(id: 1, force: true));
    await w.attempt(() async => p.clearHistoryById());
    await w.attempt(() async => p.restoreNavigationState(const {}));
    await w.attempt(() async => p.resetDataAndState());
    expect(p.hasListeners, isTrue, reason: 'still mounted in the app');
  });
}
