import 'package:flutter/material.dart';

import '../../utils/common_primitives.dart';
import '../cards/outlined_cards.dart';
import '../loaders/skeleton/filters_list_skeleton_loader.dart';

/// Modal-bottom-sheet counterpart to [FeatureFilterDrawer], for a paginated
/// list that lives inside a *tab* of a bigger screen rather than as its own
/// routed screen (see FEATURE_DEVELOPMENT_GUIDE.md's "List tab" pattern).
///
/// Each such tab is already its own nested `Scaffold` (for its own
/// FAB/pagination bar), so an end drawer would technically work but would
/// only ever be reachable via that tab's own `Scaffold.of(context)` — a
/// `Drawer` hanging off one tab of a screen reads oddly compared to a filter
/// icon on the tab's own search bar. Use [showFeatureFilterBottomSheet] to
/// present this instead. Same utils-status-driven skeleton/error/reset shell
/// as [FeatureFilterDrawer], just shown as a sheet capped to at most half the
/// screen height (it shrinks to fit when there are only one or two filters).
class FeatureFilterBottomSheet extends StatelessWidget {
  final String title;
  final DataUiStatus utilsStatus;
  final String? utilsError;
  final int skeletonItemCount;
  final List<Widget> children;
  final VoidCallback? onReset;
  final String resetLabel;

  const FeatureFilterBottomSheet({
    super.key,
    this.title = 'Filters',
    required this.utilsStatus,
    this.utilsError,
    this.skeletonItemCount = 3,
    required this.children,
    this.onReset,
    this.resetLabel = 'Reset Filters',
  });

  @override
  Widget build(BuildContext context) {
    final canReset =
        onReset != null &&
        utilsStatus != DataUiStatus.loading &&
        utilsStatus != DataUiStatus.error;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: Theme.of(context).dividerColor,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const Divider(height: 20),
          Flexible(
            child: SingleChildScrollView(
              child: utilsStatus == DataUiStatus.loading
                  ? FiltersListSkeletonLoader(itemCount: skeletonItemCount)
                  : utilsStatus == DataUiStatus.error
                  ? OutlinedErrorCard(
                      title: 'Filter Data Error',
                      message: utilsError ?? 'Failed to load filter data',
                      isExpanded: true,
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 12,
                      children: children,
                    ),
            ),
          ),
          if (canReset) ...[
            const SizedBox(height: 16),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: ElevatedButton(
                onPressed: onReset,
                child: Text(resetLabel),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Opens [builder] (typically returning a [FeatureFilterBottomSheet]) as a
/// modal bottom sheet capped to at most half the screen's height.
Future<T?> showFeatureFilterBottomSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    requestFocus: false,
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * 0.5,
    ),
    builder: builder,
  );
}
