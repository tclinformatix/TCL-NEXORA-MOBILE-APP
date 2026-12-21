import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/procurementManagement/raised_requisition_models.dart';
import '../../../providers/procurementManagementProviders/raised_requisition_list_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/erp/erp_widgets.dart';
import '../../../widgets/general/kpi_grid.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../attendance/widgets/analytics_kpi_tile.dart';
import '../utils/raised_requisition_widgets.dart';

/// Opens the summary of [provider]'s raises. The sheet is a route of its own,
/// so it is given the page's provider.
Future<void> showRaisedSummary(
  BuildContext context,
  RaisedRequisitionListProvider provider,
) => showErpSheet<void>(
  context,
  ChangeNotifierProvider.value(
    value: provider,
    child: const RaisedSummarySheet(),
  ),
);

IconData _statusIcon(String status) => switch (status) {
  RaisedStatus.pending => Icons.hourglass_top_rounded,
  RaisedStatus.rfq => Icons.request_quote_outlined,
  RaisedStatus.poCreated => Icons.receipt_long_outlined,
  RaisedStatus.poApproved => Icons.verified_outlined,
  RaisedStatus.cancelled => Icons.cancel_outlined,
  _ => Icons.label_outline_rounded,
};

/// How many raises are in each status under the page's filters, as KPI tiles.
/// Tapping a status closes the sheet and shows only those raises; tapping the
/// chosen one again shows all.
class RaisedSummarySheet extends StatelessWidget {
  const RaisedSummarySheet({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RaisedRequisitionListProvider>();
    final statistics = provider.statistics;
    final selected = provider.filter(
      RaisedRequisitionListProvider.statusFilter,
    );

    void choose(String status) {
      Navigator.pop(context);
      provider.setFilter(
        RaisedRequisitionListProvider.statusFilter,
        status == selected ? null : status,
      );
    }

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(left: 16, right: 16, top: 8, bottom: 8),
        child: CustomScrollView(
          shrinkWrap: true,
          slivers: [
            ModalHeaderSliverAppBar(
              icon: Icons.analytics_outlined,
              title: 'Raised Requisition Summary',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.only(top: 12, bottom: 8),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 8,
                  children: [
                    if (provider.company?.companyName != null)
                      Text(
                        provider.company!.companyName,
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                    KpiGrid(
                      baseRatio: 1.6,
                      tiles: [
                        AnalyticsKpiTile(
                          icon: Icons.shopping_cart_checkout_rounded,
                          label: provider.hasActiveFilters
                              ? 'Matching Raises'
                              : 'Total Raises',
                          value: '${statistics.total}',
                          color: AppTheme.primaryColor,
                          showBorder: true,
                        ),
                        for (final entry in statistics.statuses)
                          AnalyticsKpiTile(
                            icon: _statusIcon(entry.status),
                            label: entry.label.isEmpty
                                ? erpChoiceLabel(
                                    provider.choices.statuses,
                                    entry.status,
                                  )
                                : entry.label,
                            value: '${entry.count}',
                            detail: entry.status == selected
                                ? 'Showing these · tap to show all'
                                : 'Tap to show only these',
                            color: raisedStatusColor(entry.status),
                            showBorder: true,
                            isSelected: entry.status == selected,
                            onTap: () => choose(entry.status),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
