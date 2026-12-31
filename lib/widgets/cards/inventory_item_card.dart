import 'package:material_ui/material_ui.dart';

import '../../models/inventoryManagement/inventory_item_models.dart';
import '../erp/erp_record_page.dart';
import '../erp/erp_widgets.dart';

/// An inventory item, among the records of the page it belongs to.
class InventoryItemCard extends StatelessWidget {
  final InventoryItem item;
  final VoidCallback? onTap;

  const InventoryItemCard({super.key, required this.item, this.onTap});

  @override
  Widget build(BuildContext context) => ErpCard(
    tag: item.sku,
    title: item.name,
    subtitle: item.subCategoryName,
    status: erpActiveStatus(item.isActive),
    details: [
      CardDetail('Base UoM', erpOrDash(item.baseUom)),
      CardDetail('Type', erpOrDash(item.kinds.join(', '))),
      CardDetail(
        'Min / Reorder',
        '${erpQuantity(item.minStockLevel)} / '
            '${erpQuantity(item.reorderQty)}',
      ),
      CardDetail('Batch / Serial', erpOrDash(item.tracking.join(', '))),
    ],
    onTap: onTap,
  );
}
