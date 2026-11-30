import 'package:material_ui/material_ui.dart';

class BulletList extends StatelessWidget {
  final List<String> items;
  final TextStyle? textStyle;
  final double? fontSize;
  final Color? color;
  final double? indent;

  const BulletList({super.key, required this.items, this.textStyle, this.fontSize, this.color, this.indent});

  @override
  Widget build(BuildContext context) {
    final displaySizeRatio = 2.875 / MediaQuery.of(context).devicePixelRatio;
    final fontSizeRatio = 16 / MediaQuery.of(context).textScaler.scale(
      Theme.of(context).textTheme.bodyMedium!.fontSize!,
    );
    final resolvedTextStyle = (textStyle ?? Theme.of(context).textTheme.labelLarge)?.copyWith(
      fontSize: fontSize,
      color: color,
    );
    final bulletSize = resolvedTextStyle!.apply(fontSizeFactor: 0.5).fontSize! * displaySizeRatio * (1/fontSizeRatio);
    return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: items.map((e) => Padding(
          padding: EdgeInsets.fromLTRB(indent ?? 0, 2, 0, 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.symmetric(vertical: 6 * (bulletSize/8)),
                child: Icon(
                  Icons.circle,
                  size: bulletSize,
                  color: color
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  e,
                  style: resolvedTextStyle,
                )
              ),
            ],
          ),
        )).toList()
    );
  }
}