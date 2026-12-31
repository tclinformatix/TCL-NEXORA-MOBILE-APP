import 'package:material_ui/material_ui.dart';

import '../../models/permission_models.dart';
import '../../providers/common/paged_list.dart';
import '../../utils/common_primitives.dart';
import '../general/collapsing_tabs_view.dart';
import '../general/text_item_display_widgets.dart';
import 'erp_record_page.dart';
import 'erp_widgets.dart';

/// One tab of an [ErpTabbedRecordPage]: its heading, what it scrolls, and the
/// floating button it has of its own.
class ErpRecordTab {
  /// Keeps the tab's scroll position; unique within the page.
  final String key;
  final String title;
  final IconData icon;

  /// What the tab scrolls, such as [erpCardsSliver] of its cards.
  final Widget sliver;
  final Widget? fab;

  /// What stays above the scroll, such as a search field.
  final Widget? header;

  /// The list to read the next page of as the tab nears its end.
  final PagedList<Object?>? paged;

  const ErpRecordTab({
    required this.key,
    required this.title,
    required this.icon,
    required this.sliver,
    this.fab,
    this.header,
    this.paged,
  });
}

/// A details page of tabs: it waits for the permission check and the record,
/// then shows [tabs] under an app bar, each pulling to refresh on its own.
///
/// [tabs] is read only once the record is there, and its length may not change
/// between builds; [tabCount] is that length.
class ErpTabbedRecordPage extends StatefulWidget {
  final String fallbackTitle;

  /// Null until the record has loaded.
  final String? title;
  final String? subtitle;

  final DataUiStatus permissionStatus;
  final bool canView;
  final PermissionCheckRequest viewPermission;
  final DataUiStatus status;
  final String? error;
  final VoidCallback onRetry;
  final Future<void> Function() onRefresh;
  final VoidCallback onBack;
  final List<Widget> appBarActions;
  final int tabCount;
  final List<ErpRecordTab> Function() tabs;

  const ErpTabbedRecordPage({
    super.key,
    required this.fallbackTitle,
    required this.title,
    this.subtitle,
    required this.permissionStatus,
    required this.canView,
    required this.viewPermission,
    required this.status,
    required this.error,
    required this.onRetry,
    required this.onRefresh,
    required this.onBack,
    this.appBarActions = const [],
    required this.tabCount,
    required this.tabs,
  });

  @override
  State<ErpTabbedRecordPage> createState() => _ErpTabbedRecordPageState();
}

class _ErpTabbedRecordPageState extends State<ErpTabbedRecordPage>
    with SingleTickerProviderStateMixin {
  late final TabController _controller = TabController(
    length: widget.tabCount,
    vsync: this,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.title;
    final guard = erpRecordGuard(
      fallbackTitle: widget.fallbackTitle,
      hasRecord: title != null,
      permissionStatus: widget.permissionStatus,
      canView: widget.canView,
      viewPermission: widget.viewPermission,
      status: widget.status,
      error: widget.error,
      onRetry: widget.onRetry,
      onBack: widget.onBack,
    );
    if (guard != null || title == null) return guard!;

    final tabs = widget.tabs();
    return Scaffold(
      body: SafeArea(
        top: false,
        child: CollapsingTabsView(
          leading: erpBackButton(widget.onBack),
          title: title,
          subtitle: widget.subtitle,
          actions: widget.appBarActions,
          controller: _controller,
          tabs: [
            for (final tab in tabs) TabHeader(title: tab.title, icon: tab.icon),
          ],
          children: [
            for (final tab in tabs)
              ErpDetailTab(
                storageKey: tab.key,
                onRefresh: widget.onRefresh,
                sliver: tab.sliver,
                fab: tab.fab,
                header: tab.header,
                paged: tab.paged,
              ),
          ],
        ),
      ),
    );
  }
}
