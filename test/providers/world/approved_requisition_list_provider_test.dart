// ApprovedRequisitionListProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/requisitionManagementProviders/approved_requisition_list_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('ApprovedRequisitionListProvider answers every call', (w, backend) async {
    final p = w.read<ApprovedRequisitionListProvider>();
    await w.attempt(() => p.checkActionPermissions(forceRefresh: true, context: w.context));
    await w.attempt(() => p.fetchUtils());
    await w.attempt(() => p.selectCompany('1'));
    await w.attempt(() => p.selectProject('1'));
    await w.attempt(() => p.selectPriority('1'));
    await w.attempt(() => p.selectRaisedForPo(true));
    await w.attempt(() => p.selectApprovalDateFrom('2026-12-01'));
    await w.attempt(() => p.selectApprovalDateTo('2026-12-01'));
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
    await w.attempt(() => p.deleteRequisition('1'));
    await w.attempt(() => p.fetchHistoryById(id: '1', force: true));
    await w.attempt(() async => p.restoreNavigationState(const {}));
    await w.attempt(() async => p.resetDataAndState());
    expect(p.hasListeners, isTrue, reason: 'still mounted in the app');
  });
}
