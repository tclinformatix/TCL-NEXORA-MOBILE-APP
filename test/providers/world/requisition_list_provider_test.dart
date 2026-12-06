// RequisitionListProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/requisitionManagementProviders/requisition_list_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('RequisitionListProvider answers every call', (w, backend) async {
    final p = w.read<RequisitionListProvider>();
    await w.attempt(() => p.checkActionPermissions(forceRefresh: true, context: w.context));
    await w.attempt(() => p.fetchUtils());
    await w.attempt(() => p.fetchUtilsForModal());
    await w.attempt(() => p.selectCompany('1'));
    await w.attempt(() => p.selectProject('1'));
    await w.attempt(() => p.selectStatus('1'));
    await w.attempt(() => p.selectPriority('1'));
    await w.attempt(() => p.selectCreatedBy('1'));
    await w.attempt(() => p.selectDateFrom('2026-12-01'));
    await w.attempt(() => p.selectDateTo('2026-12-01'));
    await w.attempt(() => p.resetFilters());
    await w.attempt(() => p.handleSearch('a'));
    await w.attempt(() async => p.clearSearch());
    await w.attempt(() => p.goToFirstPage());
    await w.attempt(() => p.goToPreviousPage());
    await w.attempt(() => p.goToNextPage());
    await w.attempt(() => p.goToLastPage());
    await w.attempt(() => p.jumpToPage(1));
    await w.attempt(() => p.changePageSize(1));
    await w.attempt(() => p.fetchRequisitions());
    await w.attempt(() => p.createRequisition(const {}));
    await w.attempt(() => p.deleteRequisition('1'));
    await w.attempt(() => p.fetchHistoryById(id: '1', force: true));
    await w.attempt(() => p.fetchRequisitionLines('1'));
    await w.attempt(
      () => p.raiseRequisitionForPo(requisitionId: '1', lineItemIds: const [], raiseEntire: true, remarks: '1'),
    );
    await w.attempt(() async => p.restoreNavigationState(const {}));
    await w.attempt(() async => p.resetDataAndState());
    expect(p.hasListeners, isTrue, reason: 'still mounted in the app');
  });
}
