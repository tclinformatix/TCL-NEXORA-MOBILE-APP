import 'package:material_ui/material_ui.dart';

import '../../theme/app_status_colors.dart';

import '../../providers/common/paged_list.dart';

/// Reads the next page of [list] as the user nears the end of the scroll view
/// in [child]. End that scroll view's slivers with a [PagedListFooter].
///
/// It looks again each time the list changes, not only when the user scrolls:
/// pages too short to fill the screen bring the next one by themselves. So
/// build it where the list's provider is watched. While a change is being saved
/// it draws a thin progress line at the top.
class InfiniteScroll extends StatefulWidget {
  final PagedList<Object?> list;
  final Widget child;

  const InfiniteScroll({super.key, required this.list, required this.child});

  @override
  State<InfiniteScroll> createState() => _InfiniteScrollState();
}

class _InfiniteScrollState extends State<InfiniteScroll> {
  /// How close to the end to start, in screens.
  static const double _screensAhead = 2;

  ScrollableState? _scrollable;

  @override
  void didUpdateWidget(InfiniteScroll oldWidget) {
    super.didUpdateWidget(oldWidget);
    _checkAfterFrame(measured: false);
  }

  bool _onScroll(int depth, BuildContext? context) {
    // Only the list itself, not a row that scrolls sideways or is nested.
    if (depth != 0 || context == null) return false;
    final scrollable = context.findAncestorStateOfType<ScrollableState>();
    if (scrollable == null ||
        axisDirectionToAxis(scrollable.axisDirection) != Axis.vertical) {
      return false;
    }
    _scrollable = scrollable;
    _checkAfterFrame(measured: true);
    return false;
  }

  /// Flutter does not measure the list again for rows added well below the
  /// screen, so the room left is only right after a scroll or a change of size
  /// ([measured]). Otherwise it would still look small and every page would be
  /// read at once; then only a list shorter than the screen goes on.
  void _checkAfterFrame({required bool measured}) {
    if (!widget.list.hasMore || widget.list.isLoadingMore) return;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        final scrollable = _scrollable;
        if (!mounted || scrollable == null || !scrollable.mounted) return;
        final position = scrollable.position;
        if (!position.hasContentDimensions) return;
        final near = measured
            ? position.extentAfter < position.viewportDimension * _screensAhead
            : position.maxScrollExtent <= 0;
        if (near) widget.list.loadMore();
      })
      ..ensureVisualUpdate();
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (n) => _onScroll(n.depth, n.context),
      child: NotificationListener<ScrollUpdateNotification>(
        onNotification: (n) => _onScroll(n.depth, n.context),
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            widget.child,
            if (widget.list.isSaving)
              Positioned(
                top: MediaQuery.paddingOf(context).top,
                left: 0,
                right: 0,
                child: const LinearProgressIndicator(minHeight: 3),
              ),
          ],
        ),
      ),
    );
  }
}

/// What comes after the rows of a [PagedList]: a spinner while the next page is
/// read, the reason and a Retry when that failed, or how many there are once all
/// are loaded.
class PagedListFooter extends StatelessWidget {
  final PagedList<Object?> list;

  /// Room below, to clear a floating action button.
  final double bottomPadding;

  /// How many rows to say were loaded, when not every item is one.
  final int? loadedCount;

  const PagedListFooter({
    super.key,
    required this.list,
    this.bottomPadding = 88,
    this.loadedCount,
  });

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(
      context,
    ).textTheme.labelMedium?.copyWith(
      color: context.statusColors.text(StatusTone.neutral),
    );
    final error = list.moreError;
    final loaded = loadedCount ?? list.items.length;
    return SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 12, 16, bottomPadding),
        child: Center(
          child: error != null
              ? Column(
                  children: [
                    Text(error, style: style, textAlign: TextAlign.center),
                    TextButton.icon(
                      onPressed: list.retryMore,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Retry'),
                    ),
                  ],
                )
              : list.hasMore
              ? SizedBox.square(
                  dimension: 24,
                  // Only while reading: this is laid out off screen too, where
                  // a spinner would keep the app drawing frames for nothing.
                  child: list.isLoadingMore
                      ? const CircularProgressIndicator(strokeWidth: 2.5)
                      : null,
                )
              : loaded == 0
              // The page's own empty message says it.
              ? null
              : Text('All $loaded loaded', style: style),
        ),
      ),
    );
  }
}
