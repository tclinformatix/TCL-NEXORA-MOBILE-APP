// BoqHeaderLineItemsProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/projectManagementProviders/boq_header_line_items_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('BoqHeaderLineItemsProvider answers every call', (w, backend) async {
    final p = w.read<BoqHeaderLineItemsProvider>();
    await w.attempt(() => p.initialize(isCompanyItemsPage: true, boqHeaderId: 1, companyId: '1', context: w.context));
    await w.attempt(() => p.checkActionPermissions(context: w.context, forceRefresh: true));
    await w.attempt(() => p.fetchHeaderDetail());
    await w.attempt(() => p.updateBoqHeader(data: const {}));
    await w.attempt(() => p.fetchUtils());
    await w.attempt(() => p.fetchUtilsForModal());
    await w.attempt(() => p.selectCompany('1'));
    await w.attempt(() => p.selectProject('1'));
    await w.attempt(() => p.selectBoqHeader(1));
    await w.attempt(() => p.selectWorkBreakdown(1));
    await w.attempt(() => p.clearFilters());
    await w.attempt(() => p.selectProjectForModal('1'));
    await w.attempt(() => p.selectBoqHeaderForModal(1));
    await w.attempt(() => p.fetchLineItems());
    await w.attempt(() => p.goToFirstPage());
    await w.attempt(() => p.goToPreviousPage());
    await w.attempt(() => p.goToNextPage());
    await w.attempt(() => p.goToLastPage());
    await w.attempt(() => p.jumpToPage(1));
    await w.attempt(() => p.changePageSize(1));
    await w.attempt(() => p.fetchLineItemById(1));
    await w.attempt(() => p.createLineItem(data: const {}));
    await w.attempt(() => p.updateLineItem(id: 1, data: const {}));
    await w.attempt(() => p.deleteLineItem(1));
    await w.attempt(() => p.handleSearch('a'));
    await w.attempt(() async => p.clearSearch());
    await w.attempt(() => p.fetchHistoryById(id: '1', force: true));
    await w.attempt(() => p.createBudgetHeader(boqItemId: '1', title: '1'));
    await w.attempt(() async => p.resetAllDataAndState());
    expect(p.hasListeners, isTrue, reason: 'still mounted in the app');
  });
}
