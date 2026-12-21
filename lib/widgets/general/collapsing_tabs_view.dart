import 'package:material_ui/material_ui.dart';

import 'custom_sliver_app_bar.dart';

/// A details page of tabs whose app bar collapses as a tab scrolls down, until
/// only the tab headers are left, and comes back on scrolling up.
///
/// Each of [children] is a vertically scrolling tab (a `CustomScrollView` or a
/// list) and scrolls the header with it; give it no scroll controller of its
/// own. Put it in a `Scaffold`, under no `SafeArea` at the top: the app bar
/// pads for the status bar itself.
class CollapsingTabsView extends StatelessWidget {
  /// Null leaves the app bar to offer the drawer.
  final Widget? leading;
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final TabController controller;
  final List<Widget> tabs;
  final List<Widget> children;

  const CollapsingTabsView({
    super.key,
    this.leading,
    required this.title,
    this.subtitle,
    this.actions = const [],
    required this.controller,
    required this.tabs,
    required this.children,
  });

  @override
  Widget build(BuildContext context) => NestedScrollView(
    headerSliverBuilder: (context, innerBoxIsScrolled) => [
      CustomSliverAppBar(
        floating: true,
        pinned: true,
        leading: leading,
        title: title,
        subtitle: subtitle,
        actions: actions,
        appBarBottomWidget: PreferredSize(
          preferredSize: const Size.fromHeight(kToolbarHeight - 14),
          child: TabBar(
            controller: controller,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: tabs,
          ),
        ),
      ),
    ],
    body: SafeArea(
      top: false,
      child: TabBarView(controller: controller, children: children),
    ),
  );
}
