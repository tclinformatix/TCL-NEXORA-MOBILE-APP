import 'package:flutter/material.dart';

import '../../utils/common_primitives.dart';
import '../cards/outlined_cards.dart';
import '../loaders/skeleton/filters_list_skeleton_loader.dart';

/// Generic filter-drawer shell shared by all list screens: a header with a
/// close button, a scrollable body that shows a skeleton while filter
/// options (`utils`) are loading and an error card on failure, and an
/// optional "Reset Filters" action — the exact chrome every feature's
/// hand-rolled `_buildFilters()` used to repeat.
///
/// Callers only supply the actual filter fields (typically
/// [EntityFilterDropdown]s) as [children]; open it as a `Scaffold.endDrawer`
/// the same way `_buildFilters()` was used before. See
/// `lib/screens/attendance/new_utils_and_filter_doc.txt` for the convention
/// this consolidates and `workshifts_screen.dart` for a reference usage.
class FeatureFilterDrawer extends StatelessWidget {
  final String title;
  final double width;
  final double maxHeight;
  final DataUiStatus utilsStatus;
  final String? utilsError;
  final int skeletonItemCount;
  final List<Widget> children;
  final VoidCallback? onReset;
  final String resetLabel;

  const FeatureFilterDrawer({
    super.key,
    this.title = 'Filters',
    required this.width,
    required this.maxHeight,
    required this.utilsStatus,
    this.utilsError,
    this.skeletonItemCount = 3,
    required this.children,
    this.onReset,
    this.resetLabel = 'Reset Filters',
  });

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight, maxWidth: width),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DrawerHeader(
            padding: const EdgeInsetsGeometry.only(top: 30),
            child: Column(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Expanded(child: Text(title)),
                      IconButton(
                        onPressed: () => Scaffold.of(context).closeEndDrawer(),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Column(
                children: [
                  if (utilsStatus == DataUiStatus.loading) ...[
                    FiltersListSkeletonLoader(itemCount: skeletonItemCount),
                  ] else if (utilsStatus == DataUiStatus.error) ...[
                    OutlinedErrorCard(
                      title: 'Filter Data Error',
                      message: utilsError ?? 'Failed to load filter data',
                      isExpanded: true,
                    ),
                  ] else ...[
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 12,
                      children: children,
                    ),

                    if (onReset != null) ...[
                      const Divider(height: 40),
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: ElevatedButton(
                          onPressed: onReset,
                          child: Text(resetLabel),
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
