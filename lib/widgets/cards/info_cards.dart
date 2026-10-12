import 'package:material_ui/material_ui.dart';

class InfoCard extends StatelessWidget {
  final String info;
  final MaterialColor? color;
  final double? fontSize;
  const InfoCard({super.key, required this.info, this.color, this.fontSize});

  @override
  Widget build(BuildContext context) {
    final mainColor = color ?? Colors.teal;
    final resolvedColor = Theme.of(context).brightness == Brightness.dark ? mainColor.shade300 : mainColor.shade800;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: mainColor.withAlpha(40),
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