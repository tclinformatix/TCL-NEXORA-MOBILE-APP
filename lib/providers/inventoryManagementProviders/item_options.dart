import '../../models/common/erp_json.dart';
import '../../models/common/erp_utils_models.dart';
import '../../repositories/inventoryManagementRepositories/item_repository.dart';
import '../../utils/api_endpoints.dart';
import '../common/erp_pickers.dart';

/// "Name (symbol)", as the web labels a unit of measurement.
ErpOption erpUnitOption(Map<String, dynamic> json) {
  final name = erpText(json['name']);
  final symbol = erpText(json['symbol']);
  return ErpOption(
    id: erpText(json['id']),
    label: symbol.isEmpty ? name : '$name ($symbol)',
  );
}

ErpOption erpSupplierOption(Map<String, dynamic> json) =>
    ErpOption(id: erpText(json['id']), label: erpText(json['supplier_name']));

/// The dropdowns of the item pages, from the item's own utils.
class ItemOptions extends ErpOptionSource {
  ItemOptions(ItemRepository repository, {super.companyId})
    : super(repository, ApiEndpoints.itemUtils);

  /// The category whose sub-categories are offered.
  String? categoryId;

  late final categories = picker<ErpOption>('categories', erpNameAndCodeOption);

  late final subCategories = picker<ErpOption>(
    'sub_categories',
    erpNameAndCodeOption,
    params: () => categoryId == null ? null : {'category_id': categoryId},
  );

  late final suppliers = picker<ErpOption>('supplier', erpSupplierOption);

  /// The form has a field each for these, and a search narrows the list it is
  /// made on, so every field takes its own.
  ErpPicker<ErpOption> newUnitPicker() =>
      picker<ErpOption>('uom', erpUnitOption);

  late final taxCodes = picker<ErpOption>('tax_codes', erpNameAndCodeOption);

  late final warehouses = picker<ErpOption>('warehouse', erpNameAndCodeOption);
}
