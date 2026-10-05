import 'package:material_ui/material_ui.dart';

class NumberedList extends StatelessWidget {
  final List<String> items;
  final Color? color;
  final double? indent;

  const NumberedList({super.key, required this.items, required this.color, this.indent});

  @override
  Widget build(BuildContext context) {
    TextStyle? textStyle = Theme.of(context).textTheme.labelLarge?.copyWith(
      color: color,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (int i = 0; i < items.length; i++) ...[
          Padding(
            padding: EdgeInsets.fromLTRB(indent ?? 0, 2, 0, 2),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${i + 1}.',
                  style: textStyle,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    items[i],
                    style: textStyle,
                  ),
                ),
              ],
            ),
          ),
        ],
      ]
    );
  }
}