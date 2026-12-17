import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// KPI tiles in as few equal columns as keep a tile near 200 pixels or less.
///
/// [baseRatio] gives the least height of a tile (width over height, at the
/// normal text size). A row grows past it when a tile needs more, so a figure
/// is never cut off, whatever the screen, the window or the text size.
class KpiGrid extends StatelessWidget {
  static const double _maxTileWidth = 200;

  final double? spacing;
  final double? baseRatio;
  final List<Widget> tiles;

  const KpiGrid({
    super.key,
    this.spacing,
    this.baseRatio,
    required this.tiles,
  });

  @override
  Widget build(BuildContext context) {
    final gap = spacing ?? 10.0;
    final fontSizeRatio =
        16 /
        MediaQuery.textScalerOf(
          context,
        ).scale(Theme.of(context).textTheme.bodyMedium!.fontSize!);

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = math.max(
          1,
          (constraints.maxWidth / (_maxTileWidth + gap)).ceil(),
        );
        final width = math.max(
          0.0,
          (constraints.maxWidth - gap * (columns - 1)) / columns,
        );
        final minHeight = width / ((baseRatio ?? 1.4) * fontSizeRatio);

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: gap,
          children: [
            for (var start = 0; start < tiles.length; start += columns)
              IntrinsicHeight(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: gap,
                  children: [
                    for (final tile in tiles.skip(start).take(columns))
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          minWidth: width,
                          maxWidth: width,
                          minHeight: minHeight,
                        ),
                        child: tile,
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
