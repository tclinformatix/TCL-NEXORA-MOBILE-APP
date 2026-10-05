import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:shimmer/shimmer.dart';

class AppShellDrawerSkeletonLoader extends StatelessWidget {
  const AppShellDrawerSkeletonLoader({super.key});

  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: Colors.grey.withAlpha(140),
      highlightColor: Colors.grey.withAlpha(50),
      child: Column(
        children: [
          for(int i = 0; i < 12; i++)...[
            ListTile(
              dense: true,
              visualDensity: VisualDensity.compact,
              leading: Icon(Icons.circle, size: 25, color: Colors.grey.withAlpha(127)),
              title: FractionallySizedBox(
                widthFactor: 0.4 + Random().nextDouble() * (0.8 - 0.4),
                alignment: Alignment.centerLeft,
                child: Container(
                  height: 20,
                  decoration: BoxDecoration(
                    color: Colors.grey.withAlpha(127),
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
