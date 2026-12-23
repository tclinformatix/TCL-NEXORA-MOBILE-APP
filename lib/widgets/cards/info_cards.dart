import 'package:material_ui/material_ui.dart';

import '../../theme/app_status_colors.dart';

class InfoCard extends StatelessWidget {
  final String info;
  /// Any hue; it is made readable on the current theme. Defaults to info.
  final Color? color;
  final double? fontSize;
  const InfoCard({super.key, required this.info, this.color, this.fontSize});

  @override
  Widget build(BuildContext context) {
    final palette = context.statusColors;
    final resolvedColor = color == null
        ? palette.text(StatusTone.info)
        : palette.readable(color!);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: palette.tint(resolvedColor),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: fontSize != null ? fontSize!+4 : 20,
            color: resolvedColor
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              info,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: resolvedColor,
                fontSize: fontSize,
                fontWeight: FontWeight.bold,
              ),
            ),
          )
        ],
      ),
    );
  }
}