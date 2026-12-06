// BudgetItemsProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/projectManagementProviders/budget_items_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('BudgetItemsProvider answers every call', (w, backend) async {
    final p = w.read<BudgetItemsProvider>();
    await w.attempt(() => p.selectCompany('1'));
    await w.attempt(() => p.selectProject('1'));
    await w.attempt(() => p.selectBoqHeader(1));
    await w.attempt(() => p.selectBoqItem(1));
    await w.attempt(() => p.selectBudgetHeader('1'));
    await w.attempt(() => p.selectVersion(1));
    await w.attempt(() async => p.clearFilters());
    await w.attempt(() async => p.toggleItemType('1'));
    await w.attempt(() => p.goToFirstPage());
    await w.attempt(() => p.goToPreviousPage());
    await w.attempt(() => p.goToNextPage());
    await w.attempt(() => p.goToLastPage());
    await w.attempt(() => p.jumpToPage(1));
    await w.attempt(() => p.changePageSize(1));
    await w.attempt(() => p.modalSelectProject('1'));
    await w.attempt(() => p.modalSelectBoqHeader(1));
    await w.attempt(() => p.modalSelectBoqItem(1));
    await w.attempt(() => p.modalSelectBudgetHeader('1'));
    await w.attempt(() async => p.modalSelectVersion(1));
    await w.attempt(() => p.modalSelectItemCategory('1'));
    await w.attempt(() => p.modalSelectItemSubCategory('1'));
    await w.attempt(() async => p.modalSelectItem('1'));
    await w.attempt(() async => p.clearModalState());
    await w.attempt(() => p.fetchEditingDetail('1'));
    await w.attempt(() => p.checkActionPermissions(forceRefresh: true, context: w.context));
    await w.attempt(() => p.fetchUtils(force: true));
    await w.attempt(() => p.fetchModalUtils());
    await w.attempt(() => p.fetchItems());
    await w.attempt(() => p.handleSearch('a'));
    await w.attempt(() async => p.clearSearch());
    await w.attempt(() => p.createBudgetItem(data: const {}));
    await w.attempt(() => p.updateBudgetItem(id: '1', data: const {}));
    await w.attempt(() => p.deleteBudgetItem(id: '1'));
    await w.attempt(() => p.fetchHistoryById(id: '1', force: true));
    await w.attempt(() async => p.resetStateAndData());
    expect(p.hasListeners, isTrue, reason: 'still mounted in the app');
  });
}
