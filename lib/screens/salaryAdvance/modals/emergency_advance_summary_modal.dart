import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/salaryAdvance/emergency_advance_payout_models.dart';
import '../../../providers/salaryAdvanceProviders/emergency_advance_payouts_provider.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/general/kpi_grid.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../attendance/widgets/analytics_kpi_tile.dart';

/// One KPI tile: which counter it shows and the list filter it applies. A tile
/// narrows the list by a status **or** a next step, never both.
class _Tile {
  final String label;
  final String detail;
  final IconData icon;
  final Color color;
  final int Function(EmergencyAdvanceSummary summary) count;
  final String? status;
  final String? nextAction;

  const _Tile({
    required this.label,
    required this.detail,
    required this.icon,
    required this.color,
    required this.count,
    this.status,
    this.nextAction,
  });
}

final _tiles = [
  _Tile(
    label: 'Unresolved',
    detail: 'waiting on someone',
    icon: Icons.error_outline_rounded,
    color: Colors.orange,
    count: (summary) => summary.unresolved,
    status: EmergencyAdvanceStatus.unresolved,
  ),
  _Tile(
    label: 'Payable Now',
    detail: 'from approved payroll',
    icon: Icons.payments_outlined,
    color: Colors.green,
    count: (summary) => summary.payableNow,
    nextAction: EmergencyAdvanceNextAction.payFromPayroll,
  ),
  _Tile(
    label: 'Need Advance',
    detail: 'payroll not approved',
    icon: Icons.request_quote_outlined,
    color: Colors.indigo,
    count: (summary) => summary.needsAdvance,
    nextAction: EmergencyAdvanceNextAction.startAdvance,
  ),
  _Tile(
    label: 'In Progress',
    detail: 'advance on its way',
    icon: Icons.hourglass_top_rounded,
    color: Colors.blue,
    count: (summary) => summary.inProgress,
    status: EmergencyAdvanceStatus.inProgress,
  ),
  _Tile(
    label: 'Resolved',
    detail: 'money is out',
    icon: Icons.check_circle_outline_rounded,
    color: Colors.blueGrey,
    count: (summary) => summary.resolved,
    status: EmergencyAdvanceStatus.resolved,
  ),
];

/// The list's KPI tiles, in a bottom sheet: counts across the current company /
/// employee / pay period / route / search filters (status and next step are not
/// counted against, so a tile's number doesn't change when it is applied).
///
/// Tapping a tile narrows the list to it and closes the sheet; tapping the one
/// already applied clears it.
class EmergencyAdvanceSummaryModal extends StatefulWidget {
  const EmergencyAdvanceSummaryModal({super.key});

  @override
  State<EmergencyAdvanceSummaryModal> createState() =>
      _EmergencyAdvanceSummaryModalState();
}

class _EmergencyAdvanceSummaryModalState
    extends State<EmergencyAdvanceSummaryModal> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<EmergencyAdvancePayoutsProvider>().fetchSummary();
    });
  }

  bool _isActive(_Tile tile, EmergencyAdvancePayoutsProvider provider) =>
      (tile.status != null && tile.status == provider.selectedStatus) ||
      (tile.nextAction != null &&
          tile.nextAction == provider.selectedNextAction);

  void _apply(_Tile tile, EmergencyAdvancePayoutsProvider provider) {
    final clearing = _isActive(tile, provider);
    Navigator.pop(context);
    provider.applyKpiFilter(
      status: clearing ? null : tile.status,
      nextAction: clearing ? null : tile.nextAction,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<EmergencyAdvancePayoutsProvider>(
      builder: (context, provider, _) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: CustomScrollView(
              shrinkWrap: true,
              slivers: [
                ModalHeaderSliverAppBar(
                  icon: Icons.insights_rounded,
                  title: 'Emergency Request Summary',
                  onClose: () => Navigator.pop(context),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  sliver: SliverToBoxAdapter(child: _body(provider)),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _body(EmergencyAdvancePayoutsProvider provider) {
    final summary = provider.summary;
    // A re-fetch keeps the last counts on screen rather than blanking them.
    if (summary == null) {
      final status = provider.summaryStatus;
      if (status == DataUiStatus.error) {
        return SizedBox(
          height: 160,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 12,
              children: [
                Text(
                  provider.summaryError ?? 'Failed to load the summary',
                  textAlign: TextAlign.center,
                ),
                ElevatedButton(
                  onPressed: provider.fetchSummary,
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        );
      }
      return const SizedBox(
        height: 160,
        child: Center(child: CircularProgressIndicator.adaptive()),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        Text(
          '${summary.total} request${summary.total == 1 ? '' : 's'} in the '
          'current filters. Tap a tile to show only those.',
          style: Theme.of(context).textTheme.labelLarge,
        ),
        KpiGrid(
          baseRatio: 1.15,
          tiles: [
            for (final tile in _tiles)
              AnalyticsKpiTile(
                icon: tile.icon,
                label: tile.label,
                value: '${tile.count(summary)}',
                detail: tile.detail,
                color: tile.color,
                showBorder: true,
                isSelected: _isActive(tile, provider),
                onTap: () => _apply(tile, provider),
              ),
          ],
        ),
      ],
    );
  }
}
