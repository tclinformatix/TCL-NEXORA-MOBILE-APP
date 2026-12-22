import 'package:fading_edge_scrollview/fading_edge_scrollview.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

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
class FeatureFilterBottomSheet extends StatefulWidget {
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
  State<FeatureFilterBottomSheet> createState() => _FeatureFilterBottomSheet2State();
}

class _FeatureFilterBottomSheet2State extends State<FeatureFilterBottomSheet> {
  final _controller = ScrollController();

  @override
  void dispose() {
    super.dispose();
    _controller.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canReset =
        widget.onReset != null &&
            widget.utilsStatus != DataUiStatus.loading &&
            widget.utilsStatus != DataUiStatus.error;

    return Padding(
      padding: EdgeInsets.only(
        left: 16, top: 10, right: 16,
        bottom: MediaQuery.paddingOf(context).bottom + 6
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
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
                  widget.title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),

          const Divider(height: 8,),
          const SizedBox(height: 8,),

          Flexible(
            child: FadingEdgeScrollView.fromSingleChildScrollView(
              child: SingleChildScrollView(
                controller: _controller,
                child: widget.utilsStatus == DataUiStatus.loading
                    ? FiltersListSkeletonLoader(itemCount: widget.skeletonItemCount)
                    : widget.utilsStatus == DataUiStatus.error
                    ? OutlinedErrorCard(
                  title: 'Filter Data Error',
                  message: widget.utilsError ?? 'Failed to load filter data',
                  isExpanded: true,
                )
                    : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 12,
                  children: widget.children,
                ),
              ),
            ),
          ),
          if (canReset) ...[
            const SizedBox(height: 16),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: ElevatedButton(
                onPressed: widget.onReset,
                child: Text(widget.resetLabel),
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
  return showAppSheet<T>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    requestFocus: false,
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * 0.55,
    ),
    builder: builder,
  );
}
