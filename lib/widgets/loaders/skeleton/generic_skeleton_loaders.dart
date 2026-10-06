import 'package:material_ui/material_ui.dart';
import 'package:shimmer/shimmer.dart';

class GenericSkeletonLoader extends StatelessWidget {
  final int itemCount;
  final double itemHeight;
  final Widget? customItem;

  const GenericSkeletonLoader({super.key, required this.itemCount, required this.itemHeight, this.customItem});

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        SliverList.list(
          children: [
            const SizedBox(height: 6,),
            for (int i = 0; i < itemCount; i++) ...[
              if (customItem != null) customItem! else
                Card(
                  elevation: 0,
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                  child: Shimmer.fromColors(
                    baseColor: Colors.grey.withAlpha(140),
                    highlightColor: Colors.grey.withAlpha(50),
                    child: Container(
                      width: double.infinity,
                      height: itemHeight,
                      decoration: ShapeDecoration(
                        shape: RoundedSuperellipseBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        color: Colors.grey.withAlpha(127),
                      ),
                    ),
                  ),
                )
            ],
          ],
        ),
      ],
    );
  }
}

class SkeletonLoaderCard extends StatelessWidget {
  final double? height;
  final EdgeInsets? margin;
  const SkeletonLoaderCard({super.key, this.height, this.margin});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      shape: RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      margin: margin ?? const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      child: Shimmer.fromColors(
        baseColor: Colors.grey.withAlpha(140),
        highlightColor: Colors.grey.withAlpha(50),
        child: Container(
          width: double.infinity,
          height: height ?? 60,
          decoration: ShapeDecoration(
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            color: Colors.grey.withAlpha(127),
          ),
        ),
      ),
    );
  }
}

