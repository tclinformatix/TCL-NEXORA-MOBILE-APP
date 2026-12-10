import 'package:material_ui/material_ui.dart';
import 'package:nexora/screens/attendance/widgets/analytics_kpi_tile.dart';
import 'package:nexora/widgets/general/kpi_grid.dart';

import '../../models/reports/report_models.dart';
import '../../theme/app_theme.dart';
import '../cards/outlined_cards.dart';
import '../cards/sections.dart';
import '../charts/app_charts.dart';
import '../general/text_item_display_widgets.dart';
import 'report_data_table.dart';

class ReportSections extends StatelessWidget {
  final ReportPreviewResponse preview;

  const ReportSections({super.key, required this.preview});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var index = 0; index < preview.sections.length; index++) ...[
          _ReportSectionWidget(
            section: preview.sections[index],
            preview: preview,
          ),
          if (index < preview.sections.length - 1) const SizedBox(height: 12),
        ],
      ],
    );
  }
}

class _ReportSectionWidget extends StatelessWidget {
  final ReportSection section;
  final ReportPreviewResponse preview;

  const _ReportSectionWidget({required this.section, required this.preview});

  @override
  Widget build(BuildContext context) {
    return switch (section.kind) {
      'cards' => _cards(context),
      'info' => _info(context),
      'breakdown' => _breakdown(context),
      'table' => _table(context),
      'note' => _note(context),
      _ => OutlinedInfoCard(
        icon: Icons.help_outline_rounded,
        title: section.header.isEmpty ? 'Unsupported section' : section.header,
        message: 'Unsupported report section type: ${section.kind}',
        color: Colors.teal,
        isExpanded: true,
      ),
    };
  }

  Widget _cards(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (section.header.isNotEmpty) ...[
          Text(
            section.header,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
        ],
        KpiGrid(
          baseRatio: 1.5,
          tiles: [
            for (final item in section.items)
              AnalyticsKpiTile(
                  icon: _metricIcon(item.label),
                  label: item.label,
                  value: ReportValueFormatter.format(
                    item.value,
                    item.format,
                  ),
                  color: _metricColor(item.color)
              ),
          ],
        ),
      ],
    );
  }

  Widget _info(BuildContext context) {
    final entries = section.data.entries.toList(growable: false);
    // A key is either `item_type` or already worded, like `As At`.
    String normalizeKey(String key) => key
        .split(RegExp(r'[_\s]+'))
        .where((word) => word.isNotEmpty)
        .map((word) => '${word[0].toUpperCase()}${word.substring(1)}')
        .join(' ');

    return SectionCard(
      elevation: 12,
      title: section.header.isEmpty ? 'Information' : section.header,
      icon: Icons.info_outline_rounded,
      hasOutline: false,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 760 ? 3 : 2;
          const spacing = 14.0;
          final width =
              (constraints.maxWidth - (columns - 1) * spacing) / columns;
          return Wrap(
            spacing: spacing,
            runSpacing: 12,
            children: [
              for (final entry in entries)
                SizedBox(
                  width: width,
                  child: LabelValueText(
                    label: normalizeKey(entry.key),
                    value: ReportValueFormatter.format(entry.value, 'text'),
                    fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _breakdown(BuildContext context) {
    return SectionCard(
      elevation: 12,
      title: section.header.isEmpty ? 'Breakdown' : section.header,
      icon: Icons.analytics_outlined,
      hasOutline: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (section.chart != null) ...[
            SectionCard(
              title: section.chart!.title,
              icon: _chartIcon(section.chart!.kind),
              backgroundColor: Colors.blueGrey.withAlpha(40),
              child: _chart(context, section.chart!),
            ),
            const SizedBox(height: 16),
          ],
          ReportDataTable(
            columns: section.columns,
            rows: section.rows,
            shareColumn: section.shareColumn,
            totals: section.totals,
            page: preview.page,
            pageSize: preview.pageSize,
          ),
        ],
      ),
    );
  }

  Widget _table(BuildContext context) {
    return SectionCard(
      elevation: 12,
      title: section.header.isEmpty ? 'Details' : section.header,
      icon: Icons.table_rows_outlined,
      hasOutline: false,
      child: ReportDataTable(
        columns: section.columns,
        rows: section.rows,
        serial: section.serial,
        grouped: section.grouped,
        totals: section.totals,
        page: preview.page,
        pageSize: preview.pageSize,
      ),
    );
  }

  Widget _note(BuildContext context) {
    return OutlinedInfoCard(
      icon: Icons.info_outline_rounded,
      title: section.header.isEmpty ? 'Note' : section.header,
      message: section.text,
      color: Colors.teal,
      isExpanded: true,
    );
  }

  Widget _chart(BuildContext context, ReportChartDefinition chart) {
    final chartRows = section.rows
        .where((row) => row['__kind__'] == null)
        .toList(growable: false);
    final palette = <Color>[
      Colors.blue,
      Colors.green,
      Colors.orange,
      Colors.purple,
      Colors.teal,
      Colors.red,
      Colors.indigo,
      Colors.amber,
    ];
    final data = List<ChartDataPoint>.generate(
      chartRows.length,
      (index) => ChartDataPoint(
        name: chartRows[index][chart.labelColumn]?.toString() ?? '—',
        value: _asNum(chartRows[index][chart.valueColumn]),
        color: palette[index % palette.length],
      ),
      growable: false,
    );
    final fallback = Theme.of(context).colorScheme.primary;
    if (chart.kind == 'grouped_bar' || chart.kind == 'stacked_bar') {
      // Several value columns per label, named as `[column, label]` pairs.
      final series = chart.series
          .whereType<List>()
          .where((pair) => pair.length >= 2)
          .toList(growable: false);
      return AppStackedColumnChart(
        categories: [for (final point in data) point.name],
        series: [
          for (var index = 0; index < series.length; index++)
            ChartSeries(
              name: series[index][1].toString(),
              color: _seriesColor(
                series[index][0].toString(),
                palette[index % palette.length],
              ),
              values: [
                for (final row in chartRows)
                  _asNum(row[series[index][0].toString()]),
              ],
            ),
        ],
      );
    }
    return switch (chart.kind) {
      'donut' || 'pie' => AppDonutChart(
        data: data,
        fallbackColor: fallback,
        maxHeight: (chart.size?.toDouble() ?? 200).clamp(180, 420),
        centerLabel: 'Total',
        showSectionLabels: true,
      ),
      'line' || 'trend' => AppTrendChart(
        data: data,
        fallbackColor: fallback,
        yAxisLabelRotation: ChartXAxisLabelRotation.automatic,
        height: (chart.size?.toDouble() ?? 260).clamp(180, 420),
        showDots: true,
      ),
      _ => AppBarChart(
        data: data,
        fallbackColor: fallback,
        swapAxes: true,
        height: chart.size?.toDouble(),
        categoryAxisReservedSize: 90,
        showValueLabels: true,
      ),
    };
  }
}

Color _metricColor(String? value) => switch (value?.toLowerCase()) {
  'success' || 'green' => Colors.green,
  'warning' || 'orange' => Colors.orange,
  'danger' || 'error' || 'red' => AppTheme.dangerColor,
  'info' || 'teal' => Colors.teal,
  'secondary' || 'purple' => AppTheme.secondaryColor,
  'muted' => Colors.blueGrey,
  _ => AppTheme.primaryColor,
};

IconData _metricIcon(String label) {
  final value = label.toLowerCase();
  if (value.contains('day') || value.contains('date')) {
    return Icons.calendar_today_outlined;
  }
  if (value.contains('pending')) return Icons.hourglass_top_rounded;
  if (value.contains('approved')) return Icons.check_circle_outline_rounded;
  if (value.contains('rejected') || value.contains('cancelled')) {
    return Icons.cancel_outlined;
  }
  if (value.contains('amount') || value.contains('liability')) {
    return Icons.payments_outlined;
  }
  return Icons.description_outlined;
}

Color _seriesColor(String column, Color fallback) => switch (column) {
  'approved' => Colors.green,
  'rejected' => AppTheme.dangerColor,
  _ => fallback,
};

IconData _chartIcon(String kind) => switch (kind) {
  'donut' || 'pie' => Icons.donut_large_outlined,
  'line' || 'trend' => Icons.show_chart_rounded,
  _ => Icons.bar_chart_rounded,
};

num _asNum(dynamic value) {
  if (value is num) return value;
  return num.tryParse(value?.toString() ?? '') ?? 0;
}
