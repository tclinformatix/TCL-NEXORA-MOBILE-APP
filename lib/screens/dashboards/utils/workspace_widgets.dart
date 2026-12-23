import 'package:material_ui/material_ui.dart';
import 'package:shimmer/shimmer.dart';

import '../../../providers/dashboardProviders/workspace_slice.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/layout/responsive_chart_row.dart';

/// The pace of the workspace: nothing on it moves faster than this.
const Duration kWorkspaceMotion = Duration(milliseconds: 420);
const Curve kWorkspaceCurve = Curves.easeInOutCubic;

/// Room under a tab's last card so a floating button never covers it.
const double kWorkspaceFabSpace = 96;

const double _kCardRadius = 18;

/// The card every section of the workspace sits in.
class WorkspaceCard extends StatelessWidget {
  final IconData? icon;
  final Color? iconColor;
  final String? title;
  final String? subtitle;
  final Widget? trailing;
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  const WorkspaceCard({
    super.key,
    this.icon,
    this.iconColor,
    this.title,
    this.subtitle,
    this.trailing,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = iconColor ?? AppTheme.primaryColor;
    final body = Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (title != null) ...[
            Row(
              children: [
                if (icon != null) ...[
                  IconBadge(icon: icon!, color: color),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title!,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (subtitle != null)
                        Text(subtitle!, style: theme.textTheme.labelLarge),
                    ],
                  ),
                ),
                ?trailing,
              ],
            ),
            const SizedBox(height: 12),
          ],
          child,
        ],
      ),
    );

    return Card(
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      elevation: 2,
      clipBehavior: Clip.antiAlias,
      shape: RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(_kCardRadius),
      ),
      child: onTap == null ? body : InkWell(onTap: onTap, child: body),
    );
  }
}

/// Cards side by side when the tab is wide enough for each to keep the phone
/// card's width, stacked in the same order when not. Measures the width it is
/// given, not the window, so the sidebar is accounted for. The cards keep their
/// own margins, which make the gap between them.
class WorkspaceCardRow extends StatelessWidget {
  final List<Widget> children;

  const WorkspaceCardRow({super.key, required this.children});

  /// A phone card's width with its margins (12 each side).
  static const double minCardWidth = 384;

  static bool sideBySide(double width) =>
      ResponsiveChartRow.columnsFor(
        width,
        minChildWidth: minCardWidth,
        spacing: 0,
      ) >=
      2;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (children.length < 2 || !sideBySide(constraints.maxWidth)) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: children,
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [for (final child in children) Expanded(child: child)],
        );
      },
    );
  }
}

class IconBadge extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;

  const IconBadge({
    super.key,
    required this.icon,
    required this.color,
    this.size = 34,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: ShapeDecoration(
        color: color.withAlpha(36),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(size * 0.32),
        ),
      ),
      child: Icon(icon, color: color, size: size * 0.55),
    );
  }
}

/// A tappable figure: label, value, and what it is out of. [selected] marks the
/// tile a list below is narrowed to.
class StatTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;
  final String? detail;
  final bool selected;
  final VoidCallback? onTap;

  const StatTile({
    super.key,
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    this.detail,
    this.selected = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final radius = BorderRadius.circular(14);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: AnimatedContainer(
          duration: kWorkspaceMotion,
          curve: kWorkspaceCurve,
          padding: const EdgeInsets.all(10),
          decoration: ShapeDecoration(
            color: color.withAlpha(selected ? 55 : 20),
            shape: RoundedSuperellipseBorder(
              borderRadius: radius,
              side: BorderSide(
                color: color.withAlpha(selected ? 220 : 60),
                width: selected ? 1.5 : 1,
              ),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Icon(icon, size: 16, color: color),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ),
              if (detail != null)
                Text(
                  detail!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// [tiles] in equal columns, each row as tall as its tallest tile, so large text
/// grows a row rather than overflowing a fixed aspect ratio. A last row that
/// isn't full spreads over the whole width.
class StatTileGrid extends StatelessWidget {
  final List<Widget> tiles;
  final int columns;
  final double spacing;

  const StatTileGrid({
    super.key,
    required this.tiles,
    this.columns = 2,
    this.spacing = 8,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      spacing: spacing,
      children: [
        for (var start = 0; start < tiles.length; start += columns)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: spacing,
              children: [
                for (final tile in tiles.skip(start).take(columns))
                  Expanded(child: tile),
              ],
            ),
          ),
      ],
    );
  }
}

/// A quiet line for "there is nothing here", with why.
class EmptyNote extends StatelessWidget {
  final IconData icon;
  final String message;

  const EmptyNote({super.key, required this.icon, required this.message});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Icon(icon, size: 22, color: theme.disabledColor),
          const SizedBox(width: 10),
          Expanded(child: Text(message, style: theme.textTheme.labelLarge)),
        ],
      ),
    );
  }
}

class NoticeBanner extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String message;

  const NoticeBanner({
    super.key,
    required this.icon,
    required this.color,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: ShapeDecoration(
        color: color.withAlpha(30),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(message, style: Theme.of(context).textTheme.labelLarge),
          ),
        ],
      ),
    );
  }
}

class SectionError extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const SectionError({super.key, required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          Icons.cloud_off_rounded,
          size: 30,
          color: AppTheme.dangerColor,
        ),
        const SizedBox(height: 8),
        Text(
          message,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.labelLarge,
        ),
        TextButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh_rounded, size: 18),
          label: const Text('Retry'),
        ),
      ],
    );
  }
}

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
              borderRadius: BorderRadius.circular(_kCardRadius),
            ),
          ),
        ),
      ),
    );
  }
}

/// A slice's skeleton, failure or content, cross-fading between them. A refresh
/// keeps the content and runs a thin line over it; a failed refresh says so
/// under it.
class SliceView<T> extends StatelessWidget {
  final WorkspaceSlice<T> slice;
  final VoidCallback onRetry;
  final double skeletonHeight;
  final Widget Function(BuildContext context, T data) builder;

  const SliceView({
    super.key,
    required this.slice,
    required this.onRetry,
    required this.builder,
    this.skeletonHeight = 140,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: slice,
      builder: (context, _) {
        final data = slice.data;
        final Widget child;
        if (data != null) {
          child = Column(
            key: const ValueKey('content'),
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              builder(context, data),
              if (slice.error != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                  child: NoticeBanner(
                    icon: Icons.sync_problem_rounded,
                    color: Colors.orange,
                    message: 'Not refreshed: ${slice.error}',
                  ),
                ),
            ],
          );
        } else if (slice.error != null) {
          child = WorkspaceCard(
            key: const ValueKey('error'),
            child: SectionError(message: slice.error!, onRetry: onRetry),
          );
        } else {
          child = SkeletonBlock(
            key: const ValueKey('skeleton'),
            height: skeletonHeight,
          );
        }
        return AnimatedSwitcher(
          duration: kWorkspaceMotion,
          switchInCurve: kWorkspaceCurve,
          switchOutCurve: kWorkspaceCurve,
          layoutBuilder: (current, previous) => Stack(
            alignment: Alignment.topCenter,
            children: [...previous, ?current],
          ),
          child: child,
        );
      },
    );
  }
}

/// The thin "reading it again" line a refreshing section shows.
class RefreshLine extends StatelessWidget {
  final bool visible;

  const RefreshLine({super.key, required this.visible});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 3,
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: kWorkspaceMotion,
        child: visible
            ? const LinearProgressIndicator(minHeight: 3)
            : const SizedBox.shrink(),
      ),
    );
  }
}

/// Fades and lifts its child into place when first shown; [order] staggers the
/// cards of a tab.
class EnterFade extends StatelessWidget {
  final int order;
  final Widget child;

  const EnterFade({super.key, this.order = 0, required this.child});

  @override
  Widget build(BuildContext context) {
    final delay = (order.clamp(0, 6)) * 80;
    final total = kWorkspaceMotion.inMilliseconds + delay;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(delay / total, 1, curve: Curves.easeOutCubic),
      child: child,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, (1 - value) * 18),
          child: child,
        ),
      ),
    );
  }
}

/// One tab of the workspace: pull to refresh, and a scroll view that remembers
/// where it was. [pinned] stays at the top while the rest scrolls under it.
class WorkspaceTabView extends StatelessWidget {
  final String storageKey;
  final Future<void> Function() onRefresh;
  final Widget? pinned;
  final double pinnedHeight;
  final List<Widget> slivers;
  final ScrollPhysics? physics;
  final double bottomSpace;

  const WorkspaceTabView({
    super.key,
    required this.storageKey,
    required this.onRefresh,
    required this.slivers,
    this.pinned,
    this.pinnedHeight = 56,
    this.physics,
    this.bottomSpace = kWorkspaceFabSpace,
  });

  @override
  Widget build(BuildContext context) {
    final scroll = RefreshIndicator(
      onRefresh: onRefresh,
      child: CustomScrollView(
        key: PageStorageKey(storageKey),
        physics: physics ?? const AlwaysScrollableScrollPhysics(),
        slivers: [
          const SliverToBoxAdapter(child: SizedBox(height: 6)),
          ...slivers,
          SliverToBoxAdapter(child: SizedBox(height: bottomSpace)),
        ],
      ),
    );
    if (pinned == null) return scroll;
    return Column(
      children: [
        Material(
          color: Theme.of(context).scaffoldBackgroundColor,
          elevation: 1,
          // Full width whatever it holds, or the page shows beside it.
          child: SizedBox(
            width: double.infinity,
            height: pinnedHeight,
            child: pinned,
          ),
        ),
        Expanded(child: scroll),
      ],
    );
  }
}

/// A sideways row of single-choice pills.
class ChoiceStrip<T> extends StatelessWidget {
  final List<T> values;
  final T selected;
  final String Function(T value) label;
  final ValueChanged<T> onSelected;
  final EdgeInsets padding;

  const ChoiceStrip({
    super.key,
    required this.values,
    required this.selected,
    required this.label,
    required this.onSelected,
    this.padding = const EdgeInsets.symmetric(horizontal: 12),
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: padding,
      child: Row(
        spacing: 8,
        children: [
          for (final value in values)
            ChoiceChip(
              label: Text(label(value)),
              selected: value == selected,
              showCheckmark: false,
              onSelected: (_) => onSelected(value),
            ),
        ],
      ),
    );
  }
}
