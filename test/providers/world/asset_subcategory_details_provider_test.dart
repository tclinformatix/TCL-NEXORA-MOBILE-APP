// AssetSubCategoryDetailsProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/assetManagementProviders/asset_subcategory_details_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('AssetSubCategoryDetailsProvider answers every call', (w, backend) async {
    final p = w.read<AssetSubCategoryDetailsProvider>();
    await w.attempt(() => p.checkActionPermissions(forceRefresh: true, context: w.context));
    await w.attempt(() => p.handleAssetsSearch('a'));
    await w.attempt(() async => p.clearAssetsSearch());
    await w.attempt(() => p.goToFirstPageAssets());
    await w.attempt(() => p.goToPreviousPageAssets());
    await w.attempt(() => p.goToNextPageAssets());
    await w.attempt(() => p.goToLastPageAssets());
    await w.attempt(() => p.jumpToPageAssets(1));
    await w.attempt(() => p.changePageSizeAssets(1));
    await w.attempt(() => p.fetchSubCategoryDetails(id: '1', force: true));
    await w.attempt(() => p.fetchSubCategoryAssets());
    await w.attempt(() => p.updateSubCategory('1', const {}));
    await w.attempt(() => p.setFieldRequirement('1', const {}));
    await w.attempt(() => p.updateFieldRequirement('1', '1', const {}));
    await w.attempt(() => p.deleteAssetSubCategoryFieldRequirement('1', '1'));
    await w.attempt(() => p.fetchUtils());
    await w.attempt(() => p.fetchFieldRequirementHistory(fieldPk: '1', force: true));
    await w.attempt(() async => p.resetDataAndState());
    expect(p.hasListeners, isTrue, reason: 'still mounted in the app');
  });
}
