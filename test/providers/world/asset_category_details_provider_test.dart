// AssetCategoryDetailsProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:nexora/providers/assetManagementProviders/asset_category_details_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('AssetCategoryDetailsProvider answers every call', (
    w,
    backend,
  ) async {
    final p = w.read<AssetCategoryDetailsProvider>();
    await w.attempt(
      () => p.checkActionPermissions(forceRefresh: true, context: w.context),
    );
    await w.attempt(() => p.fetchAssetCategoryDetails(id: '1', force: true));
    await w.attempt(() => p.fetchAssetCategorySubCategories());
    await w.attempt(() => p.fetchAssetCategoryAssets());
    await w.attempt(() => p.subCategoryList.loadMore());
    await w.attempt(() => p.assetList.loadMore());
    await w.attempt(() => p.handleSubCategorySearch('a'));
    await w.attempt(() async => p.clearSubCategorySearch());
    await w.attempt(() => p.handleAssetCategoryAssetsSearch('a'));
    await w.attempt(() async => p.clearCategoryAssetsSearch());
    await w.attempt(() => p.updateAssetCategory('1', const {}));
    await w.attempt(() => p.assetCategorySetFieldRequirement('1', const {}));
    await w.attempt(
      () => p.assetCategoryUpdateFieldRequirement('1', '1', const {}),
    );
    await w.attempt(() => p.deleteAssetCategoryFieldRequirement('1', '1'));
    await w.attempt(() => p.fetchUtils());
    await w.attempt(
      () => p.fetchAssetFieldRequirementHistory(
        categoryId: '1',
        id: '1',
        force: true,
      ),
    );
  });
}
