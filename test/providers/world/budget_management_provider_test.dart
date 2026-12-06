// BudgetManagementProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/projectManagementProviders/budget_management_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('BudgetManagementProvider answers every call', (w, backend) async {
    final p = w.read<BudgetManagementProvider>();
    await w.attempt(() => p.checkActionPermissions(forceRefresh: true, context: w.context));
    await w.attempt(() => p.handleSearch('a'));
    await w.attempt(() async => p.clearSearch());
    await w.attempt(() => p.fetchBudgetHeaders());
    await w.attempt(() => p.goToFirstPage());
    await w.attempt(() => p.goToPreviousPage());
    await w.attempt(() => p.goToNextPage());
    await w.attempt(() => p.goToLastPage());
    await w.attempt(() => p.jumpToPage(1));
    await w.attempt(() => p.changePageSize(1));
    await w.attempt(() => p.createBudgetHeader(boqItemId: '1', title: '1'));
    await w.attempt(() => p.updateBudgetHeader(id: '1', title: '1'));
    await w.attempt(() => p.deleteBudgetHeader(id: '1'));
    await w.attempt(() => p.fetchUtils());
    await w.attempt(() => p.fetchUtilsForModal());
    await w.attempt(() => p.fetchHistoryById(id: '1', force: true));
    expect(p.hasListeners, isTrue, reason: 'still mounted in the app');
  });
}
