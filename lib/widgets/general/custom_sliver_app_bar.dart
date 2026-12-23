import 'package:flutter_auto_size_text/flutter_auto_size_text.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/screens/shell/app_shell_scope.dart';
import 'package:nexora/widgets/layout/master_detail_layout.dart';

class CustomSliverAppBar extends StatelessWidget {
  final Widget? leading;
  final String title;
  final String? subtitle;
  final PreferredSize? appBarBottomWidget;
  final List<Widget>? actions;
  final bool? floating;
  final bool? pinned;
  final bool? snap;
  final Color? backgroundColor;

  /// Whether scrolling can collapse the title row (leaving only [appBarBottomWidget]
  /// when pinned and floating). When false the bar keeps its full height
  /// (title row + bottom) and has nothing to scroll away, for screens whose body
  /// must not move the app bar (a canvas, say).
  final bool isTitleCollapsible;

  const CustomSliverAppBar({
    super.key,
    this.leading,
    required this.title,
    this.subtitle,
    this.actions,
    this.appBarBottomWidget,
    this.floating = true,
    this.pinned = false,
    this.snap = true,
    this.backgroundColor,
    this.isTitleCollapsible = true,
  });

  /// In the details pane of a list it closes the pane: there is no route of
  /// its own to go back from.
  Widget? _paneClose(BuildContext context) {
    final pane = DetailsPaneScope.maybeOf(context);
    if (pane == null) return null;
    return CloseButton(onPressed: pane.close);
  }

  /// A top-level screen on a wide window has no drawer button; when there is
  /// somewhere to go back to it leads with the shell's back instead.
  Widget? _shellBack(BuildContext context) {
    final scope = AppShellScope.maybeOf(context);
    if (scope == null || !scope.showBack) return null;
    return BackButton(onPressed: scope.onBack);
  }

  bool isTextMultiLine(BuildContext context, {required String text, required TextStyle textStyle, required double maxWidth}) {
    final textPainter = TextPainter(
      text: TextSpan(text: text, style: textStyle),
      textDirection: Directionality.of(context),
      maxLines: 1,
    )..layout(maxWidth: maxWidth);

    return textPainter.didExceedMaxLines;
  }

  @override
  Widget build(BuildContext context) {
    TextStyle? titleStyle = title.length > 18
        ? Theme.of(context).textTheme.titleSmall
        : title.length > 12 && title.length <= 18
        ? Theme.of(context).textTheme.titleMedium
        : Theme.of(context).textTheme.titleLarge;

    // TextStyle? titleStyle = Theme.of(context).textTheme.titleLarge;

    // if (actions != null) {
    //   switch (actions!.length) {
    //     case 0: break;
    //     case 1:
    //       titleStyle = titleStyle?.apply(fontSizeDelta: -2);
    //       break;
    //     case 2:
    //       titleStyle = titleStyle?.apply(fontSizeDelta: -4);
    //       break;
    //     default:
    //       titleStyle = titleStyle?.apply(fontSizeDelta: -6);
    //       break;
    //   }
    // }

    if (subtitle != null) {
      titleStyle = titleStyle?.copyWith(
        fontSize: titleStyle.fontSize?.clamp(12, 22),
      );
    }

    bool isTitleMultiline = false;
    bool isSubtitleMultiline = false;

    return SliverLayoutBuilder(
      builder: (context, constraints) {
        isTitleMultiline = isTextMultiLine(context, text: title, textStyle: titleStyle ?? Theme.of(context).textTheme.titleLarge!, maxWidth: constraints.crossAxisExtent);
        isSubtitleMultiline = subtitle != null && isTextMultiLine(context, text: subtitle!, textStyle: Theme.of(context).textTheme.labelLarge!, maxWidth: constraints.crossAxisExtent);

        final toolbarHeight = kToolbarHeight + (isTitleMultiline || isSubtitleMultiline ? 16 : 0);

        return SliverAppBar(
          elevation: 8,
          toolbarHeight: toolbarHeight,
          // A pinned, floating bar with a bottom shrinks to just the bottom;
          // asking it to stay as tall as the title row leaves it nothing to
          // collapse (expandedHeight is already title row + bottom).
          collapsedHeight: isTitleCollapsible ? null : toolbarHeight,
          shadowColor: Colors.black54,
          floating: floating ?? true,
          pinned: pinned ?? false,
          snap: snap ?? true,
          leading: leading ?? _paneClose(context) ?? _shellBack(context),
          automaticallyImplyLeading: DetailsPaneScope.maybeOf(context) == null,
          title: Container(
            padding: actions != null && actions!.isNotEmpty
                ? EdgeInsets.zero
                : const EdgeInsets.only(right: 20,),
            margin: const EdgeInsets.only(bottom: 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                AutoSizeText(
                  title,
                  style: Theme.of(context).textTheme.titleLarge,
                  maxLines: isTitleMultiline ? 2 : 1,
                ),
                // FittedBox(
                //   child: Text(
                //     title,
                //     style: Theme.of(context).textTheme.titleLarge,
                //   ),
                // ),

                // FittedBox(
                //   child:

                  AnimatedOpacity(
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeInOut,
                    opacity: subtitle != null ? 1 : 0,
                    child: subtitle != null ? AutoSizeText(
                      subtitle!,
                      style: Theme.of(context).textTheme.labelLarge,
                      maxLines: isTitleMultiline ? 1 : 2,
                    ) : null,
                  ),
                // ),
              ],
            ),
          ),
          titleSpacing: 0,
          actionsIconTheme: Theme.of(context).iconTheme.copyWith(size: 24),
          actions: actions,
          bottom: appBarBottomWidget,
          automaticallyImplyActions: false,
          backgroundColor: backgroundColor,
        );
      }
    );
  }
}
