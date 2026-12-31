// The item category pages' providers, through the app's own repository, on
// sample data and on a failing server: every public call, in the order the
// pages make them.
import 'package:nexora/models/inventoryManagement/item_category_models.dart';
import 'package:nexora/providers/inventoryManagementProviders/item_category_details_provider.dart';
import 'package:nexora/providers/inventoryManagementProviders/item_category_list_provider.dart';
import 'package:nexora/providers/inventoryManagementProviders/item_category_options.dart';
import 'package:nexora/repositories/common/report_file_repository.dart';
import 'package:nexora/repositories/inventoryManagementRepositories/item_category_repository.dart';
import 'package:nexora/repositories/inventoryManagementRepositories/item_sub_category_repository.dart';

import '../../helpers/provider_world.dart';

const _draft = ItemCategoryDraft(name: 'Tools', valuationMethod: 'FIFO');

void main() {
  providerTest('item category list answers every call', (w, backend) async {
    final p = ItemCategoryListProvider(
      w.read<ItemCategoryRepository>(),
      reports: w.read<ReportFileRepository>(),
    );
    await w.attempt(() => p.checkPermissions(w.context));
    await w.attempt(p.loadUtils);
    await w.attempt(p.loadCompanyOptions);
    await w.attempt(p.loadOptions);
    await w.attempt(() => p.selectCompany('c-1'));
    await w.attempt(
      () => p.setFilter(ItemCategoryListProvider.parentFilter, 'a'),
    );
    await w.attempt(
      () => p.setFilter(ItemCategoryListProvider.valuationFilter, 'FIFO'),
    );
    await w.attempt(
      () => p.setFilter(ItemCategoryListProvider.statusFilter, 'true'),
    );
    await w.attempt(() => p.search('tool'));
    await w.attempt(p.resetFilters);
    await w.attempt(p.fetch);
    await w.attempt(p.reload);
    await w.attempt(p.list.loadMore);
    await w.attempt(p.list.retryMore);
    await w.attempt(() => p.create(_draft));
    await w.attempt(() => p.delete('1'));
    p.canView;
    p.canCreate;
    p.canDelete;
    p.canViewHistory;
    p.canViewAllHistory;
    p.canExport;
    p.isExporting;
    p.bulkFormats;
    p.valuationMethods;
    p.restoreNavigationState(p.captureNavigationState() ?? const {});
    p.dispose();
  });

  providerTest('item category pickers answer every call', (w, backend) async {
    final options = ItemCategoryOptions(
      w.read<ItemCategoryRepository>(),
      companyId: 'c-1',
    );
    final parent = options.newParentPicker(excluding: 'a');
    final account = options.newAccountPicker();
    await w.attempt(options.parents.load);
    await w.attempt(() => parent.search('elec'));
    await w.attempt(parent.loadMore);
    await w.attempt(account.load);
    await w.attempt(() => account.search('stock'));
    await w.attempt(account.loadMore);
    options.dispose();
  });

  providerTest('item category record answers every call', (w, backend) async {
    final p = ItemCategoryDetailsProvider(
      repository: w.read<ItemCategoryRepository>(),
      subCategoryRepository: w.read<ItemSubCategoryRepository>(),
      id: '1',
    );
    await w.attempt(() => p.checkPermissions(w.context));
    // Before the record there is nothing to search under.
    await w.attempt(() => p.searchSubCategories('a'));
    await w.attempt(() => p.searchItems('a'));
    await w.attempt(p.load);
    await w.attempt(() => p.searchSubCategories('note'));
    await w.attempt(() => p.searchItems('lap'));
    await w.attempt(p.subCategories.loadMore);
    await w.attempt(p.items.loadMore);
    await w.attempt(
      () => p.createSubCategory(categoryId: '1', name: 'Tablets'),
    );
    await w.attempt(() => p.update(_draft));
    await w.attempt(p.delete);
    p.canView;
    p.canEdit;
    p.canDelete;
    p.canViewHistory;
    p.valuationMethods;
    p.subCategorySearch;
    p.itemSearch;
    p.dispose();
  });
}
