import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:nexora/utils/color_resolver.dart';
import 'package:provider/provider.dart';

import '../../models/requisitionManagement/requisition_models.dart';
import '../../providers/requisitionManagementProviders/approved_requisition_list_provider.dart';
import '../../providers/requisitionManagementProviders/requisition_list_provider.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/color_utils.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';

final fmt = NumberFormat.currency(decimalDigits: 3, symbol: "৳");

enum RequisitionAnalyticsContext { list, approvedList }

// ── Helper: pull (status, error, statistics) from the right provider ──────────

(DataUiStatus, String?, RequisitionStatisticsModel?) _readAnalyticsData(
  BuildContext context,
  RequisitionAnalyticsContext analyticsContext, {
  bool watch = true,
}) {
  if (analyticsContext == RequisitionAnalyticsContext.list) {
    final p = watch
        ? context.watch<RequisitionListProvider>()
        : context.read<RequisitionListProvider>();
    return (p.listStatus, p.listError, p.statistics);
  } else {
    final p = watch
        ? context.watch<ApprovedRequisitionListProvider>()
        : context.read<ApprovedRequisitionListProvider>();
    return (p.listStatus, p.listError, p.statistics);
  }
}

// ── Filter Row ────────────────────────────────────────────────────────────────

class FilterRow extends StatelessWidget {
  final RequisitionAnalyticsContext analyticsContext;

  const FilterRow({super.key, required this.analyticsContext});

  @override
  Widget build(BuildContext context) {
    final chips = <Widget>[];

    if (analyticsContext == RequisitionAnalyticsContext.list) {
      final provider = context.watch<RequisitionListProvider>();

      if (provider.selectedProjectCode != null) {
        chips.add(InputChip(
          visualDensity: VisualDensity.compact,
          label: Text('Project: ${provider.selectedProjectCode}  | '),
          deleteIcon: const Icon(Icons.close_rounded),
          deleteIconBoxConstraints: const BoxConstraints(maxWidth: 16),
          onDeleted: () => provider.selectProject(null),
        ));
      }
      if (provider.selectedStatus != null) {
        chips.add(InputChip(
          visualDensity: VisualDensity.compact,
          label: Text('Status: ${provider.statusMap[provider.selectedStatus]}  | '),
          deleteIcon: const Icon(Icons.close_rounded),
          deleteIconBoxConstraints: const BoxConstraints(maxWidth: 16),
          onDeleted: () => provider.selectStatus(null),
        ));
      }
      if (provider.selectedPriority != null) {
        chips.add(InputChip(
          visualDensity: VisualDensity.compact,
          label: Text('Priority: ${provider.priorityMap[provider.selectedPriority]}  | '),
          deleteIcon: const Icon(Icons.close_rounded),
          deleteIconBoxConstraints: const BoxConstraints(maxWidth: 16),
          onDeleted: () => provider.selectPriority(null),
        ));
      }
    } else {
      final provider = context.watch<ApprovedRequisitionListProvider>();

      if (provider.selectedProjectCode != null) {
        chips.add(InputChip(
          visualDensity: VisualDensity.compact,
          label: Text('Project: ${provider.selectedProjectCode}  | '),
          deleteIcon: const Icon(Icons.close_rounded),
          deleteIconBoxConstraints: const BoxConstraints(maxWidth: 16),
          onDeleted: () => provider.selectProject(null),
        ));
      }
      if (provider.selectedPriority != null) {
        chips.add(InputChip(
          visualDensity: VisualDensity.compact,
          label: Text('Priority: ${provider.priorityMap[provider.selectedPriority]}  | '),
          deleteIcon: const Icon(Icons.close_rounded),
          deleteIconBoxConstraints: const BoxConstraints(maxWidth: 16),
          onDeleted: () => provider.selectPriority(null),
        ));
      }
      if (provider.selectedRaisedForPo != null) {
        final label = provider.selectedRaisedForPo! ? 'PO: Raised' : 'PO: Pending';
        chips.add(InputChip(
          visualDensity: VisualDensity.compact,
          label: Text('$label  | '),
          deleteIcon: const Icon(Icons.close_rounded),
          deleteIconBoxConstraints: const BoxConstraints(maxWidth: 16),
          onDeleted: () => provider.selectRaisedForPo(null),
        ));
      }
    }

    if (chips.isEmpty) return const SizedBox.shrink();

    return Hero(
      tag: 'filter-row',
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        margin: const EdgeInsets.only(left: 12, right: 12, bottom: 4),
        child: Wrap(spacing: 8, children: chips),
      ),
    );
  }
}

// ── Modal ─────────────────────────────────────────────────────────────────────

class RequisitionAnalyticsModal extends StatefulWidget {
  final RequisitionAnalyticsContext analyticsContext;

  const RequisitionAnalyticsModal({
    super.key,
    this.analyticsContext = RequisitionAnalyticsContext.list,
  });

  @override
  State<RequisitionAnalyticsModal> createState() => _RequisitionAnalyticsModalState();
}

class _RequisitionAnalyticsModalState extends State<RequisitionAnalyticsModal> {
  final HeroController _heroController = HeroController();
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

  Widget _buildBody(
    BuildContext context,
    DataUiStatus status,
    String? error,
    RequisitionStatisticsModel? stats,
  ) {
    if (status == DataUiStatus.loading) {
      return const GenericSkeletonLoader(itemCount: 4, itemHeight: 80);
    }
    if (status == DataUiStatus.error) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(error ?? 'Failed to load analytics', textAlign: TextAlign.center),
        ),
      );
    }
    if (stats == null) {
      return const Center(child: Text('No analytics data available'));
    }

    final isApproved = widget.analyticsContext == RequisitionAnalyticsContext.approvedList;

    return CustomScrollView(
      slivers: [
        SliverList.list(
          children: [
            AnalyticsSummaryListHeroCard(
              stat: CategorizedStat(key: 'total-requisitions', statistics: stats),
              navigatorKey: _navigatorKey,
              analyticsContext: widget.analyticsContext,
            ),
            if (isApproved)
              AnalyticsSummaryListHeroCard(
                stat: CategorizedStat(key: 'po-fulfillment', statistics: stats),
                navigatorKey: _navigatorKey,
                analyticsContext: widget.analyticsContext,
              )
            else
              AnalyticsSummaryListHeroCard(
                stat: CategorizedStat(key: 'total-value', statistics: stats),
                navigatorKey: _navigatorKey,
                analyticsContext: widget.analyticsContext,
              ),
            AnalyticsSummaryListHeroCard(
              stat: CategorizedStat(key: 'overdue-deliveries', statistics: stats),
              navigatorKey: _navigatorKey,
              analyticsContext: widget.analyticsContext,
            ),
            AnalyticsSummaryListHeroCard(
              stat: CategorizedStat(key: 'priority-scale', statistics: stats),
              navigatorKey: _navigatorKey,
              analyticsContext: widget.analyticsContext,
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ClipPath(
      clipper: ShapeBorderClipper(shape: Theme.of(context).bottomSheetTheme.shape!),
      child: Navigator(
        key: _navigatorKey,
        observers: [_heroController],
        onGenerateRoute: (settings) => MaterialPageRoute(
          builder: (ctx) {
            final (status, error, stats) = _readAnalyticsData(ctx, widget.analyticsContext);
            return Scaffold(
              appBar: AppBar(
                title: Text(
                  'Requisition Analytics Summary',
                  style: Theme.of(ctx).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                ),
                actions: [
                  IconButton(
                    tooltip: 'Close Analytics',
                    onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              body: SafeArea(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FilterRow(analyticsContext: widget.analyticsContext),
                    Expanded(child: _buildBody(ctx, status, error, stats)),
                  ],
                ),
              ),
            );
          },
          settings: settings,
        ),
      ),
    );
  }
}

// ── Summary list card (tappable, navigates to detail) ─────────────────────────

class AnalyticsSummaryListHeroCard extends StatelessWidget {
  final CategorizedStat stat;
  final GlobalKey<NavigatorState> navigatorKey;
  final RequisitionAnalyticsContext analyticsContext;

  const AnalyticsSummaryListHeroCard({
    super.key,
    required this.stat,
    required this.navigatorKey,
    required this.analyticsContext,
  });

  @override
  Widget build(BuildContext context) {
    return Hero(
      tag: stat.key,
      child: Card(
        shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.only(left: 12, right: 12, bottom: 8),
        child: InkWell(
          customBorder: Theme.of(context).cardTheme.shape,
          onTap: () {
            navigatorKey.currentState?.push(
              MaterialPageRoute(
                builder: (context) => AnalyticsDetailPage(
                  stat: stat,
                  analyticsContext: analyticsContext,
                ),
              ),
            );
          },
          child: ClipPath(
            clipper: ShapeBorderClipper(shape: Theme.of(context).cardTheme.shape!),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                border: Border(left: BorderSide(color: ColorResolver.requisitionStatsColor(stat.key), width: 4)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: SummaryCardHeader(
                      heroTag: stat.key,
                      title: stat.title,
                      value: stat.value,
                      subtitle: stat.subtitle,
                    ),
                  ),
                  const Icon(Icons.arrow_forward_ios_rounded),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Summary detail card (hero target, shown on detail page) ───────────────────

class AnalyticsSummaryDetailHeroCard extends StatelessWidget {
  final CategorizedStat stat;
  final RequisitionAnalyticsContext analyticsContext;

  const AnalyticsSummaryDetailHeroCard({
    super.key,
    required this.stat,
    required this.analyticsContext,
  });

  @override
  Widget build(BuildContext context) {
    return Hero(
      tag: stat.key,
      child: Card(
        shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.only(left: 12, right: 12, bottom: 8),
        child: ClipPath(
          clipper: ShapeBorderClipper(shape: Theme.of(context).cardTheme.shape!),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              border: Border(left: BorderSide(color: ColorResolver.requisitionStatsColor(stat.key), width: 4)),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final showDetail = constraints.maxHeight > 150;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SummaryCardHeader(
                      heroTag: stat.key,
                      title: stat.title,
                      value: stat.value,
                      subtitle: stat.subtitle,
                    ),
                    if (showDetail) ...[
                      const Divider(height: 16),
                      Expanded(
                        child: AnalyticsDetailListSection(
                          statistics: stat.statistics!,
                          heroTag: stat.key,
                          analyticsContext: analyticsContext,
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

// ── Card header ───────────────────────────────────────────────────────────────

class SummaryCardHeader extends StatelessWidget {
  final String heroTag;
  final String title;
  final String value;
  final String subtitle;

  const SummaryCardHeader({
    super.key,
    required this.heroTag,
    required this.title,
    required this.value,
    required this.subtitle,
  });

  IconData resolveAnalyticIcon(String key) {
    return switch (key) {
      'total-requisitions' => Icons.receipt_long_rounded,
      'po-fulfillment' => Icons.shopping_cart_outlined,
      'total-value' => Icons.money,
      'overdue-deliveries' => Icons.access_alarm_rounded,
      'priority-scale' => Icons.priority_high_rounded,
      _ => Icons.receipt_long_rounded,
    };
  }

  Widget headerLeading() {
    return AspectRatio(
      aspectRatio: 1,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: ShapeDecoration(
          color: ColorResolver.requisitionStatsColor(heroTag).withAlpha(40),
          shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: Icon(resolveAnalyticIcon(heroTag), color: ColorResolver.requisitionStatsColor(heroTag)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      spacing: 12,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 60),
          child: headerLeading(),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, style: Theme.of(context).textTheme.bodySmall),
              Text(
                value,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
              Text(subtitle, style: Theme.of(context).textTheme.labelLarge),
            ],
          ),
        ),
      ],
    );
  }
}

// ── Detail page ───────────────────────────────────────────────────────────────

class AnalyticsDetailPage extends StatelessWidget {
  final CategorizedStat stat;
  final RequisitionAnalyticsContext analyticsContext;

  const AnalyticsDetailPage({super.key, required this.stat, required this.analyticsContext});

  @override
  Widget build(BuildContext context) {
    final (status, error, stats) = _readAnalyticsData(context, analyticsContext);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Requisition Analytics Summary',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        titleSpacing: 0,
        actions: [
          IconButton(
            tooltip: 'Close Analytics',
            onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FilterRow(analyticsContext: analyticsContext),
            Expanded(
              child: status == DataUiStatus.loading
                  ? const SkeletonLoaderCard(height: 80)
                  : status == DataUiStatus.error
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(error ?? 'Failed to load analytics', textAlign: TextAlign.center),
                          ),
                        )
                      : stats == null
                          ? const Center(child: Text('No analytics data available'))
                          : AnalyticsSummaryDetailHeroCard(
                              stat: CategorizedStat(key: stat.key, statistics: stats),
                              analyticsContext: analyticsContext,
                            ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Detail list section (inside expanded card) ────────────────────────────────

class AnalyticsDetailListSection extends StatelessWidget {
  final String heroTag;
  final RequisitionStatisticsModel statistics;
  final RequisitionAnalyticsContext analyticsContext;

  const AnalyticsDetailListSection({
    super.key,
    required this.statistics,
    required this.heroTag,
    required this.analyticsContext,
  });

  Widget _listHeader(BuildContext context, IconData icon, String title, String chipLabel, MaterialColor color) {
    return Row(
      spacing: 4,
      children: [
        Icon(icon, color: color),
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.bodySmall),
        ),
        if (chipLabel.isNotEmpty)
          SolidColorChip(
            label: chipLabel,
            color: color,
            labelStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
      ],
    );
  }

  Widget _listSectionTitle(BuildContext context) {
    return switch (heroTag) {
      'total-requisitions' => _listHeader(
          context, Icons.rule_folder_outlined, 'Project Allocation',
          '${statistics.projectBreakdowns.length} Projects',
          AppTheme.primaryColor.toMaterialColor),
      'po-fulfillment' => _listHeader(
          context, Icons.shopping_cart_outlined, 'PO Fulfillment Breakdown', '',
          AppTheme.secondaryColor.toMaterialColor),
      'total-value' => _listHeader(
          context, Icons.money, 'Status Distribution', 'Status Breakdown', Colors.green),
      'overdue-deliveries' => _listHeader(
          context, Icons.access_alarm_rounded, 'Overdue Project Breakdown',
          '${statistics.overdueStats.projectBreakdowns.length} Affected',
          AppTheme.dangerColor.toMaterialColor),
      'priority-scale' => _listHeader(
          context, Icons.priority_high_rounded, 'Priority Distribution', 'Urgency Breakdown',
          Colors.orange),
      _ => _listHeader(
          context, Icons.receipt_long_rounded, 'Project Allocation',
          '${statistics.projectBreakdowns.length} Projects',
          AppTheme.primaryColor.toMaterialColor),
    };
  }

  Widget _projectBreakdownHeader(BuildContext context, ProjectBreakdownModel item) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          item.projectName,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        Text(item.projectCode, style: Theme.of(context).textTheme.labelLarge),
      ],
    );
  }

  Widget _statusPriorityHeader(BuildContext context, String label, int count) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Wrap(
        spacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SolidColorChip(
            label: label,
            labelStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
            color: heroTag == 'total-value'
                ? ColorResolver.requisitionStatusColor(label)
                : ColorResolver.requisitionPriorityColor(label),
          ),
          Text('($count)', style: Theme.of(context).textTheme.labelLarge),
        ],
      ),
    );
  }

  Widget _poFulfillmentHeader(BuildContext context, bool isRaised, int count) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Wrap(
        spacing: 12,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SolidColorChip(
            label: isRaised ? 'PO RAISED' : 'PENDING PO',
            labelStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
            color: isRaised ? Colors.green : Colors.orange,
          ),
          Text('($count reqs)', style: Theme.of(context).textTheme.labelLarge),
        ],
      ),
    );
  }

  void _selectProject(BuildContext context, String code) {
    if (analyticsContext == RequisitionAnalyticsContext.list) {
      context.read<RequisitionListProvider>().selectProject(code);
    } else {
      context.read<ApprovedRequisitionListProvider>().selectProject(code);
    }
  }

  void _selectPriority(BuildContext context, String key) {
    if (analyticsContext == RequisitionAnalyticsContext.list) {
      context.read<RequisitionListProvider>().selectPriority(key);
    } else {
      context.read<ApprovedRequisitionListProvider>().selectPriority(key);
    }
  }

  /// What the category says when there is nothing to break down.
  (IconData, String)? get _emptyState {
    final po = statistics.poStats;
    return switch (heroTag) {
      'total-requisitions' when statistics.projectBreakdowns.isEmpty => (
          Icons.rule_folder_outlined,
          'No requisitions to break down by project.',
        ),
      'po-fulfillment'
          when po.raisedForPo.count + po.notRaisedForPo.count == 0 =>
        (
          Icons.shopping_cart_outlined,
          'No approved requisitions to raise for purchase yet.',
        ),
      'total-value'
          when statistics.statusBreakdown.every((s) => s.count == 0) =>
        (Icons.money_off_rounded, 'No requisition value to break down yet.'),
      'overdue-deliveries'
          when statistics.overdueStats.projectBreakdowns.isEmpty =>
        (Icons.task_alt_rounded, 'Nothing is overdue.'),
      'priority-scale'
          when statistics.priorityBreakdown.every((p) => p.count == 0) =>
        (Icons.low_priority_rounded, 'No requisitions to rank by priority.'),
      _ => null,
    };
  }

  Widget _empty(BuildContext context, IconData icon, String text) => Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              Icon(icon, size: 36, color: Theme.of(context).colorScheme.outline),
              Text(
                text,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final empty = _emptyState;
    final int itemCount;
    if (heroTag == 'total-requisitions') {
      itemCount = statistics.projectBreakdowns.length;
    } else if (heroTag == 'po-fulfillment') {
      itemCount = 2;
    } else if (heroTag == 'overdue-deliveries') {
      itemCount = statistics.overdueStats.projectBreakdowns.length;
    } else if (heroTag == 'priority-scale') {
      itemCount = statistics.priorityBreakdown.length;
    } else {
      itemCount = statistics.statusBreakdown.length;
    }

    return Column(
      children: [
        _listSectionTitle(context),
        const SizedBox(height: 24),
        Expanded(
          child: empty != null
              ? _empty(context, empty.$1, empty.$2)
              : ListView.separated(
            itemCount: itemCount,
            separatorBuilder: (context, index) => const Divider(height: 16),
            itemBuilder: (context, index) {
              return switch (heroTag) {
                'total-requisitions' => InkWell(
                  onTap: () => _selectProject(context, statistics.projectBreakdowns[index].projectCode),
                  child: AnalyticsDetailListItem(
                    header: _projectBreakdownHeader(context, statistics.projectBreakdowns[index]),
                    numberFormat: fmt,
                    amount: statistics.projectBreakdowns[index].totalAmount,
                    ratio: statistics.projectBreakdowns[index].totalAmount / statistics.totalAmount,
                    color: AppTheme.primaryColor.toMaterialColor,
                  ),
                ),
                'po-fulfillment' => InkWell(
                  onTap: () {
                    if (analyticsContext == RequisitionAnalyticsContext.approvedList) {
                      context.read<ApprovedRequisitionListProvider>().selectRaisedForPo(index == 0 ? true : false);
                    }
                  },
                  child: AnalyticsDetailListItem(
                    header: _poFulfillmentHeader(
                      context,
                      index == 0,
                      index == 0
                          ? statistics.poStats.raisedForPo.count
                          : statistics.poStats.notRaisedForPo.count,
                    ),
                    numberFormat: fmt,
                    amount: index == 0
                        ? statistics.poStats.raisedForPo.totalAmount
                        : statistics.poStats.notRaisedForPo.totalAmount,
                    ratio: (index == 0
                            ? statistics.poStats.raisedForPo.totalAmount
                            : statistics.poStats.notRaisedForPo.totalAmount) /
                        statistics.totalAmount,
                    color: index == 0 ? Colors.green : Colors.orange,
                  ),
                ),
                'overdue-deliveries' => InkWell(
                  onTap: () => _selectProject(context, statistics.overdueStats.projectBreakdowns[index].projectCode),
                  child: AnalyticsDetailListItem(
                    header: _projectBreakdownHeader(context, statistics.overdueStats.projectBreakdowns[index]),
                    numberFormat: fmt,
                    amount: statistics.overdueStats.projectBreakdowns[index].totalAmount,
                    ratio: statistics.overdueStats.projectBreakdowns[index].totalAmount /
                        statistics.overdueStats.totalAmount,
                    color: AppTheme.dangerColor.toMaterialColor,
                  ),
                ),
                'priority-scale' => InkWell(
                  onTap: () => _selectPriority(context, statistics.priorityBreakdown[index].key),
                  child: AnalyticsDetailListItem(
                    header: _statusPriorityHeader(
                      context,
                      statistics.priorityBreakdown[index].label,
                      statistics.priorityBreakdown[index].count,
                    ),
                    numberFormat: fmt,
                    amount: statistics.priorityBreakdown[index].totalAmount,
                    ratio: statistics.priorityBreakdown[index].count / statistics.totalCount,
                    color: ColorResolver.requisitionPriorityColor(statistics.priorityBreakdown[index].label),
                  ),
                ),
                _ => InkWell(
                  onTap: () => context.read<RequisitionListProvider>().selectStatus(statistics.statusBreakdown[index].key),
                  child: AnalyticsDetailListItem(
                    header: _statusPriorityHeader(
                      context,
                      statistics.statusBreakdown[index].label,
                      statistics.statusBreakdown[index].count,
                    ),
                    numberFormat: fmt,
                    amount: statistics.statusBreakdown[index].totalAmount,
                    ratio: statistics.statusBreakdown[index].count / statistics.totalCount,
                    color: ColorResolver.requisitionStatusColor(statistics.statusBreakdown[index].label),
                  ),
                ),
              };
            },
          ),
        ),
      ],
    );
  }
}

// ── Detail list item ──────────────────────────────────────────────────────────

class AnalyticsDetailListItem extends StatelessWidget {
  final Widget header;
  final NumberFormat numberFormat;
  final double amount;
  final double ratio;
  final Color color;

  const AnalyticsDetailListItem({
    super.key,
    required this.header,
    required this.numberFormat,
    required this.amount,
    required this.ratio,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              Expanded(child: header),
              Text(
                numberFormat.format(amount),
                style: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          Row(
            spacing: 12,
            children: [
              Expanded(
                child: LinearProgressIndicator(
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(16),
                  value: ratio.isNaN ? 0 : ratio,
                  backgroundColor: Colors.grey.withAlpha(120),
                  color: color,
                ),
              ),
              Text(
                '${(ratio * 100).isNaN ? 0 : (ratio * 100).toStringAsFixed(0)}%',
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Categorized stat model ────────────────────────────────────────────────────

class CategorizedStat {
  final String key;
  final RequisitionStatisticsModel? statistics;

  const CategorizedStat({required this.key, required this.statistics});

  String get title => switch (key) {
    'total-requisitions' => 'Total Requisitions',
    'po-fulfillment' => 'PO Fulfillment',
    'total-value' => 'Total Value',
    'overdue-deliveries' => 'Overdue Deliveries',
    'priority-scale' => 'Priority Scale',
    _ => 'Total Requisitions',
  };

  String get subtitle => switch (key) {
    'total-requisitions' => 'All matching requisitions',
    'po-fulfillment' =>
      '${statistics?.poStats.raisedForPo.count ?? 0} of ${statistics?.totalCount ?? 0} raised for PO',
    'total-value' => 'Cumulative requested funds',
    'overdue-deliveries' =>
      'Requires attention · ${fmt.format(statistics?.overdueStats.totalAmount ?? 0)}',
    'priority-scale' => 'Distribution of active requisitions',
    _ => 'All matching requisitions',
  };

  IconData get icon => switch (key) {
    'total-requisitions' => Icons.receipt_long_rounded,
    'po-fulfillment' => Icons.shopping_cart_outlined,
    'total-value' => Icons.money,
    'overdue-deliveries' => Icons.access_alarm_rounded,
    'priority-scale' => Icons.priority_high_rounded,
    _ => Icons.receipt_long_rounded,
  };

  Color get color => ColorResolver.requisitionStatsColor(key);

  String get value {
    final poRatio =
        (statistics?.poStats.raisedForPo.count ?? 0) / (statistics?.totalCount ?? 0);
    return switch (key) {
      'total-requisitions' => (statistics?.totalCount ?? 0).toString(),
      'po-fulfillment' =>
        '${(poRatio * 100).isNaN ? 0 : (poRatio * 100).toStringAsFixed(0)}%',
      'total-value' => fmt.format(statistics?.totalAmount ?? 0),
      'overdue-deliveries' => (statistics?.overdueStats.count ?? 0).toString(),
      'priority-scale' => '${statistics?.priorityBreakdown.length ?? 0} Tiers',
      _ => (statistics?.totalCount ?? 0).toString(),
    };
  }
}
