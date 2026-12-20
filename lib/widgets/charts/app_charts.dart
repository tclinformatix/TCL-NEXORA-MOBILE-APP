import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

/// The common input shape used by all app chart widgets.
///
/// A chart resolves [color] first and then its required `fallbackColor`.
class ChartDataPoint {
  final String name;
  final num value;
  final Color? color;

  const ChartDataPoint({required this.name, required this.value, this.color});
}

/// Extra tooltip rows keyed first by [ChartDataPoint.name].
///
/// Example: `{'Sales': {'Target': 120, 'Region': 'North'}}`.
typedef ChartTooltipData = Map<String, Map<String, Object?>>;
typedef ChartValueFormatter = String Function(num value);

/// Controls ordering before an optional [AppBarChart.itemLimit] is applied.
enum ChartDataOrder { input, highestFirst, lowestFirst }

/// Controls label orientation on a visual chart axis.
///
/// The historical name is retained for source compatibility. Both the
/// `xAxisLabelRotation` and `yAxisLabelRotation` chart properties use it.
enum ChartXAxisLabelRotation { automatic, horizontal, vertical }

List<ChartDataPoint> _selectData(
  List<ChartDataPoint> data, {
  required ChartDataOrder order,
  int? limit,
}) {
  final selected = List<ChartDataPoint>.of(data);
  switch (order) {
    case ChartDataOrder.input:
      break;
    case ChartDataOrder.highestFirst:
      selected.sort((a, b) => b.value.compareTo(a.value));
    case ChartDataOrder.lowestFirst:
      selected.sort((a, b) => a.value.compareTo(b.value));
  }

  if (limit != null && selected.length > limit) {
    return selected.take(limit).toList(growable: false);
  }
  return selected;
}

String _defaultValueFormatter(num value) {
  final asDouble = value.toDouble();
  if (asDouble == asDouble.roundToDouble()) return asDouble.toInt().toString();
  return asDouble.toStringAsFixed(1);
}

String _tooltipText(
  ChartDataPoint point,
  ChartValueFormatter formatter,
  ChartTooltipData? tooltipData,
) {
  final buffer = StringBuffer()
    ..writeln(point.name)
    ..write(formatter(point.value));
  final extraRows = tooltipData?[point.name];
  if (extraRows != null) {
    for (final entry in extraRows.entries) {
      buffer
        ..write('\n')
        ..write('${entry.key}: ${entry.value ?? '—'}');
    }
  }
  return buffer.toString();
}

double _measureTextWidth(
  String value,
  TextStyle style,
  TextDirection direction,
) {
  final painter = TextPainter(
    text: TextSpan(text: value, style: style),
    maxLines: 1,
    textDirection: direction,
  )..layout();
  return painter.width;
}

double _widestLabel(
  List<ChartDataPoint> data,
  TextStyle style,
  TextDirection direction,
) {
  if (data.isEmpty) return 0;
  return data
      .map((point) => _measureTextWidth(point.name, style, direction))
      .reduce(math.max);
}

bool _rotateLabels({
  required ChartXAxisLabelRotation setting,
  required bool isVerticalAxis,
  required double chartWidth,
  required int itemCount,
  required double widestLabel,
  required double reservedSize,
}) {
  if (setting == ChartXAxisLabelRotation.horizontal) return false;
  if (setting == ChartXAxisLabelRotation.vertical) return true;
  if (isVerticalAxis) {
    return widestLabel > math.max(1, reservedSize - 12);
  }
  if (itemCount < 2 || !chartWidth.isFinite) return false;
  final slotWidth = math.max(1, (chartWidth - 48) / itemCount);
  return widestLabel > slotWidth * 0.9;
}

double _widestValueLabel({
  required double min,
  required double max,
  required TextStyle style,
  required TextDirection direction,
  required ChartValueFormatter formatter,
}) {
  final values = <double>{min, max};
  if (min < 0 && max > 0) values.add(0);
  return values
      .map((value) => _measureTextWidth(formatter(value), style, direction))
      .reduce(math.max);
}

int _valueTickCount(double min, double max, double interval) =>
    (((max - min).abs() / interval).ceil() + 1).clamp(2, 20).toInt();

Widget _categoryTitle({
  required String label,
  required TitleMeta meta,
  required TextStyle style,
  required bool rotate,
}) {
  Widget child = Text(
    label,
    maxLines: 2,
    overflow: TextOverflow.ellipsis,
    textAlign: TextAlign.end,
    style: style,
  );
  if (rotate) child = RotatedBox(quarterTurns: 3, child: child);
  return SideTitleWidget(meta: meta, space: 6, child: child);
}

Widget _valueTitle({
  required double value,
  required TitleMeta meta,
  required TextStyle style,
  required ChartValueFormatter formatter,
  required bool rotate,
}) {
  Widget child = Text(formatter(value), style: style);
  if (rotate) child = RotatedBox(quarterTurns: 3, child: child);
  return SideTitleWidget(meta: meta, space: 6, child: child);
}

double _niceInterval(double range, {int targetTicks = 5}) {
  if (!range.isFinite || range <= 0) return 1;
  final rough = range / targetTicks;
  final magnitude = math.pow(10, (math.log(rough) / math.ln10).floor());
  final normalized = rough / magnitude;
  final nice = normalized <= 1
      ? 1
      : normalized <= 2
      ? 2
      : normalized <= 5
      ? 5
      : 10;
  return (nice * magnitude).toDouble();
}

({double min, double max, double interval}) _barBounds(
  List<ChartDataPoint> data, {
  double? minValue,
  double? maxValue,
  double? valueInterval,
}) {
  final values = data.map((point) => point.value.toDouble());
  final dataMin = values.reduce(math.min);
  final dataMax = values.reduce(math.max);
  final range = math
      .max(dataMax - dataMin, math.max(dataMax.abs(), 1))
      .toDouble();
  final interval = valueInterval ?? _niceInterval(range);
  var min =
      minValue ?? math.min(0, (dataMin * 1.08 / interval).floor() * interval);
  var max =
      maxValue ?? math.max(0, (dataMax * 1.08 / interval).ceil() * interval);
  if (min == max) max = min + interval;
  return (min: min.toDouble(), max: max.toDouble(), interval: interval);
}

({double min, double max, double interval}) _trendBounds(
  List<ChartDataPoint> data, {
  double? minValue,
  double? maxValue,
  double? valueInterval,
}) {
  final values = data.map((point) => point.value.toDouble());
  final dataMin = values.reduce(math.min);
  final dataMax = values.reduce(math.max);
  final intervalMin = minValue ?? dataMin;
  final intervalMax = maxValue ?? dataMax;
  final interval =
      valueInterval ??
      math.max(2, ((intervalMax - intervalMin) / 10).floor()).toDouble();
  var min = minValue ?? (dataMin / interval).floor() * interval;
  var max = maxValue ?? (dataMax / interval).ceil() * interval;
  if (min == max) {
    min -= interval;
    max += interval;
  }
  return (min: min.toDouble(), max: max.toDouble(), interval: interval);
}

({double min, double max, double interval}) _multiTrendBounds(
  Iterable<num> allValues, {
  double? minValue,
  double? maxValue,
  double? valueInterval,
}) {
  final values = allValues.map((v) => v.toDouble());
  final dataMin = values.reduce(math.min);
  final dataMax = values.reduce(math.max);
  final intervalMin = minValue ?? dataMin;
  final intervalMax = maxValue ?? dataMax;
  final interval =
      valueInterval ??
      math.max(2, ((intervalMax - intervalMin) / 10).floor()).toDouble();
  var min = minValue ?? (dataMin / interval).floor() * interval;
  var max = maxValue ?? (dataMax / interval).ceil() * interval;
  if (min == max) {
    min -= interval;
    max += interval;
  }
  return (min: min.toDouble(), max: max.toDouble(), interval: interval);
}

TextStyle _categoryStyle(BuildContext context, TextStyle? override) =>
    override ??
    Theme.of(context).textTheme.labelMedium ??
    const TextStyle(fontSize: 10);

TextStyle _valueStyle(BuildContext context, TextStyle? override) =>
    override ??
    Theme.of(context).textTheme.labelMedium ??
    const TextStyle(fontSize: 10);

TextStyle _tooltipStyle(BuildContext context, TextStyle? override) =>
    override ??
    Theme.of(context).textTheme.labelLarge?.copyWith(
      color: Theme.of(context).colorScheme.onSurface,
      fontWeight: FontWeight.w600,
    ) ??
    const TextStyle(fontSize: 12);

class _EmptyChart extends StatelessWidget {
  final double height;
  final String label;

  const _EmptyChart({required this.height, required this.label});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: Center(
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.labelLarge,
        ),
      ),
    );
  }
}

class ChartLegend extends StatelessWidget {
  final List<ChartDataPoint> data;
  final Color fallbackColor;
  final TextStyle? labelStyle;
  final ChartValueFormatter valueFormatter;
  final bool showPercentages;

  const ChartLegend({
    super.key,
    required this.data,
    required this.fallbackColor,
    required this.valueFormatter,
    this.labelStyle,
    this.showPercentages = false,
  });

  @override
  Widget build(BuildContext context) {
    final total = data.fold<double>(
      0,
      (sum, point) => sum + point.value.toDouble(),
    );
    final style = labelStyle ?? Theme.of(context).textTheme.labelLarge;
    return Wrap(
      spacing: 14,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      children: [
        for (final point in data)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: point.color ?? fallbackColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                '${point.name} ${valueFormatter(point.value)}'
                '${showPercentages && total > 0 ? ' (${(point.value.toDouble() / total * 100).round()}%)' : ''}',
                style: style,
              ),
            ],
          ),
      ],
    );
  }
}

/// A styled vertical or horizontal bar chart.
///
/// Use [dataOrder] plus [itemLimit] for top/bottom-N charts. Set [swapAxes]
/// for horizontal bars. Category labels automatically rotate when crowded.
class AppBarChart extends StatelessWidget {
  final List<ChartDataPoint> data;
  final Color fallbackColor;
  final ChartDataOrder dataOrder;
  final int? itemLimit;
  final bool swapAxes;
  final ChartXAxisLabelRotation xAxisLabelRotation;
  final ChartXAxisLabelRotation yAxisLabelRotation;
  final double? height;
  final double barWidth;
  final double barBorderRadius;
  final double? minValue;
  final double? maxValue;
  final double? valueInterval;
  final double? categoryAxisReservedSize;
  final double valueAxisReservedSize;
  final bool showGrid;
  final bool showValueLabels;
  final TextStyle? categoryLabelStyle;
  final TextStyle? valueLabelStyle;
  final TextStyle? tooltipTextStyle;
  final ChartValueFormatter valueFormatter;
  final ChartTooltipData? tooltipData;
  final String emptyLabel;

  const AppBarChart({
    super.key,
    required this.data,
    required this.fallbackColor,
    this.dataOrder = ChartDataOrder.input,
    this.itemLimit,
    this.swapAxes = false,
    this.xAxisLabelRotation = ChartXAxisLabelRotation.automatic,
    this.yAxisLabelRotation = ChartXAxisLabelRotation.horizontal,
    this.height,
    this.barWidth = 24,
    this.barBorderRadius = 6,
    this.minValue,
    this.maxValue,
    this.valueInterval,
    this.categoryAxisReservedSize,
    this.valueAxisReservedSize = 42,
    this.showGrid = true,
    this.showValueLabels = false,
    this.categoryLabelStyle,
    this.valueLabelStyle,
    this.tooltipTextStyle,
    this.valueFormatter = _defaultValueFormatter,
    this.tooltipData,
    this.emptyLabel = 'No chart data available',
  }) : assert(itemLimit == null || itemLimit > 0),
       assert(barWidth > 0),
       assert(valueInterval == null || valueInterval > 0);

  @override
  Widget build(BuildContext context) {
    final selected = _selectData(data, order: dataOrder, limit: itemLimit);
    final resolvedHeight =
        height ??
        (swapAxes ? math.max(180, selected.length * 40 + 54).toDouble() : 240);
    if (selected.isEmpty) {
      return _EmptyChart(height: resolvedHeight, label: emptyLabel);
    }

    final categoryStyle = _categoryStyle(context, categoryLabelStyle);
    final axisValueStyle = _valueStyle(context, valueLabelStyle);
    final tooltipStyle = _tooltipStyle(context, tooltipTextStyle);
    final bounds = _barBounds(
      selected,
      minValue: minValue,
      maxValue: maxValue,
      valueInterval: valueInterval,
    );
    final dividerColor = Theme.of(context).dividerColor;
    final direction = Directionality.of(context);
    final widest = _widestLabel(selected, categoryStyle, direction);
    final widestValue = _widestValueLabel(
      min: bounds.min,
      max: bounds.max,
      style: axisValueStyle,
      direction: direction,
      formatter: valueFormatter,
    );

    return SizedBox(
      height: resolvedHeight,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final rotateCategory = _rotateLabels(
            setting: swapAxes ? yAxisLabelRotation : xAxisLabelRotation,
            isVerticalAxis: swapAxes,
            chartWidth: constraints.maxWidth,
            itemCount: selected.length,
            widestLabel: widest,
            reservedSize: categoryAxisReservedSize ?? 160,
          );
          final rotateValue = _rotateLabels(
            setting: swapAxes ? xAxisLabelRotation : yAxisLabelRotation,
            isVerticalAxis: !swapAxes,
            chartWidth: constraints.maxWidth,
            itemCount: _valueTickCount(bounds.min, bounds.max, bounds.interval),
            widestLabel: widestValue,
            reservedSize: valueAxisReservedSize,
          );
          final categoryReserved =
              categoryAxisReservedSize ??
              (swapAxes
                  ? rotateCategory
                        ? 40
                        : (widest + 14).clamp(54, 160).toDouble()
                  : rotateCategory
                  ? (widest + 12).clamp(48, 130).toDouble()
                  : 32);
          final valueReserved = rotateValue && swapAxes
              ? math
                    .max(
                      valueAxisReservedSize,
                      (widestValue + 12).clamp(48, 130),
                    )
                    .toDouble()
              : valueAxisReservedSize;

          return RepaintBoundary(child: BarChart(
            BarChartData(
              rotationQuarterTurns: swapAxes ? 1 : 0,
              alignment: BarChartAlignment.spaceEvenly,
              minY: bounds.min,
              maxY: bounds.max,
              gridData: FlGridData(
                show: showGrid,
                drawVerticalLine: false,
                horizontalInterval: bounds.interval,
                getDrawingHorizontalLine: (_) =>
                    FlLine(color: dividerColor.withAlpha(80), strokeWidth: 1),
              ),
              borderData: FlBorderData(
                show: true,
                border: Border(
                  left: BorderSide(color: dividerColor),
                  bottom: BorderSide(color: dividerColor),
                ),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: valueReserved,
                    interval: bounds.interval,
                    getTitlesWidget: (value, meta) => _valueTitle(
                      value: value,
                      meta: meta,
                      style: axisValueStyle,
                      formatter: valueFormatter,
                      rotate: rotateValue,
                    ),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: categoryReserved,
                    interval: 1,
                    minIncluded: false,
                    maxIncluded: false,
                    getTitlesWidget: (value, meta) {
                      final index = value.round();
                      if ((value - index).abs() > 0.01 ||
                          index < 0 ||
                          index >= selected.length) {
                        return const SizedBox.shrink();
                      }
                      return _categoryTitle(
                        label: selected[index].name,
                        meta: meta,
                        style: categoryStyle,
                        rotate: rotateCategory,
                      );
                    },
                  ),
                ),
              ),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  fitInsideHorizontally: true,
                  fitInsideVertically: true,
                  tooltipBorder: BorderSide(color: dividerColor),
                  getTooltipColor: (_) =>
                      Theme.of(context).colorScheme.surfaceContainerHighest,
                  getTooltipItem: (group, groupIndex, rod, rodIndex) {
                    if (group.x < 0 || group.x >= selected.length) return null;
                    return BarTooltipItem(
                      _tooltipText(
                        selected[group.x],
                        valueFormatter,
                        tooltipData,
                      ),
                      tooltipStyle,
                    );
                  },
                ),
              ),
              barGroups: [
                for (var index = 0; index < selected.length; index++)
                  BarChartGroupData(
                    x: index,
                    barRods: [
                      BarChartRodData(
                        toY: selected[index].value.toDouble(),
                        color: selected[index].color ?? fallbackColor,
                        width: barWidth,
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(barBorderRadius),
                        ),
                        label: BarChartRodLabel(
                          show: showValueLabels,
                          text: valueFormatter(selected[index].value),
                          style: axisValueStyle.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ));
        },
      ),
    );
  }
}

/// A single, axis-free stacked bar with optional legend and touch tooltips.
class AppStackedBarChart extends StatefulWidget {
  final List<ChartDataPoint> data;
  final Color fallbackColor;
  final ChartDataOrder dataOrder;
  final int? itemLimit;
  final double height;
  final double barHeight;
  final double borderRadius;
  final bool showLegend;
  final bool showLegendPercentages;
  final bool forceEmpty;
  final TextStyle? legendLabelStyle;
  final TextStyle? tooltipTextStyle;
  final ChartValueFormatter valueFormatter;
  final ChartTooltipData? tooltipData;
  final String emptyLabel;

  const AppStackedBarChart({
    super.key,
    required this.data,
    required this.fallbackColor,
    this.dataOrder = ChartDataOrder.input,
    this.itemLimit,
    this.height = 30,
    this.barHeight = 18,
    this.borderRadius = 8,
    this.showLegend = false,
    this.showLegendPercentages = false,
    this.forceEmpty = true,
    this.legendLabelStyle,
    this.tooltipTextStyle,
    this.valueFormatter = _defaultValueFormatter,
    this.tooltipData,
    this.emptyLabel = 'No chart data available',
  }) : assert(itemLimit == null || itemLimit > 0),
       assert(height > 0),
       assert(barHeight > 0);

  @override
  State<AppStackedBarChart> createState() => _AppStackedBarChartState();
}

class _AppStackedBarChartState extends State<AppStackedBarChart> {
  int _touchedIndex = -1;

  @override
  Widget build(BuildContext context) {
    final selected = _selectData(
      widget.data.where((point) => point.value > 0).toList(growable: false),
      order: widget.dataOrder,
      limit: widget.itemLimit,
    );
    if (widget.forceEmpty && selected.isEmpty) {
      return _EmptyChart(height: widget.height, label: widget.emptyLabel);
    }

    final total = selected.fold<double>(
      0,
      (sum, point) => sum + point.value.toDouble(),
    );
    final stacks = <BarChartRodStackItem>[];
    var start = 0.0;
    for (final point in selected) {
      final end = start + point.value.toDouble();
      stacks.add(
        BarChartRodStackItem(start, end, point.color ?? widget.fallbackColor),
      );
      start = end;
    }

    final dividerColor = Theme.of(context).dividerColor;
    final tooltipStyle = _tooltipStyle(context, widget.tooltipTextStyle);
    final chart = SizedBox(
      height: widget.height,
      child: RepaintBoundary(child: BarChart(
        BarChartData(
          rotationQuarterTurns: 1,
          minY: 0,
          maxY: total,
          gridData: const FlGridData(show: false),
          borderData: FlBorderData(show: false),
          titlesData: const FlTitlesData(show: false),
          barTouchData: BarTouchData(
            touchCallback: (event, response) {
              final next = response?.spot?.touchedStackItemIndex ?? -1;
              if (next != _touchedIndex && mounted) {
                setState(() => _touchedIndex = next);
              }
            },
            touchTooltipData: BarTouchTooltipData(
              fitInsideHorizontally: true,
              fitInsideVertically: true,
              tooltipBorder: BorderSide(color: dividerColor),
              getTooltipColor: (_) =>
                  Theme.of(context).colorScheme.surfaceContainerHighest,
              getTooltipItem: (group, groupIndex, rod, rodIndex) {
                if (_touchedIndex < 0 || _touchedIndex >= selected.length) {
                  return null;
                }
                return BarTooltipItem(
                  _tooltipText(
                    selected[_touchedIndex],
                    widget.valueFormatter,
                    widget.tooltipData,
                  ),
                  tooltipStyle,
                );
              },
            ),
          ),
          barGroups: [
            BarChartGroupData(
              x: 0,
              barRods: [
                BarChartRodData(
                  toY: total,
                  width: widget.barHeight,
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(widget.borderRadius),
                  rodStackItems: stacks,
                ),
              ],
            ),
          ],
        ),
      )),
    );

    if (!widget.showLegend) return chart;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        chart,
        const SizedBox(height: 10),
        ChartLegend(
          data: selected,
          fallbackColor: widget.fallbackColor,
          valueFormatter: widget.valueFormatter,
          showPercentages: widget.showLegendPercentages,
          labelStyle: widget.legendLabelStyle,
        ),
      ],
    );
  }
}

/// A donut chart whose center doubles as a touch-tooltip surface.
class AppDonutChart extends StatefulWidget {
  final List<ChartDataPoint> data;
  final Color fallbackColor;
  final ChartDataOrder dataOrder;
  final int? itemLimit;
  final double maxHeight;
  final double centerSpaceRadius;
  final double sectionRadius;
  final double touchedSectionExpansion;
  final double sectionsSpace;
  final bool showSectionLabels;
  final bool showLegend;
  final bool showLegendPercentages;
  final String? centerLabel;
  final String? centerValue;
  final TextStyle? centerLabelStyle;
  final TextStyle? centerValueStyle;
  final TextStyle? sectionLabelStyle;
  final TextStyle? legendLabelStyle;
  final ChartValueFormatter valueFormatter;
  final ChartTooltipData? tooltipData;
  final String emptyLabel;

  const AppDonutChart({
    super.key,
    required this.data,
    required this.fallbackColor,
    this.dataOrder = ChartDataOrder.input,
    this.itemLimit,
    this.maxHeight = 220,
    this.centerSpaceRadius = 56,
    this.sectionRadius = 26,
    this.touchedSectionExpansion = 5,
    this.sectionsSpace = 2,
    this.showSectionLabels = false,
    this.showLegend = true,
    this.showLegendPercentages = true,
    this.centerLabel,
    this.centerValue,
    this.centerLabelStyle,
    this.centerValueStyle,
    this.sectionLabelStyle,
    this.legendLabelStyle,
    this.valueFormatter = _defaultValueFormatter,
    this.tooltipData,
    this.emptyLabel = 'No chart data available',
  }) : assert(itemLimit == null || itemLimit > 0),
       assert(
         maxHeight >
             (centerSpaceRadius + sectionRadius + touchedSectionExpansion) * 2,
       ),
       assert(centerSpaceRadius >= 0),
       assert(sectionRadius > 0);

  @override
  State<AppDonutChart> createState() => _AppDonutChartState();
}

class _AppDonutChartState extends State<AppDonutChart> {
  int _touchedIndex = -1;

  @override
  Widget build(BuildContext context) {
    final selected = _selectData(
      widget.data.where((point) => point.value > 0).toList(growable: false),
      order: widget.dataOrder,
      limit: widget.itemLimit,
    );
    if (selected.isEmpty) {
      return _EmptyChart(height: widget.maxHeight, label: widget.emptyLabel);
    }

    final total = selected.fold<double>(
      0,
      (sum, point) => sum + point.value.toDouble(),
    );
    final active = _touchedIndex >= 0 && _touchedIndex < selected.length
        ? selected[_touchedIndex]
        : null;
    final extra = active == null ? null : widget.tooltipData?[active.name];
    final centerLabel = active?.name ?? widget.centerLabel ?? 'Total';
    final centerValue = active == null
        ? widget.centerValue ?? widget.valueFormatter(total)
        : widget.valueFormatter(active.value);
    final centerLabelStyle =
        widget.centerLabelStyle ?? Theme.of(context).textTheme.labelLarge;
    final centerValueStyle =
        widget.centerValueStyle ??
        Theme.of(
          context,
        ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold);
    final sectionStyle =
        widget.sectionLabelStyle ??
        Theme.of(context).textTheme.labelMedium?.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.bold,
        );

    final resolvedHeight = math.max(
      widget.maxHeight,
      (widget.centerSpaceRadius +
              widget.sectionRadius +
              widget.touchedSectionExpansion) *
          2,
    );
    final chart = SizedBox(
      height: resolvedHeight,
      child: Stack(
        alignment: Alignment.center,
        children: [
          RepaintBoundary(child: PieChart(
            PieChartData(
              startDegreeOffset: -90,
              centerSpaceRadius: widget.centerSpaceRadius,
              centerSpaceColor: Colors.transparent,
              sectionsSpace: widget.sectionsSpace,
              pieTouchData: PieTouchData(
                touchCallback: (event, response) {
                  final next =
                      response?.touchedSection?.touchedSectionIndex ?? -1;
                  if (next != _touchedIndex && mounted) {
                    setState(() => _touchedIndex = next);
                  }
                },
              ),
              sections: [
                for (var index = 0; index < selected.length; index++)
                  PieChartSectionData(
                    value: selected[index].value.toDouble(),
                    color: selected[index].color ?? widget.fallbackColor,
                    radius:
                        widget.sectionRadius +
                        (index == _touchedIndex
                            ? widget.touchedSectionExpansion
                            : 0),
                    showTitle: widget.showSectionLabels,
                    title:
                        '${(selected[index].value.toDouble() / total * 100).round()}%',
                    titleStyle: sectionStyle,
                  ),
              ],
            ),
          )),
          SizedBox(
            width: widget.centerSpaceRadius * 1.65,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    centerLabel,
                    textAlign: TextAlign.center,
                    style: centerLabelStyle,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    centerValue,
                    textAlign: TextAlign.center,
                    style: centerValueStyle,
                  ),
                  if (extra != null && extra.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    for (final entry in extra.entries)
                      Text(
                        '${entry.key}: ${entry.value ?? '—'}',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );

    if (!widget.showLegend) return chart;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        chart,
        const SizedBox(height: 8),
        ChartLegend(
          data: selected,
          fallbackColor: widget.fallbackColor,
          valueFormatter: widget.valueFormatter,
          showPercentages: widget.showLegendPercentages,
          labelStyle: widget.legendLabelStyle,
        ),
      ],
    );
  }
}

/// A single-series line/trend chart.
///
/// Point colors are intentionally ignored; [fallbackColor] styles the entire
/// line. Set [swapAxes] to render the category axis vertically. When
/// [valueInterval] is omitted, the chart derives it from the resolved value
/// range, targeting ten intervals with a minimum interval of two.
class AppTrendChart extends StatelessWidget {
  final List<ChartDataPoint> data;
  final Color fallbackColor;
  final bool swapAxes;
  final ChartXAxisLabelRotation xAxisLabelRotation;
  final ChartXAxisLabelRotation yAxisLabelRotation;
  final double height;
  final double lineWidth;
  final bool isCurved;
  final bool showDots;
  final bool showArea;
  final bool showGrid;
  final double? minValue;
  final double? maxValue;
  final double? valueInterval;
  final double? categoryInterval;
  final double? categoryAxisReservedSize;
  final double valueAxisReservedSize;
  final TextStyle? categoryLabelStyle;
  final TextStyle? valueLabelStyle;
  final TextStyle? tooltipTextStyle;
  final ChartValueFormatter valueFormatter;
  final ChartTooltipData? tooltipData;
  final String emptyLabel;

  const AppTrendChart({
    super.key,
    required this.data,
    required this.fallbackColor,
    this.swapAxes = false,
    this.xAxisLabelRotation = ChartXAxisLabelRotation.automatic,
    this.yAxisLabelRotation = ChartXAxisLabelRotation.horizontal,
    this.height = 260,
    this.lineWidth = 2.5,
    this.isCurved = true,
    this.showDots = false,
    this.showArea = false,
    this.showGrid = true,
    this.minValue,
    this.maxValue,
    this.valueInterval,
    this.categoryInterval,
    this.categoryAxisReservedSize,
    this.valueAxisReservedSize = 46,
    this.categoryLabelStyle,
    this.valueLabelStyle,
    this.tooltipTextStyle,
    this.valueFormatter = _defaultValueFormatter,
    this.tooltipData,
    this.emptyLabel = 'No trend data available',
  }) : assert(height > 0),
       assert(lineWidth > 0),
       assert(valueInterval == null || valueInterval > 0),
       assert(categoryInterval == null || categoryInterval > 0);

  @override
  Widget build(BuildContext context) {
    if (data.isEmpty) return _EmptyChart(height: height, label: emptyLabel);

    final categoryStyle = _categoryStyle(context, categoryLabelStyle);
    final axisValueStyle = _valueStyle(context, valueLabelStyle);
    final tooltipStyle = _tooltipStyle(context, tooltipTextStyle);
    final bounds = _trendBounds(
      data,
      minValue: minValue,
      maxValue: maxValue,
      valueInterval: valueInterval,
    );
    final dividerColor = Theme.of(context).dividerColor;
    final direction = Directionality.of(context);
    final widest = _widestLabel(data, categoryStyle, direction);
    final widestValue = _widestValueLabel(
      min: bounds.min,
      max: bounds.max,
      style: axisValueStyle,
      direction: direction,
      formatter: valueFormatter,
    );

    return SizedBox(
      height: height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final rotateCategory = _rotateLabels(
            setting: swapAxes ? yAxisLabelRotation : xAxisLabelRotation,
            isVerticalAxis: swapAxes,
            chartWidth: constraints.maxWidth,
            itemCount: data.length,
            widestLabel: widest,
            reservedSize: categoryAxisReservedSize ?? 160,
          );
          final rotateValue = _rotateLabels(
            setting: swapAxes ? xAxisLabelRotation : yAxisLabelRotation,
            isVerticalAxis: !swapAxes,
            chartWidth: constraints.maxWidth,
            itemCount: _valueTickCount(bounds.min, bounds.max, bounds.interval),
            widestLabel: widestValue,
            reservedSize: valueAxisReservedSize,
          );
          final valueReserved = rotateValue && swapAxes
              ? math
                    .max(
                      valueAxisReservedSize,
                      (widestValue + 12).clamp(48, 130),
                    )
                    .toDouble()
              : valueAxisReservedSize;
          final rawSlot = data.length < 2
              ? constraints.maxWidth
              : (constraints.maxWidth - valueReserved) / data.length;
          final effectiveLabelWidth = rotateCategory
              ? categoryStyle.fontSize ?? 10
              : widest;
          final resolvedCategoryInterval =
              categoryInterval ??
              math
                  .max(
                    1,
                    (effectiveLabelWidth / math.max(rawSlot * 0.85, 1)).ceil(),
                  )
                  .toDouble();
          final categoryReserved =
              categoryAxisReservedSize ??
              (swapAxes
                  ? rotateCategory
                        ? 40
                        : (widest + 14).clamp(54, 160).toDouble()
                  : rotateCategory
                  ? (widest + 12).clamp(48, 130).toDouble()
                  : 32);

          return RepaintBoundary(child: LineChart(
            LineChartData(
              rotationQuarterTurns: swapAxes ? 1 : 0,
              minX: 0,
              maxX: math.max(1, data.length - 1).toDouble(),
              minY: bounds.min,
              maxY: bounds.max,
              clipData: const FlClipData.all(),
              gridData: FlGridData(
                show: showGrid,
                drawVerticalLine: false,
                horizontalInterval: bounds.interval,
                getDrawingHorizontalLine: (_) =>
                    FlLine(color: dividerColor.withAlpha(80), strokeWidth: 1),
              ),
              borderData: FlBorderData(
                show: true,
                border: Border(
                  left: BorderSide(color: dividerColor),
                  bottom: BorderSide(color: dividerColor),
                ),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: valueReserved,
                    interval: bounds.interval,
                    getTitlesWidget: (value, meta) => _valueTitle(
                      value: value,
                      meta: meta,
                      style: axisValueStyle,
                      formatter: valueFormatter,
                      rotate: rotateValue,
                    ),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: categoryReserved,
                    interval: resolvedCategoryInterval,
                    minIncluded: true,
                    maxIncluded: true,
                    getTitlesWidget: (value, meta) {
                      final index = value.round();
                      if ((value - index).abs() > 0.01 ||
                          index < 0 ||
                          index >= data.length) {
                        return const SizedBox.shrink();
                      }
                      return _categoryTitle(
                        label: data[index].name,
                        meta: meta,
                        style: categoryStyle,
                        rotate: rotateCategory,
                      );
                    },
                  ),
                ),
              ),
              lineTouchData: LineTouchData(
                touchTooltipData: LineTouchTooltipData(
                  fitInsideHorizontally: true,
                  fitInsideVertically: true,
                  tooltipBorder: BorderSide(color: dividerColor),
                  getTooltipColor: (_) =>
                      Theme.of(context).colorScheme.surfaceContainerHighest,
                  getTooltipItems: (spots) => spots
                      .map((spot) {
                        final index = spot.spotIndex;
                        if (index < 0 || index >= data.length) return null;
                        return LineTooltipItem(
                          _tooltipText(
                            data[index],
                            valueFormatter,
                            tooltipData,
                          ),
                          tooltipStyle,
                        );
                      })
                      .toList(growable: false),
                ),
              ),
              lineBarsData: [
                LineChartBarData(
                  spots: [
                    for (var index = 0; index < data.length; index++)
                      FlSpot(index.toDouble(), data[index].value.toDouble()),
                  ],
                  color: fallbackColor,
                  barWidth: lineWidth,
                  isCurved: isCurved,
                  preventCurveOverShooting: true,
                  isStrokeCapRound: true,
                  dotData: FlDotData(show: showDots),
                  belowBarData: BarAreaData(
                    show: showArea,
                    color: fallbackColor.withAlpha(32),
                  ),
                ),
              ],
            ),
          ));
        },
      ),
    );
  }
}

/// One named line in an [AppMultiTrendChart], sharing that chart's category
/// axis — `values[i]` corresponds to `categories[i]`.
class ChartSeries {
  final String name;
  final Color color;
  final List<num> values;

  const ChartSeries({
    required this.name,
    required this.color,
    required this.values,
  });
}

class _SeriesLegend extends StatelessWidget {
  final List<ChartSeries> series;
  final TextStyle? labelStyle;

  const _SeriesLegend({required this.series, this.labelStyle});

  @override
  Widget build(BuildContext context) {
    final style = labelStyle ?? Theme.of(context).textTheme.labelLarge;
    return Wrap(
      spacing: 14,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      children: [
        for (final s in series)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: s.color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 5),
              Text(s.name, style: style),
            ],
          ),
      ],
    );
  }
}

/// A multi-series line/trend chart — several named lines sharing one
/// category axis (e.g. "Disbursed" vs "Recovered" over pay periods).
///
/// Unlike [AppTrendChart] (one series, point-colored data ignored), each
/// [ChartSeries] supplies its own color and is always shown with a legend.
/// Bounds are derived across every series' values together, so the two
/// lines share one y-axis scale.
class AppMultiTrendChart extends StatelessWidget {
  final List<String> categories;
  final List<ChartSeries> series;
  final bool swapAxes;
  final ChartXAxisLabelRotation xAxisLabelRotation;
  final ChartXAxisLabelRotation yAxisLabelRotation;
  final double height;
  final double lineWidth;
  final bool isCurved;
  final bool showDots;
  final bool showArea;
  final bool showGrid;
  final bool showLegend;
  final double? minValue;
  final double? maxValue;
  final double? valueInterval;
  final double? categoryInterval;
  final double? categoryAxisReservedSize;
  final double valueAxisReservedSize;
  final TextStyle? categoryLabelStyle;
  final TextStyle? valueLabelStyle;
  final TextStyle? tooltipTextStyle;
  final TextStyle? legendLabelStyle;
  final ChartValueFormatter valueFormatter;
  final String emptyLabel;

  const AppMultiTrendChart({
    super.key,
    required this.categories,
    required this.series,
    this.swapAxes = false,
    this.xAxisLabelRotation = ChartXAxisLabelRotation.automatic,
    this.yAxisLabelRotation = ChartXAxisLabelRotation.horizontal,
    this.height = 260,
    this.lineWidth = 2.5,
    this.isCurved = true,
    this.showDots = false,
    this.showArea = false,
    this.showGrid = true,
    this.showLegend = true,
    this.minValue,
    this.maxValue,
    this.valueInterval,
    this.categoryInterval,
    this.categoryAxisReservedSize,
    this.valueAxisReservedSize = 46,
    this.categoryLabelStyle,
    this.valueLabelStyle,
    this.tooltipTextStyle,
    this.legendLabelStyle,
    this.valueFormatter = _defaultValueFormatter,
    this.emptyLabel = 'No trend data available',
  }) : assert(height > 0),
       assert(lineWidth > 0),
       assert(valueInterval == null || valueInterval > 0),
       assert(categoryInterval == null || categoryInterval > 0);

  @override
  Widget build(BuildContext context) {
    if (categories.isEmpty || series.isEmpty) {
      return _EmptyChart(height: height, label: emptyLabel);
    }

    final categoryStyle = _categoryStyle(context, categoryLabelStyle);
    final axisValueStyle = _valueStyle(context, valueLabelStyle);
    final tooltipStyle = _tooltipStyle(context, tooltipTextStyle);
    final bounds = _multiTrendBounds(
      series.expand((s) => s.values),
      minValue: minValue,
      maxValue: maxValue,
      valueInterval: valueInterval,
    );
    final dividerColor = Theme.of(context).dividerColor;
    final direction = Directionality.of(context);
    final widest = categories.isEmpty
        ? 0.0
        : categories
              .map((c) => _measureTextWidth(c, categoryStyle, direction))
              .reduce(math.max);
    final widestValue = _widestValueLabel(
      min: bounds.min,
      max: bounds.max,
      style: axisValueStyle,
      direction: direction,
      formatter: valueFormatter,
    );

    final chart = SizedBox(
      height: height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final rotateCategory = _rotateLabels(
            setting: swapAxes ? yAxisLabelRotation : xAxisLabelRotation,
            isVerticalAxis: swapAxes,
            chartWidth: constraints.maxWidth,
            itemCount: categories.length,
            widestLabel: widest,
            reservedSize: categoryAxisReservedSize ?? 160,
          );
          final rotateValue = _rotateLabels(
            setting: swapAxes ? xAxisLabelRotation : yAxisLabelRotation,
            isVerticalAxis: !swapAxes,
            chartWidth: constraints.maxWidth,
            itemCount: _valueTickCount(bounds.min, bounds.max, bounds.interval),
            widestLabel: widestValue,
            reservedSize: valueAxisReservedSize,
          );
          final valueReserved = rotateValue && swapAxes
              ? math
                    .max(
                      valueAxisReservedSize,
                      (widestValue + 12).clamp(48, 130),
                    )
                    .toDouble()
              : valueAxisReservedSize;
          final rawSlot = categories.length < 2
              ? constraints.maxWidth
              : (constraints.maxWidth - valueReserved) / categories.length;
          final effectiveLabelWidth = rotateCategory
              ? categoryStyle.fontSize ?? 10
              : widest;
          final resolvedCategoryInterval =
              categoryInterval ??
              math
                  .max(
                    1,
                    (effectiveLabelWidth / math.max(rawSlot * 0.85, 1)).ceil(),
                  )
                  .toDouble();
          final categoryReserved =
              categoryAxisReservedSize ??
              (swapAxes
                  ? rotateCategory
                        ? 40
                        : (widest + 14).clamp(54, 160).toDouble()
                  : rotateCategory
                  ? (widest + 12).clamp(48, 130).toDouble()
                  : 32);

          return RepaintBoundary(child: LineChart(
            LineChartData(
              rotationQuarterTurns: swapAxes ? 1 : 0,
              minX: 0,
              maxX: math.max(1, categories.length - 1).toDouble(),
              minY: bounds.min,
              maxY: bounds.max,
              clipData: const FlClipData.all(),
              gridData: FlGridData(
                show: showGrid,
                drawVerticalLine: false,
                horizontalInterval: bounds.interval,
                getDrawingHorizontalLine: (_) =>
                    FlLine(color: dividerColor.withAlpha(80), strokeWidth: 1),
              ),
              borderData: FlBorderData(
                show: true,
                border: Border(
                  left: BorderSide(color: dividerColor),
                  bottom: BorderSide(color: dividerColor),
                ),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: valueReserved,
                    interval: bounds.interval,
                    getTitlesWidget: (value, meta) => _valueTitle(
                      value: value,
                      meta: meta,
                      style: axisValueStyle,
                      formatter: valueFormatter,
                      rotate: rotateValue,
                    ),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: categoryReserved,
                    interval: resolvedCategoryInterval,
                    minIncluded: true,
                    maxIncluded: true,
                    getTitlesWidget: (value, meta) {
                      final index = value.round();
                      if ((value - index).abs() > 0.01 ||
                          index < 0 ||
                          index >= categories.length) {
                        return const SizedBox.shrink();
                      }
                      return _categoryTitle(
                        label: categories[index],
                        meta: meta,
                        style: categoryStyle,
                        rotate: rotateCategory,
                      );
                    },
                  ),
                ),
              ),
              lineTouchData: LineTouchData(
                touchTooltipData: LineTouchTooltipData(
                  fitInsideHorizontally: true,
                  fitInsideVertically: true,
                  tooltipBorder: BorderSide(color: dividerColor),
                  getTooltipColor: (_) =>
                      Theme.of(context).colorScheme.surfaceContainerHighest,
                  getTooltipItems: (spots) => spots
                      .map((spot) {
                        final seriesIndex = spot.barIndex;
                        if (seriesIndex < 0 || seriesIndex >= series.length) {
                          return null;
                        }
                        final s = series[seriesIndex];
                        final index = spot.spotIndex;
                        if (index < 0 || index >= categories.length) {
                          return null;
                        }
                        return LineTooltipItem(
                          '${s.name}\n${valueFormatter(s.values[index])}',
                          tooltipStyle.copyWith(color: s.color),
                        );
                      })
                      .toList(growable: false),
                ),
              ),
              lineBarsData: [
                for (final s in series)
                  LineChartBarData(
                    spots: [
                      for (var index = 0; index < categories.length; index++)
                        FlSpot(index.toDouble(), s.values[index].toDouble()),
                    ],
                    color: s.color,
                    barWidth: lineWidth,
                    isCurved: isCurved,
                    preventCurveOverShooting: true,
                    isStrokeCapRound: true,
                    dotData: FlDotData(show: showDots),
                    belowBarData: BarAreaData(
                      show: showArea,
                      color: s.color.withAlpha(32),
                    ),
                  ),
              ],
            ),
          ));
        },
      ),
    );

    if (!showLegend) return chart;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        chart,
        const SizedBox(height: 8),
        _SeriesLegend(series: series, labelStyle: legendLabelStyle),
      ],
    );
  }
}

/// Columns stacked from several series over one category axis, such as each
/// day's regular and overtime hours. Series values run in [categories] order
/// and stack bottom-up in series order.
///
/// A long axis does not squeeze: past what fits at [minSlotWidth] the plot
/// scrolls sideways, starting at the newest (last) category, while the value
/// axis stays put.
class AppStackedColumnChart extends StatelessWidget {
  final List<String> categories;
  final List<ChartSeries> series;
  final double height;
  final double barWidth;
  final double minSlotWidth;
  final bool showLegend;
  final ChartValueFormatter valueFormatter;
  final Duration duration;
  final String emptyLabel;

  const AppStackedColumnChart({
    super.key,
    required this.categories,
    required this.series,
    this.height = 220,
    this.barWidth = 12,
    this.minSlotWidth = 24,
    this.showLegend = true,
    this.valueFormatter = _defaultValueFormatter,
    this.duration = const Duration(milliseconds: 500),
    this.emptyLabel = 'No chart data available',
  }) : assert(height > 0),
       assert(barWidth > 0),
       assert(minSlotWidth > 0);

  double _valueAt(ChartSeries each, int index) => index < each.values.length
      ? math.max(0, each.values[index].toDouble())
      : 0;

  @override
  Widget build(BuildContext context) {
    final totals = [
      for (var index = 0; index < categories.length; index++)
        series.fold<double>(0, (sum, each) => sum + _valueAt(each, index)),
    ];
    final peak = totals.isEmpty ? 0.0 : totals.reduce(math.max);
    if (peak <= 0) return _EmptyChart(height: height, label: emptyLabel);

    final interval = math.max(1.0, _niceInterval(peak, targetTicks: 4));
    final maxY = (peak / interval).ceil() * interval;
    final theme = Theme.of(context);
    final dividerColor = theme.dividerColor;
    final categoryStyle = _categoryStyle(context, null);
    final valueStyle = _valueStyle(context, null);
    const bottomReserved = 28.0;
    const leftReserved = 34.0;

    BarChartGroupData group(int index) {
      var base = 0.0;
      final stacks = <BarChartRodStackItem>[];
      for (final each in series) {
        final value = _valueAt(each, index);
        if (value <= 0) continue;
        stacks.add(BarChartRodStackItem(base, base + value, each.color));
        base += value;
      }
      return BarChartGroupData(
        x: index,
        barRods: [
          BarChartRodData(
            toY: totals[index],
            width: barWidth,
            color: Colors.transparent,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(barWidth / 3),
            ),
            rodStackItems: stacks,
          ),
        ],
      );
    }

    // The value axis is outside the scrolling plot, so it stays put.
    final axis = SizedBox(
      width: leftReserved,
      child: Padding(
        padding: const EdgeInsets.only(bottom: bottomReserved),
        child: LayoutBuilder(
          builder: (context, constraints) => Stack(
            clipBehavior: Clip.none,
            children: [
              for (var tick = 0.0; tick <= maxY + 0.01; tick += interval)
                Positioned(
                  right: 4,
                  top: constraints.maxHeight * (1 - tick / maxY) - 7,
                  child: Text(valueFormatter(tick), style: valueStyle),
                ),
            ],
          ),
        ),
      ),
    );

    final plot = LayoutBuilder(
      builder: (context, constraints) {
        final width = math.max(
          constraints.maxWidth,
          categories.length * minSlotWidth,
        );
        final chart = SizedBox(
          width: width,
          child: RepaintBoundary(child: BarChart(
            BarChartData(
              alignment: BarChartAlignment.spaceAround,
              minY: 0,
              maxY: maxY,
              gridData: FlGridData(
                drawVerticalLine: false,
                horizontalInterval: interval,
                getDrawingHorizontalLine: (_) =>
                    FlLine(color: dividerColor.withAlpha(80), strokeWidth: 1),
              ),
              borderData: FlBorderData(
                show: true,
                border: Border(bottom: BorderSide(color: dividerColor)),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: const AxisTitles(),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: bottomReserved,
                    getTitlesWidget: (value, meta) {
                      final index = value.toInt();
                      if (index < 0 || index >= categories.length) {
                        return const SizedBox.shrink();
                      }
                      return SideTitleWidget(
                        meta: meta,
                        child: Text(categories[index], style: categoryStyle),
                      );
                    },
                  ),
                ),
              ),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  fitInsideHorizontally: true,
                  fitInsideVertically: true,
                  tooltipBorder: BorderSide(color: dividerColor),
                  getTooltipColor: (_) =>
                      theme.colorScheme.surfaceContainerHighest,
                  getTooltipItem: (group, groupIndex, rod, rodIndex) {
                    final index = group.x;
                    if (index < 0 || index >= categories.length) return null;
                    return BarTooltipItem(
                      [
                        categories[index],
                        for (final each in series)
                          if (_valueAt(each, index) > 0)
                            '${each.name}: '
                                '${valueFormatter(_valueAt(each, index))}',
                        'Total: ${valueFormatter(totals[index])}',
                      ].join('\n'),
                      _tooltipStyle(context, null),
                    );
                  },
                ),
              ),
              barGroups: [
                for (var index = 0; index < categories.length; index++)
                  group(index),
              ],
            ),
            duration: duration,
            curve: Curves.easeInOutCubic,
          )),
        );
        if (width <= constraints.maxWidth) return chart;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          reverse: true,
          child: chart,
        );
      },
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: height,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              axis,
              Expanded(child: plot),
            ],
          ),
        ),
        if (showLegend) ...[
          const SizedBox(height: 10),
          _SeriesLegend(series: series),
        ],
      ],
    );
  }
}
