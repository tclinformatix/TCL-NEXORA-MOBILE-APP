// BonusRecordProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/salaryProviders/bonus_record_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('BonusRecordProvider answers every call', (w, backend) async {
    final p = w.read<BonusRecordProvider>();
    await w.attempt(() => p.checkActionPermissions(context: w.context, forceRefresh: true));
    await w.attempt(() async => p.toggleSelectAll());
    await w.attempt(() => p.fetchUtils(force: true));
    await w.attempt(() => p.searchEmployees('a'));
    await w.attempt(() => p.loadMoreEmployees());
    await w.attempt(() => p.searchBonusTypes('a'));
    await w.attempt(() => p.loadMoreBonusTypes());
    await w.attempt(() => p.searchPayPeriods('a'));
    await w.attempt(() => p.loadMorePayPeriods());
    await w.attempt(() => p.selectCompany(1));
    await w.attempt(() => p.selectEmployee('1'));
    await w.attempt(() => p.selectBonusType(1));
    await w.attempt(() => p.selectPayPeriod(1));
    await w.attempt(() => p.selectStatus('a'));
    await w.attempt(() => p.setDateRange());
    await w.attempt(() => p.resetFilters());
    await w.attempt(() => p.handleSearch('a'));
    await w.attempt(() => p.clearSearch());
    await w.attempt(() => p.goToFirstPage());
    await w.attempt(() => p.goToPreviousPage());
    await w.attempt(() => p.goToNextPage());
    await w.attempt(() => p.goToLastPage());
    await w.attempt(() => p.jumpToPage(1));
    await w.attempt(() => p.changePageSize(1));
    await w.attempt(() => p.fetchBonusRecords());
    await w.attempt(() => p.refreshList());
    await w.attempt(() => p.createBonusRecord(const {}));
    await w.attempt(() => p.bulkDecide(action: '1'));
    await w.attempt(() => p.fetchHistoryById(id: 1, force: true));
    await w.attempt(() async => p.clearHistoryById());
    await w.attempt(() async => p.restoreNavigationState(const {}));
    await w.attempt(() async => p.resetDataAndState());
    expect(p.hasListeners, isTrue, reason: 'still mounted in the app');
  });
}
