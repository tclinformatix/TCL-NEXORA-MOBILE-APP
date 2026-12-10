import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoSlidingSegmentedControl;
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/requisitionManagement/summarizer_models.dart';
import '../../../providers/requisitionManagementProviders/requisition_summarizer_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/charts/app_charts.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../details/requisition_details_common.dart';
import '../utils/requisition_widgets.dart';

/// The series the thirty-day chart can show.
enum _Series {
  requisitioned('Requisitioned', AppTheme.primaryColor),
  paid('Paid', Colors.green),
  due('Due', AppTheme.dangerColor);

  final String label;
  final Color color;

  const _Series(this.label, this.color);

  double of(SummarizerTrendDay day) => switch (this) {
    requisitioned => day.amount,
    paid => day.paid,
    due => day.due,
  };
}

const _categoryColors = {
  'FUEL': Colors.orange,
  'SUB_CONTRACTOR_FOODING': Colors.lightBlue,
  'BOQ_ITEM': AppTheme.primaryColor,
  'STAFF_MESS_FOODING': Colors.teal,
  'OVERHEAD': Colors.blueGrey,
};

String _compact(num value) => NumberFormat.compact().format(value);

/// The day's money, how much of it is summarized, what staging held back, and
/// the thirty days up to it.
class SummarizerInsightsModal extends StatefulWidget {
  final RequisitionSummarizerProvider provider;

  const SummarizerInsightsModal({super.key, required this.provider});

  @override
  State<SummarizerInsightsModal> createState() =>
      _SummarizerInsightsModalState();
}

class _SummarizerInsightsModalState extends State<SummarizerInsightsModal> {
  _Series _series = _Series.requisitioned;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => widget.provider.fetchAnalytics(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = widget.provider;
    return ListenableBuilder(
      listenable: provider,
      builder: (context, _) {
        final analytics = provider.analytics;
        return RequisitionSheetFrame(
          slivers: [
            ModalHeaderSliverAppBar(
              icon: Icons.insights_rounded,
              title: 'Summarizer Insights',
              onClose: () => Navigator.pop(context),
            ),
            if (provider.analyticsStatus == DataUiStatus.error)
              requisitionMessageSliver(
                RequisitionMessage(
                  icon: Icons.error_outline_rounded,
                  text: provider.analyticsError ?? 'Something went wrong',
                  onRetry: provider.fetchAnalytics,
                ),
              )
            else if (analytics == null)
              const SliverFillRemaining(
                child: GenericSkeletonLoader(itemCount: 4, itemHeight: 120),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                sliver: SliverList.list(
                  children: [
                    Text(
                      requisitionDate(provider.day),
                      style: Theme.of(context).cardDetail,
                    ),
                    const SizedBox(height: 8),
                    ..._tiles(analytics),
                    _trend(context, analytics),
                    _categories(analytics),
                    _projects(context, analytics),
                    _staging(context, analytics),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  List<Widget> _tiles(SummarizerAnalytics a) {
    final versus = a.versusAverage;
    final coverage = [
      if (a.stale > 0) '${a.stale} out of date',
      if (a.fallback > 0) '${a.fallback} with exact figures',
      if (a.failed > 0) '${a.failed} failed',
    ];
    Widget pair(Widget first, Widget second) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            Expanded(child: first),
            Expanded(child: second),
          ],
        ),
      ),
    );

    return [
      pair(
        _Tile(
          label: 'Requisitioned',
          value: '৳${requisitionMoney(a.amount)}',
          detail:
              '${a.projectCount} project${a.projectCount == 1 ? '' : 's'} · '
              '${a.lineCount} line${a.lineCount == 1 ? '' : 's'}',
          color: AppTheme.primaryColor,
        ),
        _Tile(
          label: 'Already Paid',
          value: '৳${requisitionMoney(a.paid)}',
          detail: '${requisitionMoney(a.settledPercent)}% settled',
          color: Colors.green,
        ),
      ),
      pair(
        _Tile(
          label: 'Still Due',
          value: '৳${requisitionMoney(a.due)}',
          detail: versus == null
              ? 'No 30-day average yet'
              : '${versus >= 0 ? '▲' : '▼'} ${versus.abs().round()}% '
                    'vs 30-day daily average',
          color: AppTheme.dangerColor,
        ),
        _Tile(
          label: 'Summaries Ready',
          value: '${a.ready}/${a.coverageTotal}',
          detail: coverage.isNotEmpty
              ? coverage.join(' · ')
              : a.coverageTotal > 0
              ? 'All up to date'
              : 'Nothing staged yet',
          color: a.stale > 0 || a.failed > 0 ? Colors.orange : Colors.blue,
        ),
      ),
    ];
  }

  Widget _trend(BuildContext context, SummarizerAnalytics a) {
    final any = a.trend.any((d) => d.amount > 0 || d.paid > 0 || d.due > 0);
    return _Section(
      title: 'Last 30 Days',
      emptyText: any ? null : 'Nothing was requisitioned in these 30 days.',
      child: Column(
        spacing: 8,
        children: [
          SizedBox(
            width: double.infinity,
            child: CupertinoSlidingSegmentedControl<_Series>(
              groupValue: _series,
              onValueChanged: (series) {
                if (series != null) setState(() => _series = series);
              },
              children: {
                for (final series in _Series.values)
                  series: Text(
                    series.label,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
              },
            ),
          ),
          AppTrendChart(
            height: 200,
            showArea: true,
            minValue: 0,
            fallbackColor: _series.color,
            valueFormatter: _compact,
            data: [
              for (final day in a.trend)
                ChartDataPoint(
                  name: day.date == null
                      ? ''
                      : DateFormat('d MMM').format(day.date!),
                  value: _series.of(day),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _categories(SummarizerAnalytics a) => _Section(
    title: "Where the Day's Money Goes",
    emptyText: a.categories.isEmpty ? 'No lines staged for this date.' : null,
    child: AppDonutChart(
      fallbackColor: Colors.blueGrey,
      centerLabel: 'Total',
      centerValue: _compact(
        a.categories.fold<double>(0, (sum, c) => sum + c.amount),
      ),
      valueFormatter: (v) => requisitionMoney(v.toDouble()),
      data: [
        for (final category in a.categories)
          ChartDataPoint(
            name: category.label,
            value: category.amount,
            color: _categoryColors[category.key],
          ),
      ],
    ),
  );

  Widget _projects(BuildContext context, SummarizerAnalytics a) {
    final theme = Theme.of(context);
    final largest = a.topProjects.fold<double>(
      0,
      (most, p) => p.amount > most ? p.amount : most,
    );
    return _Section(
      title: 'Top Projects',
      emptyText: a.topProjects.isEmpty ? 'No projects on this date.' : null,
      child: Column(
        spacing: 10,
        children: [
          for (final project in a.topProjects)
            Column(
              spacing: 4,
              children: [
                Row(
                  spacing: 12,
                  children: [
                    Expanded(
                      child: Text(
                        project.label,
                        style: theme.cardValue,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(
                      '৳${requisitionMoney(project.amount)}',
                      style: theme.cardTitle,
                    ),
                  ],
                ),
                LinearProgressIndicator(
                  value: largest > 0 ? project.amount / largest : 0,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(3),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _staging(BuildContext context, SummarizerAnalytics a) => _Section(
    title: 'Staged vs Held Back',
    emptyText: a.stagedValue + a.heldBackValue > 0
        ? null
        : 'Nothing staged for this date.',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        AppStackedBarChart(
          fallbackColor: AppTheme.primaryColor,
          showLegend: true,
          valueFormatter: (v) => requisitionMoney(v.toDouble()),
          data: [
            ChartDataPoint(
              name: 'Staged on sheet',
              value: a.stagedValue,
              color: AppTheme.primaryColor,
            ),
            ChartDataPoint(
              name: 'Held back',
              value: a.heldBackValue,
              color: Colors.orange,
            ),
          ],
        ),
        Text(
          '${a.partialLines} of ${a.lineCount} '
          'line${a.lineCount == 1 ? '' : 's'} staged below the requisitioned '
          'quantity',
          style: Theme.of(context).cardDetail,
        ),
      ],
    ),
  );
}

/// One headline figure.
class _Tile extends StatelessWidget {
  final String label;
  final String value;
  final String detail;
  final Color color;

  const _Tile({
    required this.label,
    required this.value,
    required this.detail,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: ShapeDecoration(
        color: color.withAlpha(15),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: color.withAlpha(60)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [
          Text(label, style: theme.cardDetail),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: theme.cardTitle),
          ),
          Text(detail, style: theme.cardDetail),
        ],
      ),
    );
  }
}

/// A titled block, showing [emptyText] in place of its content when set.
class _Section extends StatelessWidget {
  final String title;
  final String? emptyText;
  final Widget child;

  const _Section({required this.title, this.emptyText, required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(top: 4, bottom: 8),
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Text(title, style: theme.cardTitle),
            if (emptyText case final text?)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  style: theme.cardDetail,
                ),
              )
            else
              child,
          ],
        ),
      ),
    );
  }
}
