// The item sub-category pages' providers, through the app's own repository, on
// sample data and on a failing server: every public call, in the order the
// pages make them.
import 'package:nexora/providers/inventoryManagementProviders/item_sub_category_details_provider.dart';
import 'package:nexora/providers/inventoryManagementProviders/item_sub_category_list_provider.dart';
import 'package:nexora/providers/inventoryManagementProviders/item_sub_category_options.dart';
import 'package:nexora/repositories/common/report_file_repository.dart';
import 'package:nexora/repositories/inventoryManagementRepositories/item_sub_category_repository.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('item sub-category list answers every call', (w, backend) async {
    final p = ItemSubCategoryListProvider(
      w.read<ItemSubCategoryRepository>(),
      reports: w.read<ReportFileRepository>(),
    );
    await w.attempt(() => p.checkPermissions(w.context));
    await w.attempt(p.loadUtils);
    await w.attempt(p.loadCompanyOptions);
    await w.attempt(p.loadOptions);
    await w.attempt(() => p.selectCompany('c-1'));
    await w.attempt(
      () => p.setFilter(ItemSubCategoryListProvider.categoryFilter, 'a'),
    );
    await w.attempt(() => p.search('tool'));
    await w.attempt(p.resetFilters);
    await w.attempt(p.fetch);
    await w.attempt(p.list.loadMore);
    await w.attempt(p.list.retryMore);
    await w.attempt(() => p.create(categoryId: 'a', name: 'Tools'));
    await w.attempt(() => p.delete('1'));
    p.canView;
    p.canCreate;
    p.canDelete;
    p.canViewHistory;
    p.canViewAllHistory;
    p.canExport;
    p.isExporting;
    p.bulkFormats;
    p.restoreNavigationState(p.captureNavigationState() ?? const {});
    p.dispose();
  });

  providerTest('item sub-category picker answers every call', (
    w,
    backend,
  ) async {
    final options = ItemSubCategoryOptions(
      w.read<ItemSubCategoryRepository>(),
      companyId: 'c-1',
    );
    await w.attempt(options.categories.load);
    await w.attempt(() => options.categories.search('elec'));
    await w.attempt(options.categories.loadMore);
    options.dispose();
  });

  providerTest('item sub-category record answers every call', (
    w,
    backend,
  ) async {
    final p = ItemSubCategoryDetailsProvider(
      repository: w.read<ItemSubCategoryRepository>(),
      id: '1',
    );
    await w.attempt(() => p.checkPermissions(w.context));
    // Before the record there is nothing to search under.
    await w.attempt(() => p.searchItems('a'));
    await w.attempt(p.load);
    await w.attempt(() => p.searchItems('lap'));
    await w.attempt(p.items.loadMore);
    await w.attempt(() => p.rename('Tools'));
    await w.attempt(p.delete);
    p.canView;
    p.canEdit;
    p.canDelete;
    p.canViewHistory;
    p.canCreateItem;
    p.itemSearch;
    p.dispose();
  });
}
