import '../../models/common/erp_utils_models.dart';
import '../../repositories/inventoryManagementRepositories/item_sub_category_repository.dart';
import '../../utils/api_endpoints.dart';
import '../common/erp_pickers.dart';

/// The categories a sub-category is filed and filtered under.
class ItemSubCategoryOptions extends ErpOptionSource {
  ItemSubCategoryOptions(
    ItemSubCategoryRepository repository, {
    super.companyId,
  }) : super(repository, ApiEndpoints.itemSubCategoryUtils);

  late final categories = picker<ErpOption>(
    'item_categories',
    erpNameAndCodeOption,
  );
}
