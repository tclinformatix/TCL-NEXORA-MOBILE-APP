import 'package:material_ui/material_ui.dart';

import '../../../models/inventoryManagement/item_models.dart';
import '../../../theme/app_status_colors.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/erp/erp_widgets.dart';
import '../../../widgets/general/kpi_grid.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../attendance/widgets/analytics_kpi_tile.dart';

/// How many categories and alerts are listed, as the web does.
const _listed = 5;

/// A company's items by type, its fullest categories, and what is running out.
class ItemSummarySheet extends StatefulWidget {
  final Future<ItemSummary> Function() fetch;
  final String companyName;

  /// Narrows the list to a category's items.
  final void Function(String id, String name) onCategory;

  const ItemSummarySheet({
    super.key,
    required this.fetch,
    required this.companyName,
    required this.onCategory,
  });

  @override
  State<ItemSummarySheet> createState() => _ItemSummarySheetState();
}

class _ItemSummarySheetState extends State<ItemSummarySheet> {
  late final Future<ItemSummary> _summary = widget.fetch();

  /// Whether the reorder suggestions are shown in place of the low stock.
  bool _reorders = false;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.only(left: 16, right: 16, top: 8, bottom: 8),
      child: CustomScrollView(
        shrinkWrap: true,
        slivers: [
          ModalHeaderSliverAppBar(
            icon: Icons.analytics_outlined,
            title: 'Item Summary',
            onClose: () => Navigator.pop(context),
          ),
          SliverPadding(
            padding: const EdgeInsets.only(top: 12, bottom: 8),
            sliver: SliverToBoxAdapter(
              child: FutureBuilder<ItemSummary>(
                future: _summary,
                builder: (context, snapshot) {
                  final data = snapshot.data;
                  if (data == null) {
                    return const Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  return _body(context, data);
                },
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _body(BuildContext context, ItemSummary data) {
    final theme = Theme.of(context);
    String share(int count) => data.total == 0
        ? '0.0% of total'
        : '${(count * 100 / data.total).toStringAsFixed(1)}% of total';
    final special = data.producibleItems + data.toolItems;
    final categories = data.categories.take(_listed).toList();
    final most = categories.isEmpty ? 0 : categories.first.items;
    final alerts = (_reorders ? data.reorders : data.lowStock)
        .take(_listed)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        if (widget.companyName.isNotEmpty)
          Text(widget.companyName, style: theme.textTheme.labelLarge),
        KpiGrid(
          baseRatio: 1.6,
          tiles: [
            AnalyticsKpiTile(
              icon: Icons.inventory_2_outlined,
              label: 'Total Items',
              value: erpAmount(data.total.toDouble()),
              color: AppTheme.primaryColor,
              showBorder: true,
            ),
            AnalyticsKpiTile(
              icon: Icons.warehouse_outlined,
              label: 'Stock Items',
              value: erpAmount(data.stockItems.toDouble()),
              detail: share(data.stockItems),
              color: AppStatusColors.base(StatusTone.success),
              showBorder: true,
            ),
            AnalyticsKpiTile(
              icon: Icons.handyman_outlined,
              label: 'Service Items',
              value: erpAmount(data.serviceItems.toDouble()),
              detail: share(data.serviceItems),
              color: AppStatusColors.hue(AccentHue.cyan),
              showBorder: true,
            ),
            AnalyticsKpiTile(
              icon: Icons.build_outlined,
              label: 'Producible & Tools',
              value: erpAmount(special.toDouble()),
              detail: share(special),
              color: AppStatusColors.base(StatusTone.neutral),
              showBorder: true,
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text('Top Categories', style: theme.textTheme.titleSmall),
        if (categories.isEmpty)
          Text('No categories yet.', style: theme.textTheme.labelLarge)
        else
          for (final category in categories)
            InkWell(
              onTap: () {
                Navigator.pop(context);
                widget.onCategory(category.id, category.name);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 4,
                  children: [
                    Row(
                      spacing: 8,
                      children: [
                        Expanded(
                          child: Text(
                            category.name,
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                        Text(
                          erpAmount(category.items.toDouble()),
                          style: theme.textTheme.labelMedium,
                        ),
                      ],
                    ),
                    LinearProgressIndicator(
                      value: most == 0 ? 0 : category.items / most,
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(4),
                      color: AppTheme.primaryColor,
                      backgroundColor: AppStatusColors.base(
                        StatusTone.neutral,
                      ).withValues(alpha: 0.14),
                    ),
                  ],
                ),
              ),
            ),
        const SizedBox(height: 4),
        ErpSegmentedField(
          label: 'Stock Alerts',
          choices: {
            'low': 'Low Stock (${data.lowStock.length})',
            'reorder': 'Reorders (${data.reorders.length})',
          },
          value: _reorders ? 'reorder' : 'low',
          onChanged: (value) => setState(() => _reorders = value == 'reorder'),
        ),
        if (alerts.isEmpty)
          Text(
            _reorders ? 'Nothing to reorder.' : 'Nothing is low on stock.',
            style: theme.textTheme.labelLarge,
          )
        else
          for (final alert in alerts) _alert(context, alert),
      ],
    );
  }

  Widget _alert(BuildContext context, ItemStockAlert alert) {
    final unit = alert.baseUomSymbol.isEmpty ? '' : ' ${alert.baseUomSymbol}';
    return ErpCard(
      tag: alert.sku,
      title: alert.name,
      details: _reorders
          ? [
              CardDetail('Reorder Qty', '${erpAmount(alert.reorderQty)}$unit'),
              CardDetail(
                'Suggested',
                '${erpAmount(alert.suggestedOrderQty)}$unit',
              ),
            ]
          : [
              CardDetail('Available', '${erpAmount(alert.available)}$unit'),
              CardDetail('Minimum', '${erpAmount(alert.minStockLevel)}$unit'),
              CardDetail(
                'Shortfall',
                '${erpAmount(alert.shortfall)}$unit',
                valueColor: context.statusColors.text(StatusTone.danger),
              ),
            ],
    );
  }
}
