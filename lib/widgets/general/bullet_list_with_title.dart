import 'package:material_ui/material_ui.dart';

class BulletListWithTitle extends StatelessWidget {
  final List<String> items;
  final Color? color;
  final bool? isTitleSeparate;
  final double? indent;

  const BulletListWithTitle({
    super.key,
    required this.items,
    required this.color,
    this.isTitleSeparate,
    this.indent
  });

  @override
  Widget build(BuildContext context) {
    return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for(int i=0; i<items.length; i++)...[
            Builder(
              builder: (context) {
                List<String> parts = items[i].split(":");
                String? title;
                String? description;
                if(parts.length == 1) {
                  description = parts[0];
                }
                else {
                  title = parts[0];
                  description = parts[1];
                }
                return Padding(
                  padding: EdgeInsets.fromLTRB(indent ?? 0, 2, 0, 2),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Icon(Icons.circle, size: 6, color: color),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: RichText(
                          text: TextSpan(
                            text: "$title${isTitleSeparate == true ? "\n" : ": "}",
                            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              color: color,
                              fontWeight: FontWeight.bold,
                            ),
                            children: [
                              TextSpan(
                                text: description,
                                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                  color: color,
                                )
                              )
                            ]
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ],
    );
  }
}