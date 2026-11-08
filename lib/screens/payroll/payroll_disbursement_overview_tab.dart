import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/general/kpi_grid.dart';
import 'package:provider/provider.dart';

import '../../models/payroll/payroll_disbursement_models.dart';
import '../../providers/payrollProviders/payroll_disbursement_details_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/modal_header_sliver_app_bar.dart';
import '../attendance/widgets/analytics_kpi_tile.dart';
import 'utils/payroll_disbursement_utils.dart';
import 'utils/payroll_disbursement_widgets.dart';

/// The run's position at a glance — everything the web page shows above its
/// tabs: which run and period, whether it can be paid, how much is paid, ready
/// and held, and how far the money has got. The "Ready to Pay" and "On Hold"
/// tiles jump to the tab that lists them.
class PayrollDisbursementOverviewTab extends StatelessWidget {
  /// Opens the tab at the given index.
  final ValueChanged<int> onOpenTab;
  final int toPayTabIndex;
  final int holdTabIndex;

  const PayrollDisbursementOverviewTab({
    super.key,
    required this.onOpenTab,
    required this.toPayTabIndex,
    required this.holdTabIndex,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PayrollDisbursementDetailsProvider>();
    final run = provider.run;
    if (run == null) return const SizedBox.shrink();

    final readiness = provider.erpReadiness;
    final payable = provider.counts[PayrollRecordState.payable];

    return RefreshIndicator(
      onRefresh: provider.refreshAfterChange,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          if (readiness?.blocksPayment == true) ...[
            PayrollNote(
              icon: Icons.warning_amber_rounded,
              color: AppTheme.dangerColor,
              text:
                  'This company cannot be paid from payroll yet. '
                  '${readiness!.blockers.join(' ')}',
            ),
            const SizedBox(height: 12),
          ],
          if (!run.canDisburse) ...[
            PayrollNote(
              icon: Icons.info_outline_rounded,
              text:
                  'This run is ${run.statusDisplay}. Only an approved run can '
                  'be paid; its history is shown in the tabs.',
            ),
            const SizedBox(height: 12),
          ],
          _runCard(context, run),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              const gap = 10.0;
              final width = (constraints.maxWidth - gap) / 2;
              final tiles = <Widget>[
                AnalyticsKpiTile(
                  icon: Icons.account_balance_wallet_outlined,
                  label: 'Net Payroll',
                  value: payrollMoney(run.netTotal),
                  detail: '${run.recordCount} employees',
                  color: AppTheme.primaryColor,
                  showBorder: true,
                ),
                AnalyticsKpiTile(
                  icon: Icons.check_circle_outline_rounded,
                  label: 'Paid',
                  value: payrollMoney(run.paidTotal),
                  detail:
                      '${run.paidCount} in full · ${run.partialCount} in part',
                  color: Colors.green,
                  showBorder: true,
                ),
                AnalyticsKpiTile(
                  icon: Icons.payments_outlined,
                  label: 'Ready to Pay',
                  value: payrollMoney(run.readyAmount),
                  detail: '${payable ?? '—'} salaries',
                  color: Colors.blue,
                  showBorder: true,
                  onTap: () => onOpenTab(toPayTabIndex),
                ),
                AnalyticsKpiTile(
                  icon: Icons.front_hand_outlined,
                  label: 'On Hold',
                  value: payrollMoney(run.heldAmount),
                  detail: '${run.heldCount} salary hold(s)',
                  color: AppTheme.dangerColor,
                  showBorder: true,
                  onTap: () => onOpenTab(holdTabIndex),
                ),
              ];
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final tile in tiles) SizedBox(width: width, child: tile),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          Card(
            margin: EdgeInsets.zero,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: PayrollProgressSummary(
                compact: false,
                netTotal: run.netTotal,
                paidTotal: run.paidTotal,
                heldAmount: run.heldAmount,
                partialCount: run.partialCount,
                heldCount: run.heldCount,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _runCard(BuildContext context, PayrollDisbursementRun run) {
    final labelStyle = Theme.of(context).textTheme.labelLarge;
    final period = run.payPeriodStart != null && run.payPeriodEnd != null
        ? '${run.payPeriodName} '
              '(${payrollDate(run.payPeriodStart)} – ${payrollDate(run.payPeriodEnd)})'
        : run.payPeriodName;

    return InfoCardDetailed(
      icon: Icons.account_balance_wallet_outlined,
      color: AppTheme.primaryColor,
      title: 'Payroll Run',
      rows: [
        InfoRow(
          icon: Icons.badge_outlined,
          iconColor: AppTheme.primaryColor,
          label: 'Run',
          value: run.runName,
        ),
        InfoRow(
          icon: Icons.event_note_outlined,
          iconColor: AppTheme.primaryColor,
          label: 'Pay Period',
          value: period,
        ),
        InfoRow(
          icon: Icons.verified_outlined,
          iconColor: AppTheme.primaryColor,
          label: 'Status',
          valueWidget: Align(
            alignment: Alignment.centerRight,
            child: SolidColorChip(
              label: run.statusDisplay.isEmpty ? run.status : run.statusDisplay,
              color: payrollRunStatusColor(run.status),
              labelStyle: labelStyle?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        InfoRow(
          icon: Icons.apartment_rounded,
          iconColor: AppTheme.primaryColor,
          label: 'Company',
          value: run.companyName,
        ),
        if (run.locations.isNotEmpty)
          InfoRow(
            icon: Icons.place_outlined,
            iconColor: AppTheme.primaryColor,
            label: 'Locations',
            valueWidget: Align(
              alignment: Alignment.centerRight,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 200
                ),
                child: TextButton(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.all(10),
                    backgroundColor: AppTheme.primaryColor.withAlpha(20),
                    foregroundColor: Colors.blue
                  ),
                  onPressed: run.locations.length > 1
                      ? () => _openLocations(context, run.locations)
                      : null,
                    child: Text(
                      run.locations.length == 1
                          ? run.locations.first.name
                          : '${run.locations.first.name} ...+${run.locations.length - 1}',
                      textAlign: TextAlign.end,
                    ),
                ),
              ),
            ),
          ),
        if (run.approvedAt != null)
          InfoRow(
            icon: Icons.event_available_outlined,
            iconColor: AppTheme.primaryColor,
            label: 'Approved',
            value: payrollDate(run.approvedAt),
          ),
      ],
    );
  }

  void _openLocations(
    BuildContext context,
    List<PayrollDisbursementLocation> locations,
  ) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => _RunLocationsSheet(locations: locations),
    );
  }
}

/// A run over twenty sites printed every name into the page; the chip keeps it
/// to one line and the full list, searchable once it is long, is a tap away.
class _RunLocationsSheet extends StatefulWidget {
  final List<PayrollDisbursementLocation> locations;

  const _RunLocationsSheet({required this.locations});

  @override
  State<_RunLocationsSheet> createState() => _RunLocationsSheetState();
}

class _RunLocationsSheetState extends State<_RunLocationsSheet> {
  static const _searchFrom = 8;
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final needle = _search.text.trim().toLowerCase();
    final shown = [
      for (final l in widget.locations)
        if (needle.isEmpty || l.name.toLowerCase().contains(needle)) l,
    ];

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.of(context).viewInsets.bottom + 8,
        ),
        child: CustomScrollView(
          shrinkWrap: true,
          slivers: [
            ModalHeaderSliverAppBar(
              icon: Icons.place_outlined,
              title: '${widget.locations.length} locations',
              onClose: () => Navigator.pop(context),
            ),
            if (widget.locations.length >= _searchFrom)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: CustomTextFormField(
                    controller: _search,
                    hint: 'Find a location',
                    isDense: true,
                    prefixIcon: const Icon(Icons.search_rounded),
                    onChanged: (_) => setState(() {}),
                    maxLines: 1,
                  ),
                ),
              ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              sliver: shown.isEmpty
                  ? SliverToBoxAdapter(
                      child: Text(
                        'No match.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    )
                  : SliverList.separated(
                      itemCount: shown.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Text(shown[index].name),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
