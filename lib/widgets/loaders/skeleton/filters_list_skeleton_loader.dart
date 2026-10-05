import 'package:material_ui/material_ui.dart';
import 'package:shimmer/shimmer.dart';

class FiltersListSkeletonLoader extends StatelessWidget {
  final int itemCount;

  const FiltersListSkeletonLoader({super.key, required this.itemCount});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: List.generate(itemCount, (index) {
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: FilterSkeletonContainer(),
        );
      }),
    );
  }
}

class FilterSkeletonContainer extends StatelessWidget {
  const FilterSkeletonContainer({super.key});

  @override
  Widget build(BuildContext context) {
    return Material(
      shape: RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(10),
      ),
      child: Shimmer.fromColors(
        baseColor: Colors.grey.withAlpha(50),
        highlightColor: Colors.grey.withAlpha(120),
        child: Container(
          height: 50,
          width: double.infinity,
          decoration: ShapeDecoration(
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            color: Theme.of(context).colorScheme.surfaceContainerHigh,
          ),
        ),
      ),
    );
  }
}

