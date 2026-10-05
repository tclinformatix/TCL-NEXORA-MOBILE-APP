import 'package:material_ui/material_ui.dart';

class BulletList extends StatelessWidget {
  final List<String> items;
  final Color? color;
  final double? indent;

  const BulletList({super.key, required this.items, required this.color, this.indent});

  @override
  Widget build(BuildContext context) {
    return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: items.map((e) => Padding(
          padding: EdgeInsets.fromLTRB(indent ?? 0, 2, 0, 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Icon(Icons.circle, size: 6, color: color),
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(e, style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: color,
              ))),
            ],
          ),
        )).toList()
    );
  }
}