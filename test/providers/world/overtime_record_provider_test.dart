// OvertimeRecordProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/attendanceProviders/overtime_record_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('OvertimeRecordProvider answers every call', (w, backend) async {
    final p = w.read<OvertimeRecordProvider>();
    await w.attempt(() => p.checkActionPermissions(context: w.context, forceRefresh: true));
    await w.attempt(() => p.fetchUtils(force: true));
    await w.attempt(() => p.selectCompany(1));
    await w.attempt(() => p.resetFilters());
    await w.attempt(() => p.selectOvertimeType(1));
    await w.attempt(() => p.searchFilterOvertimeTypes('a'));
    await w.attempt(() => p.loadMoreFilterOvertimeTypes());
    await w.attempt(() => p.selectEmployee('1'));
    await w.attempt(() => p.searchFilterEmployees('a'));
    await w.attempt(() => p.loadMoreFilterEmployees());
    await w.attempt(() => p.selectStatus('pending'));
    await w.attempt(() => p.loadFormEntities(companyId: 1));
    await w.attempt(() => p.searchFormEmployees(companyId: 1, query: 'a'));
    await w.attempt(() => p.loadMoreFormEmployees(companyId: 1));
    await w.attempt(() => p.searchFormOvertimeTypes(companyId: 1, query: 'a'));
    await w.attempt(() => p.loadMoreFormOvertimeTypes(companyId: 1));
    await w.attempt(() => p.searchFormPayPeriods(companyId: 1, query: 'a'));
    await w.attempt(() => p.loadMoreFormPayPeriods(companyId: 1));
    await w.attempt(() => p.handleSearch('a'));
    await w.attempt(() => p.clearSearch());
    await w.attempt(() => p.goToFirstPage());
    await w.attempt(() => p.goToPreviousPage());
    await w.attempt(() => p.goToNextPage());
    await w.attempt(() => p.goToLastPage());
    await w.attempt(() => p.jumpToPage(1));
    await w.attempt(() => p.changePageSize(1));
    await w.attempt(() => p.fetchRecords());
    await w.attempt(() => p.createRecord(const {}));
    await w.attempt(() => p.deleteRecord(1));
    await w.attempt(() => p.fetchHistoryById(id: 1, force: true));
    await w.attempt(() async => p.clearHistoryById());
    await w.attempt(() async => p.restoreNavigationState(const {}));
    await w.attempt(() async => p.resetDataAndState());
    expect(p.hasListeners, isTrue, reason: 'still mounted in the app');
  });
}
