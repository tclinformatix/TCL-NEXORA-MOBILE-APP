import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// The widest a card in an [AdaptiveCardGrid] column grows.
const double kCardMaxWidth = 440;

/// A list of cards that becomes a grid on a window with room for more than
/// one column: as many columns as fit [maxCrossAxisExtent], the way
/// [SliverGridDelegateWithMaxCrossAxisExtent] counts them. Rows are built
/// lazily, as in a [SliverList], so it goes in a [CustomScrollView] with
/// `InfiniteScroll` and `PagedListFooter` as the plain list did.
///
/// Cards keep their own height: a row is as tall as its tallest card and the
/// others sit at its top. One column (a phone, or the list pane of a
/// `MasterDetailLayout`) is the plain list, gaps included.
class AdaptiveCardGrid extends StatelessWidget {
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final double maxCrossAxisExtent;
  final double spacing;

  /// Space between rows. Defaults to [spacing].
  final double? runSpacing;

  const AdaptiveCardGrid({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.maxCrossAxisExtent = kCardMaxWidth,
    this.spacing = 12,
    this.runSpacing,
  });

  /// The number of columns in [width].
  static int columnsFor(double width, {double maxCrossAxisExtent = kCardMaxWidth, double spacing = 12}) =>
      math.max(1, ((width + spacing) / (maxCrossAxisExtent + spacing)).ceil());

  @override
  Widget build(BuildContext context) {
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final columns = columnsFor(
          constraints.crossAxisExtent,
          maxCrossAxisExtent: maxCrossAxisExtent,
          spacing: spacing,
        );
        final rows = (itemCount / columns).ceil();
        final gap = runSpacing ?? spacing;
        return SliverList.builder(
          itemCount: rows,
          itemBuilder: (context, row) {
            final first = row * columns;
            return Padding(
              padding: EdgeInsets.only(bottom: row == rows - 1 ? 0 : gap),
              child: columns == 1
                  ? itemBuilder(context, first)
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var column = 0; column < columns; column++) ...[
                          if (column > 0) SizedBox(width: spacing),
                          Expanded(
                            child: first + column < itemCount
                                ? itemBuilder(context, first + column)
                                : const SizedBox.shrink(),
                          ),
                        ],
                      ],
                    ),
            );
          },
        );
      },
    );
  }
}
