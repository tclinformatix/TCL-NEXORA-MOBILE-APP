import 'package:material_ui/material_ui.dart';

import 'erp_widgets.dart';

/// One tab of an [ErpTabbedFormSheet].
class ErpFormTab {
  final String label;
  final IconData? icon;

  /// A count or mark on the tab (the number of lines, say).
  final String? badge;
  final List<Widget> children;

  const ErpFormTab({
    required this.label,
    required this.children,
    this.icon,
    this.badge,
  });
}

/// A large form split over tabs, in a sheet that is always as tall as the
/// window allows (so it does not jump in size as the form grows).
///
/// The tabs scroll on their own; the header, the tab bar and the bottom bar
/// (an optional [summary] and the submit button) stay in place. The owner gives
/// the [controller] so it can move to the tab that holds what a refused form
/// complains about.
class ErpTabbedFormSheet extends StatefulWidget {
  final IconData icon;
  final String title;
  final String submitLabel;
  final TabController controller;
  final List<ErpFormTab> tabs;
  final Future<bool> Function() onSubmit;
  final bool showSubmit;
  final String? confirmSaveOf;

  /// Buttons shown beside the close button (a help dialog, say).
  final List<Widget> headerActions;

  /// Shown above the submit button (running totals).
  final Widget? summary;

  const ErpTabbedFormSheet({
    super.key,
    required this.icon,
    required this.title,
    required this.submitLabel,
    required this.controller,
    required this.tabs,
    required this.onSubmit,
    this.showSubmit = true,
    this.confirmSaveOf,
    this.headerActions = const [],
    this.summary,
  });

  @override
  State<ErpTabbedFormSheet> createState() => _ErpTabbedFormSheetState();
}

class _ErpTabbedFormSheetState extends State<ErpTabbedFormSheet> {
  bool _saving = false;

  Future<void> _submit() async {
    final record = widget.confirmSaveOf;
    if (record != null && !await confirmErpSave(context, record)) return;
    if (!mounted) return;
    setState(() => _saving = true);
    final saved = await widget.onSubmit();
    if (!mounted) return;
    setState(() => _saving = false);
    if (saved) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final keyboard = MediaQuery.of(context).viewInsets.bottom;
          final height = constraints.hasBoundedHeight
              ? constraints.maxHeight
              : MediaQuery.sizeOf(context).height * 0.9;
          return SizedBox(
            height: height,
            child: Padding(
              padding: EdgeInsets.only(bottom: keyboard),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 4, 0),
                    child: Row(
                      children: [
                        Icon(widget.icon),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            widget.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                        ...widget.headerActions,
                        IconButton(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.close),
                          tooltip: 'Close',
                        ),
                      ],
                    ),
                  ),
                  TabBar(
                    controller: widget.controller,
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    labelStyle: theme.textTheme.bodyMedium?.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                    unselectedLabelStyle: theme.textTheme.bodyMedium?.copyWith(
                      fontSize: 13,
                    ),
                    tabs: [
                      for (final tab in widget.tabs)
                        Tab(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (tab.icon != null) ...[
                                Icon(tab.icon, size: 16),
                                const SizedBox(width: 6),
                              ],
                              Text(tab.label),
                              if (tab.badge != null) ...[
                                const SizedBox(width: 6),
                                _Badge(tab.badge!),
                              ],
                            ],
                          ),
                        ),
                    ],
                  ),
                  Divider(height: 1, color: theme.dividerColor),
                  Expanded(
                    child: TabBarView(
                      controller: widget.controller,
                      children: [
                        for (final tab in widget.tabs) _TabBody(tab: tab),
                      ],
                    ),
                  ),
                  if (widget.showSubmit)
                    DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border(
                          top: BorderSide(color: theme.dividerColor),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (widget.summary != null) ...[
                              widget.summary!,
                              const SizedBox(height: 8),
                            ],
                            ElevatedButton(
                              onPressed: _saving ? null : _submit,
                              child: _saving
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : Text(widget.submitLabel),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String text;

  const _Badge(this.text);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: scheme.primary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// A tab's content, kept alive so a field's state survives a swipe away.
class _TabBody extends StatefulWidget {
  final ErpFormTab tab;

  const _TabBody({required this.tab});

  @override
  State<_TabBody> createState() => _TabBodyState();
}

class _TabBodyState extends State<_TabBody> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        for (final child in widget.tab.children) ...[
          child,
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}
