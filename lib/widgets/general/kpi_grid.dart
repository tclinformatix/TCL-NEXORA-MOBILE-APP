import 'package:material_ui/material_ui.dart';

class KpiGrid extends StatelessWidget {
  final double? spacing;
  final double? baseRatio;
  final List<Widget> tiles;

  const KpiGrid({
    super.key,
    this.spacing,
    this.baseRatio,
    required this.tiles
  });

  @override
  Widget build(BuildContext context) {
    final displaySizeRatio = 2.875 / MediaQuery.of(context).devicePixelRatio;
    final fontSizeRatio = 16 / MediaQuery.of(context).textScaler.scale(
      Theme.of(context).textTheme.bodyMedium!.fontSize!,
    );
    return GridView(
      shrinkWrap: true,
      // A scroll view with no `padding` quietly applies the screen's safe-area
      // insets (status bar on top, gesture bar below) on its main axis. This
      // grid is embedded in a parent's layout, which already handles those.
      padding: EdgeInsets.zero,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 200,
        mainAxisSpacing: spacing ?? 10.0,
        crossAxisSpacing: spacing ?? 10.0,
        childAspectRatio: (baseRatio ?? 1.4) * displaySizeRatio * fontSizeRatio,
      ),
      children: tiles,
    );
  }
}