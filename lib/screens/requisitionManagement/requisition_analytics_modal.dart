import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:nexora/utils/color_resolver.dart';
import 'package:provider/provider.dart';

import '../../models/requisitionManagement/requisition_list_models.dart';
import '../../providers/requisitionManagementProviders/requisition_list_provider.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/color_utils.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';

final fmt = NumberFormat.currency(decimalDigits: 3, symbol: "৳");

class FilterRow extends StatelessWidget {
  const FilterRow({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RequisitionListProvider>();
    return Hero(
      tag: 'filter-row',
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        margin: const EdgeInsets.only(left: 12, right: 12, bottom: 4),
        child: Wrap(
          spacing: 8,
          children: [
            if (provider.selectedProjectCode != null)...[
              InputChip(
                visualDensity: VisualDensity.compact,
                label: Text('Project: ${provider.selectedProjectCode}  | '),
                deleteIcon: const Icon(Icons.close_rounded),
                deleteIconBoxConstraints: const BoxConstraints(maxWidth: 16),
                onDeleted: () {
                  provider.selectProject(null);
                },
              ),
            ],

            if (provider.selectedStatus != null)...[
              InputChip(
                visualDensity: VisualDensity.compact,
                label: Text('Status: ${provider.statusMap[provider.selectedStatus]}  | '),
                deleteIcon: const Icon(Icons.close_rounded),
                deleteIconBoxConstraints: const BoxConstraints(maxWidth: 16),
                onDeleted: () {
                  provider.selectStatus(null);
                },
              ),
            ],

            if (provider.selectedPriority != null)...[
              InputChip(
                visualDensity: VisualDensity.compact,
                label: Text('Priority: ${provider.priorityMap[provider.selectedPriority]}  | '),
                deleteIcon: const Icon(Icons.close_rounded),
                deleteIconBoxConstraints: const BoxConstraints(maxWidth: 16),
                onDeleted: () {
                  provider.selectPriority(null);
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}


class RequisitionAnalyticsModal extends StatefulWidget {
  const RequisitionAnalyticsModal({super.key});

  @override
  State<RequisitionAnalyticsModal> createState() => _RequisitionAnalyticsModalState();
}

class _RequisitionAnalyticsModalState extends State<RequisitionAnalyticsModal> {
  final HeroController _heroController = HeroController();
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

  Widget _buildBody(BuildContext context, RequisitionListProvider provider) {

    if (provider.listStatus == DataUiStatus.loading) {
      return const GenericSkeletonLoader(itemCount: 4, itemHeight: 80);
    }

    if (provider.listStatus == DataUiStatus.error) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(provider.listError ?? 'Failed to load analytics', textAlign: TextAlign.center),
        ),
      );
    }

    final stats = provider.statistics;
    if (stats == null) {
      return const Center(child: Text('No analytics data available'));
    }

    return CustomScrollView(
      slivers: [
        SliverList.list(
          children: [

            AnalyticsSummaryListHeroCard(
              stat: CategorizedStat(key: 'total-requisitions', statistics: stats),
              navigatorKey: _navigatorKey,
            ),
            AnalyticsSummaryListHeroCard(
              stat: CategorizedStat(key: 'po-fulfillment', statistics: stats),
              navigatorKey: _navigatorKey,
            ),
            AnalyticsSummaryListHeroCard(
              stat: CategorizedStat(key: 'total-value', statistics: stats),
              navigatorKey: _navigatorKey,
            ),
            AnalyticsSummaryListHeroCard(
              stat: CategorizedStat(key: 'overdue-deliveries', statistics: stats),
              navigatorKey: _navigatorKey,
            ),
            AnalyticsSummaryListHeroCard(
              stat: CategorizedStat(key: 'priority-scale', statistics: stats),
              navigatorKey: _navigatorKey,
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
          builder: (ctx) => Consumer<RequisitionListProvider>(
            builder: (ctx, provider, _) => Scaffold(
              // backgroundColor: Colors.transparent,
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
              body: SafeArea(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const FilterRow(),
                  Expanded(child: _buildBody(ctx, provider)),
                ],
              )),
            ),
          ),
          settings: settings,
        ),
      ),
    );
  }
}

class AnalyticsSummaryListHeroCard extends StatelessWidget {
  final CategorizedStat stat;
  final GlobalKey<NavigatorState> navigatorKey;

  const AnalyticsSummaryListHeroCard({super.key, required this.stat, required this.navigatorKey});

  @override
  Widget build(BuildContext context) {
    return Hero(
      tag: stat.key,
      child: Card(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        margin: const EdgeInsets.only(left: 12, right: 12, bottom: 8),
        child: InkWell(
          customBorder: Theme.of(context).cardTheme.shape,
          onTap: () {
            navigatorKey.currentState?.push(
              MaterialPageRoute(
                builder: (context) => AnalyticsDetailPage(
                  stat: stat,
                )
              ),
            );
          },
          child: ClipPath(
            clipper: ShapeBorderClipper(shape: Theme.of(context).cardTheme.shape!),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  border: Border(left: BorderSide(color: ColorResolver.requisitionStatsColor(stat.key), width: 4))
              ),
              child: Row(
                children: [
                  Expanded(
                    child: SummaryCardHeader(heroTag: stat.key, title: stat.title, value: stat.value, subtitle: stat.subtitle),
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

class AnalyticsSummaryDetailHeroCard extends StatelessWidget {
  final CategorizedStat stat;

  const AnalyticsSummaryDetailHeroCard({super.key, required this.stat});

  @override
  Widget build(BuildContext context) {
    return Hero(
      tag: stat.key,
      child: Card(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        margin: const EdgeInsets.only(left: 12, right: 12, bottom: 8),
        child: ClipPath(
          clipper: ShapeBorderClipper(shape: Theme.of(context).cardTheme.shape!),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
                border: Border(left: BorderSide(color: ColorResolver.requisitionStatsColor(stat.key), width: 4))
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

class SummaryCardHeader extends StatelessWidget {
  final String heroTag;
  final String title;
  final String value;
  final String subtitle;

  const SummaryCardHeader({super.key, required this.heroTag, required this.title, required this.value, required this.subtitle});

  IconData resolveAnalyticIcon(String key) {
    return switch (key) {
      'total-requisitions' => Icons.receipt_long_rounded,
      'po-fulfillment' => Icons.shopping_cart_outlined,
      'total-value' => Icons.money,
      'overdue-deliveries' => Icons.access_alarm_rounded,
      'priority-scale' => Icons.priority_high_rounded,
      _ => Icons.receipt_long_rounded
    };
  }

  Widget headerLeading() {
    return AspectRatio(
      aspectRatio: 1,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: ShapeDecoration(
            color: ColorResolver.requisitionStatsColor(heroTag).withAlpha(40),
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(12),
            )
        ),
        child: Icon(resolveAnalyticIcon(heroTag), color: ColorResolver.requisitionStatsColor(heroTag),),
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
              Text(
                title,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              Text(
                value,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
              Text(
                subtitle,
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ],
          ),
        ),

      ],
    );
  }
}

class AnalyticsDetailPage extends StatelessWidget {
  final CategorizedStat stat;

  const AnalyticsDetailPage({super.key, required this.stat});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RequisitionListProvider>();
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
            const FilterRow(),

            Expanded(
              child: provider.listStatus == DataUiStatus.loading
              ? const SkeletonLoaderCard(height: 80)
              : provider.listStatus == DataUiStatus.error
              ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(provider.listError ?? 'Failed to load analytics', textAlign: TextAlign.center),
                )
              )
              : provider.statistics == null
              ? const Center(child: Text('No analytics data available'))
              : AnalyticsSummaryDetailHeroCard(
                stat: CategorizedStat(key: stat.key, statistics: provider.statistics!),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AnalyticsDetailListSection extends StatelessWidget {
  final String heroTag;
  final RequisitionStatisticsModel statistics;

  const AnalyticsDetailListSection({super.key, required this.statistics, required this.heroTag,});


  Widget listHeader(BuildContext context, IconData icon, String title, String chipLabel, MaterialColor color) {
    return Row(
      spacing: 4,
      children: [
        Icon(icon, color: color),
        Expanded(
          child: Text(
              title,
              style: Theme.of(context).textTheme.bodySmall
          ),
        ),
        if (chipLabel.isNotEmpty)...[
          SolidColorChip(
            label: chipLabel,
            color: color,
            labelStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          )
        ],

      ],
    );
  }

  Widget getListSectionTitleRow(BuildContext context, String key) {
    return switch (key) {
      'total-requisitions' =>
          listHeader(context, Icons.rule_folder_outlined, 'Project Allocation',
              "${statistics.projectBreakdowns.length} Projects",
              AppTheme.primaryColor.toMaterialColor),
      'po-fulfillment' =>
          listHeader(context, Icons.shopping_cart_outlined, 'PO Fulfillment Breakdown', "",
              AppTheme.secondaryColor.toMaterialColor),
      'total-value' =>
          listHeader(context, Icons.money, 'Status Distribution',
              'Status Breakdown',
              Colors.green),
      'overdue-deliveries' =>
          listHeader(context, Icons.access_alarm_rounded, 'Overdue Project Breakdown',
              "${statistics.overdueStats.projectBreakdowns.length} Affected",
              AppTheme.dangerColor.toMaterialColor),
      'priority-scale' =>
          listHeader(context, Icons.priority_high_rounded, 'Priority Distribution',
              'Urgency Breakdown',
              Colors.orange),
      _ => listHeader(context, Icons.receipt_long_rounded, 'Project Allocation',
          "${statistics.projectBreakdowns.length} Projects",
          AppTheme.primaryColor.toMaterialColor),
    };
  }

  Widget listHeaderForProjectBreakdown(BuildContext context, ProjectBreakdownModel projectBreakdown) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          projectBreakdown.projectName,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        Text(
          projectBreakdown.projectCode,
          style: Theme.of(context).textTheme.labelLarge,
        )
      ],
    );
  }

  Widget listHeaderForStatusPriorityBreakdown(BuildContext context, String label, int count) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        spacing: 12,
        children: [
          SolidColorChip(
              label: label,
              labelStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
              color: heroTag == 'total-value'
                  ? ColorResolver.requisitionStatusColor(label)
                  : ColorResolver.requisitionPriorityColor(label)
          ),
          Text(
            "($count)",
            style: Theme.of(context).textTheme.labelLarge,
          ),
        ],
      ),
    );
  }

  Widget listHeaderForPoFulfillment(BuildContext context, String label, int count) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        spacing: 12,
        children: [
          SolidColorChip(
              label: label,
              labelStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
              color: heroTag == 'total-value'
                  ? ColorResolver.requisitionStatusColor(label)
                  : ColorResolver.requisitionPriorityColor(label)
          ),
          Text(
            "($count reqs)",
            style: Theme.of(context).textTheme.labelLarge,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    int itemCount = 0;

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

    final provider = context.watch<RequisitionListProvider>();

    return Column(
      children: [
        getListSectionTitleRow(context, heroTag),

        const SizedBox(height: 24),

        Expanded(
          child: ListView.separated(
            itemCount: itemCount,
            separatorBuilder: (context, index) => const Divider(height: 16),
            itemBuilder: (context, index) {
              return switch (heroTag) {
                'total-requisitions' => InkWell(
                  onTap: () => provider.selectProject(statistics.projectBreakdowns[index].projectCode),
                  child: AnalyticsDetailListItem(
                    header: listHeaderForProjectBreakdown(context, statistics.projectBreakdowns[index]),
                    numberFormat: fmt,
                    amount: statistics.projectBreakdowns[index].totalAmount,
                    ratio: statistics.projectBreakdowns[index].totalAmount / statistics.totalAmount,
                    color: AppTheme.primaryColor.toMaterialColor,
                  ),
                ),
                'po-fulfillment' => InkWell(
                  onTap: () {},
                  child: AnalyticsDetailListItem(
                    header: listHeaderForPoFulfillment(context, index == 0 ? 'PO RAISED' : 'PENDING PO', index == 0 ? statistics.poStats.raisedForPo.count : statistics.poStats.notRaisedForPo.count),
                    numberFormat: fmt,
                    amount: index == 0 ? statistics.poStats.raisedForPo.totalAmount : statistics.poStats.notRaisedForPo.totalAmount,
                    ratio: (index == 0 ? statistics.poStats.raisedForPo.totalAmount : statistics.poStats.notRaisedForPo.totalAmount) / statistics.totalAmount,
                    color: AppTheme.secondaryColor.toMaterialColor,
                  ),
                ),
                'overdue-deliveries' => InkWell(
                  onTap: () => provider.selectProject(statistics.overdueStats.projectBreakdowns[index].projectCode),
                  child: AnalyticsDetailListItem(
                    header: listHeaderForProjectBreakdown(context, statistics.overdueStats.projectBreakdowns[index]),
                    numberFormat: fmt,
                    amount: statistics.overdueStats.projectBreakdowns[index].totalAmount,
                    ratio: statistics.overdueStats.projectBreakdowns[index].totalAmount / statistics.overdueStats.totalAmount,
                    color: AppTheme.dangerColor.toMaterialColor,
                  ),
                ),
                'priority-scale' => InkWell(
                  onTap: () => provider.selectPriority(statistics.priorityBreakdown[index].key),
                  child: AnalyticsDetailListItem(
                    header: listHeaderForStatusPriorityBreakdown(context, statistics.priorityBreakdown[index].label, statistics.priorityBreakdown[index].count),
                    numberFormat: fmt,
                    amount: statistics.priorityBreakdown[index].totalAmount,
                    ratio: statistics.priorityBreakdown[index].count / statistics.totalCount,
                    color: ColorResolver.requisitionPriorityColor(statistics.priorityBreakdown[index].label),
                  ),
                ),
                _ => InkWell(
                  onTap: () => provider.selectStatus(statistics.statusBreakdown[index].key),
                  child: AnalyticsDetailListItem(
                    header: listHeaderForStatusPriorityBreakdown(context, statistics.statusBreakdown[index].label, statistics.statusBreakdown[index].count),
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

class AnalyticsDetailListItem extends StatelessWidget {
  final Widget header;
  final NumberFormat numberFormat;
  final double amount;
  final double ratio;
  final Color color;

  const AnalyticsDetailListItem({super.key, required this.header, required this.numberFormat, required this.amount, required this.ratio, required this.color});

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
    _ => 'Total Requisitions'
  };

  String get subtitle => switch (key) {
    'total-requisitions' => 'All matching requisitions',
    'po-fulfillment' => '${statistics?.poStats.raisedForPo.count ?? 0} of ${statistics?.totalCount ?? 0} raised for PO',
    'total-value' => 'Cumulative requested funds',
    'overdue-deliveries' => 'Requires attention · ${fmt.format(statistics?.overdueStats.totalAmount ?? 0)}',
    'priority-scale' => 'Distribution of active requisitions',
    _ => 'All matching requisitions'
  };

  IconData get icon => switch (key) {
    'total-requisitions' => Icons.receipt_long_rounded,
    'po-fulfillment' => Icons.shopping_cart_outlined,
    'total-value' => Icons.money,
    'overdue-deliveries' => Icons.access_alarm_rounded,
    'priority-scale' => Icons.priority_high_rounded,
    _ => Icons.receipt_long_rounded
  };

  Color get color => ColorResolver.requisitionStatsColor(key);



  String get value {
    final poRatio = (statistics?.poStats.raisedForPo.count ?? 0)/(statistics?.totalCount ?? 0);
    return switch (key) {
    'total-requisitions' => (statistics?.totalCount ?? 0).toString(),
    'po-fulfillment' => '${(poRatio * 100).isNaN ? 0 : (poRatio * 100).toStringAsFixed(0)}%',
    'total-value' => fmt.format(statistics?.totalAmount ?? 0),
    'overdue-deliveries' => (statistics?.overdueStats.count ?? 0).toString(),
    'priority-scale' => '${statistics?.priorityBreakdown.length ?? 0} Tiers',
    _ => (statistics?.totalCount ?? 0).toString(),
  };
  }
}
