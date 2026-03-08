import 'package:flutter/material.dart';

class CustomSliverAppBar extends StatelessWidget {
  final String title;
  final PreferredSize? appBarBottomWidget;
  final List<Widget>? actions;
  final bool? floating;
  final bool? pinned;
  final bool? snap;

  const CustomSliverAppBar({
    super.key,
    required this.title,
    this.actions,
    this.appBarBottomWidget,
    this.floating = true,
    this.pinned = false,
    this.snap = true,
  });

  @override
  Widget build(BuildContext context) {
    return SliverAppBar(
      floating: floating ?? true,
      pinned: pinned ?? false,
      snap: snap ?? true,
      title: Text(
        title,
        style: title.length > 15
            ? Theme.of(context).textTheme.titleSmall
            : title.length > 10 && title.length <= 15
            ? Theme.of(context).textTheme.titleMedium
            : Theme.of(context).textTheme.titleLarge,
      ),
      titleSpacing: 0,
      actionsIconTheme: Theme.of(context).iconTheme.copyWith(size: 24),
      actions: actions,
      bottom: appBarBottomWidget,
      automaticallyImplyActions: false,
    );
  }
}
