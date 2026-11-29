import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../widgets/general/custom_sliver_app_bar.dart';

/// A header that never moves over tabs that get exactly the room left under it,
/// so only a tab's own list scrolls: its search field, switches and apply bar
/// stay where they are.
class PermissionTabsView extends StatelessWidget {
  /// Null leaves the app bar to offer the drawer.
  final Widget? leading;
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final TabController controller;
  final List<Widget> tabs;
  final List<Widget> children;

  const PermissionTabsView({
    super.key,
    this.leading,
    required this.title,
    this.subtitle,
    required this.actions,
    required this.controller,
    required this.tabs,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      // Left to the tabs' lists.
      primary: false,
      physics: const NeverScrollableScrollPhysics(),
      slivers: [
        CustomSliverAppBar(
          floating: false,
          snap: false,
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
        // Exactly the height left, not `SliverFillRemaining`: that keeps a
        // scroll range which focusing a field could still move.
        SliverLayoutBuilder(
          builder: (context, constraints) => SliverToBoxAdapter(
            child: SizedBox(
              height: math.max(
                0,
                constraints.viewportMainAxisExtent -
                    constraints.precedingScrollExtent,
              ),
              child: TabBarView(controller: controller, children: children),
            ),
          ),
        ),
      ],
    );
  }
}

/// A pushed details page built on [PermissionTabsView].
class PermissionDetailsScaffold extends StatelessWidget {
  final Widget leading;
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final TabController controller;
  final List<Widget> tabs;
  final List<Widget> children;

  const PermissionDetailsScaffold({
    super.key,
    required this.leading,
    required this.title,
    this.subtitle,
    required this.actions,
    required this.controller,
    required this.tabs,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: PermissionTabsView(
          leading: leading,
          title: title,
          subtitle: subtitle,
          actions: actions,
          controller: controller,
          tabs: tabs,
          children: children,
        ),
      ),
    );
  }
}
