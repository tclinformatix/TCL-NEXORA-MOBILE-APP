// The item pages' providers, through the app's own repositories, on sample data
// and on a failing server: every public call, in the order the pages make them.
import 'package:nexora/models/inventoryManagement/item_category_models.dart';
import 'package:nexora/models/inventoryManagement/item_models.dart';
import 'package:nexora/providers/inventoryManagementProviders/item_details_provider.dart';
import 'package:nexora/providers/inventoryManagementProviders/item_form_provider.dart';
import 'package:nexora/providers/inventoryManagementProviders/item_list_provider.dart';
import 'package:nexora/providers/inventoryManagementProviders/item_options.dart';
import 'package:nexora/repositories/common/report_file_repository.dart';
import 'package:nexora/repositories/inventoryManagementRepositories/item_category_repository.dart';
import 'package:nexora/repositories/inventoryManagementRepositories/item_repository.dart';
import 'package:nexora/repositories/inventoryManagementRepositories/item_sub_category_repository.dart';

import '../../helpers/provider_world.dart';

const _draft = ItemDraft(
  name: 'Dock',
  subCategoryId: 's',
  baseUomId: 'u',
  purchaseUomId: 'u',
  saleUomId: 'u',
);

void main() {
  providerTest('item list answers every call', (w, backend) async {
    final p = ItemListProvider(
      w.read<ItemRepository>(),
      reports: w.read<ReportFileRepository>(),
    );
    await w.attempt(() => p.checkPermissions(w.context));
    await w.attempt(p.loadUtils);
    await w.attempt(p.loadCompanyOptions);
    await w.attempt(p.loadOptions);
    await w.attempt(() => p.selectCompany('c-1'));
    await w.attempt(() => p.setFilter(ItemListProvider.categoryFilter, 'a'));
    await w.attempt(() => p.setFilter(ItemListProvider.subCategoryFilter, 'b'));
    await w.attempt(() => p.setFilter(ItemListProvider.activeFilter, 'true'));
    await w.attempt(() => p.search('lap'));
    await w.attempt(p.resetFilters);
    await w.attempt(p.fetch);
    await w.attempt(p.list.loadMore);
    await w.attempt(p.list.retryMore);
    await w.attempt(() => p.delete('1'));
    await w.attempt(() => p.clone('1', 'Spare'));
    // Nothing ticked: nothing is sent.
    await w.attempt(() => p.setSelectedActive(true));
    p.enterSelectionMode('1');
    await w.attempt(() => p.setSelectedActive(false));
    await w.attempt(p.fetchSummary);
    p.canView;
    p.canCreate;
    p.canEdit;
    p.canDelete;
    p.canViewHistory;
    p.canViewAllHistory;
    p.canExport;
    p.isExporting;
    p.bulkFormats;
    p.restoreNavigationState(p.captureNavigationState() ?? const {});
    p.dispose();
  });

  providerTest('item pickers answer every call', (w, backend) async {
    final options = ItemOptions(w.read<ItemRepository>(), companyId: 'c-1');
    // No category, so no sub categories to ask for.
    await w.attempt(options.subCategories.load);
    options.categoryId = 'a';
    for (final picker in [
      options.categories,
      options.subCategories,
      options.suppliers,
      options.newUnitPicker(),
      options.taxCodes,
      options.warehouses,
    ]) {
      await w.attempt(picker.load);
      await w.attempt(() => picker.search('a'));
      await w.attempt(picker.loadMore);
    }
    options.dispose();
  });

  providerTest('item form answers every call', (w, backend) async {
    final p = ItemFormProvider(
      repository: w.read<ItemRepository>(),
      categoryRepository: w.read<ItemCategoryRepository>(),
      subCategoryRepository: w.read<ItemSubCategoryRepository>(),
      companyId: 'c-1',
    );
    await w.attempt(() => p.checkPermissions(w.context));
    await w.attempt(p.loadChoices);
    await w.attempt(() => p.create(_draft));
    await w.attempt(
      () => p.createCategory(
        const ItemCategoryDraft(name: 'Tools', valuationMethod: 'FIFO'),
      ),
    );
    await w.attempt(() => p.createSubCategory('a', 'Hammers'));
    p.canCreateCategory;
    p.canCreateSubCategory;
    p.valuationMethods;
    p.dispose();
  });

  providerTest('item record answers every call', (w, backend) async {
    final p = ItemDetailsProvider(
      repository: w.read<ItemRepository>(),
      id: '1',
    );
    await w.attempt(() => p.checkPermissions(w.context));
    await w.attempt(p.load);
    await w.attempt(() => p.searchSuppliers('acme'));
    await w.attempt(() => p.searchSuppliers(' acme '));
    await w.attempt(p.suppliers.loadMore);
    await w.attempt(() => p.update(_draft));
    await w.attempt(p.delete);
    await w.attempt(
      () => p.linkSupplier('2', const ItemSupplierDraft(supplierSku: 'A')),
    );
    await w.attempt(
      () => p.updateSupplier('3', const ItemSupplierDraft(leadTimeDays: '2')),
    );
    const link = ItemSupplier(id: '3', supplierName: 'Acme');
    await w.attempt(() => p.preferSupplier(link));
    await w.attempt(() => p.unlinkSupplier(link));
    p.canView;
    p.canEdit;
    p.canDelete;
    p.canViewHistory;
    p.canViewUnits;
    p.canViewConversions;
    p.showsSerials;
    p.showsBatches;
    p.showsStock;
    p.stock;
    p.supplierSearch;
    p.dispose();
  });
}
