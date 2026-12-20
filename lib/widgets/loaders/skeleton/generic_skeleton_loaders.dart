import 'package:material_ui/material_ui.dart';
import 'package:shimmer/shimmer.dart';

/// [itemCount] placeholder cards. One shimmer runs over all of them: each
/// shimmer is an animation with its own layer, so one per card adds up.
class GenericSkeletonLoader extends StatelessWidget {
  final int itemCount;
  final double itemHeight;

  const GenericSkeletonLoader({super.key, required this.itemCount, required this.itemHeight});

  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: Colors.grey.withAlpha(140),
      highlightColor: Colors.grey.withAlpha(50),
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.only(top: 6),
            sliver: SliverList.builder(
              itemCount: itemCount,
              itemBuilder: (context, index) => Container(
                height: itemHeight,
                margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                decoration: ShapeDecoration(
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  color: Colors.grey.withAlpha(127),
                ),
              ),
            ),
          ),
        ],
      ),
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

