// EmployeeEncashmentManagementProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/leaveManagementProviders/employee_encashment_management_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('EmployeeEncashmentManagementProvider answers every call', (w, backend) async {
    final p = w.read<EmployeeEncashmentManagementProvider>();
    await w.attempt(() => p.checkActionPermissions(context: w.context, forceRefresh: true));
    await w.attempt(() => p.fetchUtils(force: true));
    await w.attempt(() => p.selectCompany(1));
    await w.attempt(() => p.selectEmployee('1'));
    await w.attempt(() => p.selectStatus('pending'));
    await w.attempt(() => p.selectYear(1));
    await w.attempt(() => p.resetFilters());
    await w.attempt(() => p.searchFilterEmployees('a'));
    await w.attempt(() => p.loadMoreFilterEmployees());
    await w.attempt(() => p.handleSearch('a'));
    await w.attempt(() => p.clearSearch());
    await w.attempt(() => p.fetchRequests());
    await w.attempt(() => p.refreshAfterChange());
    await w.attempt(() => p.goToFirstPage());
    await w.attempt(() => p.goToPreviousPage());
    await w.attempt(() => p.goToNextPage());
    await w.attempt(() => p.goToLastPage());
    await w.attempt(() => p.jumpToPage(1));
    await w.attempt(() => p.changePageSize(1));
    await w.attempt(() => p.loadFormEmployees(companyId: 1));
    await w.attempt(() => p.searchFormEmployees(companyId: 1, query: 'a'));
    await w.attempt(() => p.loadMoreFormEmployees(companyId: 1));
    await w.attempt(() async => p.resetFormState());
    await w.attempt(() => p.fetchEncashableForCreate(employeeId: '1'));
    await w.attempt(() => p.createRequest(employeeId: '1', numberOfDays: 1, employeeComments: '1'));
    await w.attempt(() => p.fetchHistoryById(requestId: 1, force: true));
    await w.attempt(() async => p.restoreNavigationState(const {}));
    await w.attempt(() async => p.resetDataAndState());
    expect(p.hasListeners, isTrue, reason: 'still mounted in the app');
  });
}
