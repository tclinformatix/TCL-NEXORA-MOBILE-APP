// SignatoryLayersProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/leaveManagementProviders/signatory_layers_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('SignatoryLayersProvider answers every call', (w, backend) async {
    final p = w.read<SignatoryLayersProvider>();
    await w.attempt(() => p.checkActionPermissions(context: w.context, forceRefresh: true));
    await w.attempt(() => p.fetchStep(force: true));
    await w.attempt(() => p.handleSearch('a'));
    await w.attempt(() => p.clearSearch());
    await w.attempt(() => p.goToFirstPage());
    await w.attempt(() => p.goToPreviousPage());
    await w.attempt(() => p.goToNextPage());
    await w.attempt(() => p.goToLastPage());
    await w.attempt(() => p.jumpToPage(1));
    await w.attempt(() => p.changePageSize(1));
    await w.attempt(() => p.fetchFilterDepartments());
    await w.attempt(() => p.searchFilterDepartments('a'));
    await w.attempt(() => p.loadMoreFilterDepartments());
    await w.attempt(() => p.selectDepartment(1));
    await w.attempt(() => p.resetFilters());
    await w.attempt(() => p.createLayer(const {}));
    await w.attempt(() => p.bulkCreateLayers(const {}));
    await w.attempt(() => p.updateLayer(1, const {}));
    await w.attempt(() => p.deleteLayer(1));
    await w.attempt(() => p.fetchHistoryById(1, force: true));
    await w.attempt(() async => p.clearHistoryById());
    await w.attempt(() async => p.resetDataAndState());
    expect(p.hasListeners, isTrue, reason: 'still mounted in the app');
  });
}
