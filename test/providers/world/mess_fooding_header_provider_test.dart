// MessFoodingHeaderProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/messFoodingProviders/mess_fooding_header_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('MessFoodingHeaderProvider answers every call', (w, backend) async {
    final p = w.read<MessFoodingHeaderProvider>();
    await w.attempt(() => p.checkActionPermissions(context: w.context, forceRefresh: true));
    await w.attempt(() => p.fetchUtils(force: true));
    await w.attempt(() => p.selectCompany(1));
    await w.attempt(() => p.selectMessFooding(1));
    await w.attempt(() => p.selectPayPeriod(1));
    await w.attempt(() => p.selectStatus('a'));
    await w.attempt(() => p.resetFilters());
    await w.attempt(() => p.searchFilterMessFoodings('a'));
    await w.attempt(() => p.loadMoreFilterMessFoodings());
    await w.attempt(() => p.searchFilterPayPeriods('a'));
    await w.attempt(() => p.loadMoreFilterPayPeriods());
    await w.attempt(() => p.handleSearch('a'));
    await w.attempt(() => p.clearSearch());
    await w.attempt(() => p.goToFirstPage());
    await w.attempt(() => p.goToPreviousPage());
    await w.attempt(() => p.goToNextPage());
    await w.attempt(() => p.goToLastPage());
    await w.attempt(() => p.jumpToPage(1));
    await w.attempt(() => p.changePageSize(1));
    await w.attempt(() => p.fetchHeaders());
    await w.attempt(() => p.refreshList());
    await w.attempt(() async => p.startMultiSelect());
    await w.attempt(() async => p.toggleSelectAll());
    await w.attempt(() => p.createHeader(const {}));
    await w.attempt(() => p.requestHistoryById(1));
    await w.attempt(() async => p.restoreNavigationState(const {}));
    await w.attempt(() async => p.resetDataAndState());
    expect(p.hasListeners, isTrue, reason: 'still mounted in the app');
  });
}
