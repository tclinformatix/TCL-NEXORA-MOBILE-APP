import 'package:material_ui/material_ui.dart';

import '../../models/common/catalogue_analytics.dart';
import '../../repositories/common/catalogue_analytics_reader.dart';
import '../../screens/attendance/widgets/analytics_kpi_tile.dart';
import '../../theme/app_status_colors.dart';
import '../../theme/app_theme.dart';
import '../erp/erp_widgets.dart';
import '../general/kpi_grid.dart';
import '../general/modal_header_sliver_app_bar.dart';

/// How many categories the chart shows, as the web's does.
const _charted = 8;

/// Opens the figures behind a company's catalogue.
Future<void> showCatalogueAnalytics(
  BuildContext context, {
  required CatalogueAnalyticsReader repository,
  required String companyId,
  required String companyName,
  required String title,
}) => showErpSheet<void>(
  context,
  CatalogueAnalyticsSheet(
    title: title,
    fetch: () => repository.fetchAnalytics(companyId),
    companyName: companyName,
  ),
);

/// The company's category and item counts, and which categories hold the most
/// items.
class CatalogueAnalyticsSheet extends StatefulWidget {
  final String title;
  final Future<CatalogueAnalytics> Function() fetch;
  final String companyName;

  const CatalogueAnalyticsSheet({
    super.key,
    required this.title,
    required this.fetch,
    required this.companyName,
  });

  @override
  State<CatalogueAnalyticsSheet> createState() =>
      _CatalogueAnalyticsSheetState();
}

class _CatalogueAnalyticsSheetState extends State<CatalogueAnalyticsSheet> {
  late final Future<CatalogueAnalytics> _analytics = widget.fetch();

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.only(left: 16, right: 16, top: 8, bottom: 8),
      child: CustomScrollView(
        shrinkWrap: true,
        slivers: [
          ModalHeaderSliverAppBar(
            icon: Icons.analytics_outlined,
            title: widget.title,
            onClose: () => Navigator.pop(context),
          ),
          SliverPadding(
            padding: const EdgeInsets.only(top: 12, bottom: 8),
            sliver: SliverToBoxAdapter(
              child: FutureBuilder<CatalogueAnalytics>(
                future: _analytics,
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

  Widget _body(BuildContext context, CatalogueAnalytics data) {
    final theme = Theme.of(context);
    final charted = data.categories.take(_charted).toList();
    // The list is fullest first; a bar is its share of the fullest.
    final most = charted.isEmpty ? 0 : charted.first.items;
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
              icon: Icons.category_outlined,
              label: 'Total Categories',
              value: erpAmount(data.categories.length.toDouble()),
              color: AppTheme.primaryColor,
              showBorder: true,
            ),
            AnalyticsKpiTile(
              icon: Icons.inventory_2_outlined,
              label: 'Total Active Items',
              value: erpAmount(data.totalItems.toDouble()),
              color: AppStatusColors.hue(AccentHue.cyan),
              showBorder: true,
            ),
            AnalyticsKpiTile(
              icon: Icons.warehouse_outlined,
              label: 'Stock Items',
              value: erpAmount(data.stockItems.toDouble()),
              detail: '${erpAmount(data.serviceItems.toDouble())} service',
              color: AppStatusColors.base(StatusTone.success),
              showBorder: true,
            ),
            AnalyticsKpiTile(
              icon: Icons.build_outlined,
              label: 'Producible / Tools',
              value: '${data.producibleItems} / ${data.toolItems}',
              color: AppStatusColors.base(StatusTone.neutral),
              showBorder: true,
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text('Items per Category', style: theme.textTheme.titleSmall),
        if (charted.isEmpty)
          Text('Nothing to chart yet.', style: theme.textTheme.labelLarge)
        else
          for (final category in charted)
            Column(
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
                  color: const Color(0xFF4F46E5),
                  backgroundColor: AppStatusColors.base(
                    StatusTone.neutral,
                  ).withValues(alpha: 0.14),
                ),
              ],
            ),
      ],
    );
  }
}
