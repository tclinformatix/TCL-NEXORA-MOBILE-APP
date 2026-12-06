// AssetSubCategoryProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/assetManagementProviders/asset_subcategory_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('AssetSubCategoryProvider answers every call', (w, backend) async {
    final p = w.read<AssetSubCategoryProvider>();
    await w.attempt(() => p.checkActionPermissions(forceRefresh: true, context: w.context));
    await w.attempt(() => p.handleSearch('a'));
    await w.attempt(() async => p.clearSearch());
    await w.attempt(() => p.goToFirstPage());
    await w.attempt(() => p.goToPreviousPage());
    await w.attempt(() => p.goToNextPage());
    await w.attempt(() => p.goToLastPage());
    await w.attempt(() => p.jumpToPage(1));
    await w.attempt(() => p.changePageSize(1));
    await w.attempt(() => p.selectCompany('1'));
    await w.attempt(() => p.selectCategory('1'));
    await w.attempt(() => p.fetchAssetSubCategories());
    await w.attempt(() => p.createAssetSubCategory(const {}));
    await w.attempt(() => p.deleteAssetSubCategory('1'));
    await w.attempt(() => p.fetchUtils());
    await w.attempt(() => p.fetchHistoryById(id: '1', force: true));
    await w.attempt(() async => p.resetDataAndState());
    expect(p.hasListeners, isTrue, reason: 'still mounted in the app');
  });
}
