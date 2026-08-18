import 'package:flutter/material.dart';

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
  });

  @override
  Widget build(BuildContext context) {
    TextStyle? titleStyle = title.length > 18
        ? Theme.of(context).textTheme.titleSmall
        : title.length > 12 && title.length <= 18
        ? Theme.of(context).textTheme.titleMedium
        : Theme.of(context).textTheme.titleLarge;

    if (subtitle != null) {
      titleStyle = titleStyle?.copyWith(
        fontSize: titleStyle.fontSize?.clamp(14, 22),
      );
    }
    return SliverAppBar(
      floating: floating ?? true,
      pinned: pinned ?? false,
      snap: snap ?? true,
      leading: leading,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            style: titleStyle,
          ),

          // FittedBox(
          //   child:
            AnimatedOpacity(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut,
              opacity: subtitle != null ? 1 : 0,
              child: subtitle != null ? Text(
                subtitle!,
                style: Theme.of(context).textTheme.labelLarge,
                maxLines: 2,
              ) : null,
            ),
          // ),
        ],
      ),
      titleSpacing: 0,
      actionsIconTheme: Theme.of(context).iconTheme.copyWith(size: 24),
      actions: actions,
      bottom: appBarBottomWidget,
      automaticallyImplyActions: false,
      backgroundColor: backgroundColor,
    );
  }
}
