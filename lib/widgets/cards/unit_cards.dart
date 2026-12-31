import 'package:material_ui/material_ui.dart';

import '../../models/inventoryManagement/uom_conversion_models.dart';
import '../../models/inventoryManagement/uom_models.dart';
import '../erp/erp_widgets.dart';

/// The menu of a unit's or a conversion's card. An action left null is not
/// offered.
List<ErpAction> _rowActions(VoidCallback? onHistory, VoidCallback? onDelete) =>
    [
      if (onHistory != null)
        (icon: Icons.history_rounded, label: 'View History', onTap: onHistory),
      if (onDelete != null)
        (icon: Icons.delete_outline_rounded, label: 'Delete', onTap: onDelete),
    ];

/// A unit of measurement, in its own list or among an item's tabs.
class UomCard extends StatelessWidget {
  final UomRow unit;
  final VoidCallback? onTap;
  final VoidCallback? onHistory;
  final VoidCallback? onDelete;

  const UomCard({
    super.key,
    required this.unit,
    this.onTap,
    this.onHistory,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) => ErpCard(
    tag: unit.symbol,
    title: unit.name,
    onTap: onTap,
    actions: _rowActions(onHistory, onDelete),
  );
}

/// A rule for converting between two units.
class UomConversionCard extends StatelessWidget {
  final UomConversion rule;
  final VoidCallback? onTap;
  final VoidCallback? onHistory;
  final VoidCallback? onDelete;

  const UomConversionCard({
    super.key,
    required this.rule,
    this.onTap,
    this.onHistory,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) => ErpCard(
    tag: rule.typeLabel,
    title: '${rule.fromLabel} → ${rule.toLabel}',
    status: erpActiveStatus(rule.isActive),
    details: rule.isFormula
        ? [
            CardDetail('Formula', rule.formula, maxLines: 2),
            CardDetail(
              'Inverse',
              rule.inverseFormula.isEmpty ? '—' : rule.inverseFormula,
              maxLines: 2,
            ),
          ]
        : [CardDetail('Factor', uomFactorText(rule.factor))],
    onTap: onTap,
    actions: _rowActions(onHistory, onDelete),
  );
}
