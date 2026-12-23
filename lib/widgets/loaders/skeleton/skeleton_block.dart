import 'package:material_ui/material_ui.dart';
import 'package:shimmer/shimmer.dart';

/// A shimmering block the size of what is coming.
class SkeletonBlock extends StatelessWidget {
  final double height;
  final EdgeInsets margin;

  const SkeletonBlock({
    super.key,
    this.height = 120,
    this.margin = const EdgeInsets.fromLTRB(12, 6, 12, 6),
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: margin,
      child: Shimmer.fromColors(
        baseColor: Colors.grey.withAlpha(90),
        highlightColor: Colors.grey.withAlpha(35),
        child: Container(
          width: double.infinity,
          height: height,
          decoration: ShapeDecoration(
            color: Colors.grey,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(18),
            ),
          ),
        ),
      ),
    );
  }
}
