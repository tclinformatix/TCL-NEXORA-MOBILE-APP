// AssetCategoryProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/assetManagementProviders/asset_category_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('AssetCategoryProvider answers every call', (w, backend) async {
    final p = w.read<AssetCategoryProvider>();
    await w.attempt(() => p.checkActionPermissions(forceRefresh: true, context: w.context));
    await w.attempt(() => p.handleSearch('a'));
    await w.attempt(() async => p.clearSearch());
    await w.attempt(() => p.goToFirstPage());
    await w.attempt(() => p.goToPreviousPage());
    await w.attempt(() => p.goToNextPage());
    await w.attempt(() => p.goToLastPage());
    await w.attempt(() => p.jumpToPage(1));
    await w.attempt(() => p.changePageSize(1));
    await w.attempt(() => p.fetchAssetCategories());
    await w.attempt(() => p.createAssetCategory(const {}));
    await w.attempt(() => p.deleteAssetCategory('1'));
    await w.attempt(() => p.fetchUtils());
    await w.attempt(() => p.fetchHistoryById(id: '1', force: true));
    expect(p.hasListeners, isTrue, reason: 'still mounted in the app');
  });
}
