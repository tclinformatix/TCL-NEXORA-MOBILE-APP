import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Charts or panels side by side when there is room, stacked when not: as
/// many columns as fit [minChildWidth], at most [maxColumns], all the same
/// width. It measures the width it is given, not the window, so it is right
/// in a details pane and in a dialog.
class ResponsiveChartRow extends StatelessWidget {
  final List<Widget> children;
  final int maxColumns;
  final double minChildWidth;
  final double spacing;

  const ResponsiveChartRow({
    super.key,
    required this.children,
    this.maxColumns = 2,
    this.minChildWidth = 360,
    this.spacing = 16,
  });

  /// The number of columns in [width].
  static int columnsFor(double width, {int maxColumns = 2, double minChildWidth = 360, double spacing = 16}) =>
      ((width + spacing) / (minChildWidth + spacing)).floor().clamp(1, math.max(1, maxColumns));

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = columnsFor(
          constraints.maxWidth,
          maxColumns: maxColumns,
          minChildWidth: minChildWidth,
          spacing: spacing,
        );
        final width = (constraints.maxWidth - (columns - 1) * spacing) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final child in children) SizedBox(width: width, child: child),
          ],
        );
      },
    );
  }
}

/// A chart's height from the width it gets: [aspectRatio] of it, kept
/// between [minHeight] and [maxHeight], in place of a fixed 320 or 420.
double chartHeightFor(
  double width, {
  double aspectRatio = 0.6,
  double minHeight = 220,
  double maxHeight = 380,
}) =>
    (width * aspectRatio).clamp(minHeight, maxHeight);

/// Gives [child] the height [chartHeightFor] picks for the width it is laid
/// out in.
class AdaptiveChartBox extends StatelessWidget {
  final Widget child;
  final double aspectRatio;
  final double minHeight;
  final double maxHeight;

  const AdaptiveChartBox({
    super.key,
    required this.child,
    this.aspectRatio = 0.6,
    this.minHeight = 220,
    this.maxHeight = 380,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SizedBox(
        height: chartHeightFor(
          constraints.maxWidth,
          aspectRatio: aspectRatio,
          minHeight: minHeight,
          maxHeight: maxHeight,
        ),
        child: child,
      ),
    );
  }
}
