import 'package:material_ui/material_ui.dart';

/// One choice inside a [DetailsBarAction] that is itself a small menu.
class DetailsBarMenuEntry {
  final String label;
  final IconData? icon;
  final VoidCallback onSelected;

  const DetailsBarMenuEntry({
    required this.label,
    required this.onSelected,
    this.icon,
  });
}

/// An action of a details screen's app bar, described independently of how it
/// ends up drawn - [buildDetailsAppBarActions] decides that from how many
/// actions the bar has.
class DetailsBarAction {
  /// The tooltip when drawn as an icon, the menu text when folded into the
  /// overflow menu.
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final Color? color;

  /// The action is running: an icon shows a spinner, the overflow menu a
  /// disabled entry.
  final bool loading;

  /// Set when the action is itself a menu (which PDF to download, say). It is
  /// drawn as its own popup menu, or folded into the overflow menu as its
  /// entries.
  final List<DetailsBarMenuEntry>? menu;

  /// Stays an icon when the other actions fold into the overflow menu.
  final bool pinned;

  const DetailsBarAction({
    required this.label,
    required this.icon,
    this.onPressed,
    this.color,
    this.loading = false,
    this.menu,
    this.pinned = false,
  });
}

/// The `actions` of a details or list screen's app bar, for [signatories] (the icon that
/// opens the signatory modal) and the screen's other [actions].
///
/// How many there are decides how they are drawn, so a screen with many never
/// crowds the title out. With the default [overflowThreshold] of 3:
///  * more than 3, counting [signatories]: [signatories] and any
///    [DetailsBarAction.pinned] action stay icons and every other action moves
///    into one overflow menu;
///  * exactly 3: three icon buttons, at compact visual density;
///  * fewer: ordinary icon buttons.
///
/// [overflowThreshold] is how many actions may stay icons before the others fold
/// into the menu. A screen whose actions change with the record's state can pass
/// 0 so they are always in the menu and the bar never reshuffles.
List<Widget> buildDetailsAppBarActions({
  DetailsBarAction? signatories,
  List<DetailsBarAction> actions = const [],
  int overflowThreshold = 3,
}) {
  final total = actions.length + (signatories == null ? 0 : 1);
  final overflow = total > overflowThreshold;
  final density = total == 3 ? VisualDensity.compact : VisualDensity.standard;

  Widget compactIfNeeded(Widget child) => total == 3
      ? IconButtonTheme(
          data: IconButtonThemeData(
            style: IconButton.styleFrom(visualDensity: VisualDensity.compact),
          ),
          child: child,
        )
      : child;

  return [
    if (signatories != null) _iconAction(signatories, density, compactIfNeeded),
    if (overflow) ...[
      for (final action in actions)
        if (action.pinned) _iconAction(action, density, compactIfNeeded),
      _overflowMenu([
        for (final action in actions)
          if (!action.pinned) action,
      ]),
    ] else
      for (final action in actions)
        _iconAction(action, density, compactIfNeeded),
  ];
}

Widget _iconAction(
  DetailsBarAction action,
  VisualDensity density,
  Widget Function(Widget) wrap,
) {
  if (action.loading) {
    return const Padding(
      padding: EdgeInsets.all(12),
      child: SizedBox.square(
        dimension: 24,
        child: CircularProgressIndicator(strokeWidth: 2),
      ),
    );
  }

  final menu = action.menu;
  if (menu != null) {
    return wrap(
      PopupMenuButton<int>(
        tooltip: action.label,
        icon: Icon(action.icon, color: action.color),
        onSelected: (index) => menu[index].onSelected(),
        itemBuilder: (context) => [
          for (var i = 0; i < menu.length; i++)
            PopupMenuItem<int>(
              value: i,
              child: _MenuRow(icon: menu[i].icon, label: menu[i].label),
            ),
        ],
      ),
    );
  }

  return IconButton(
    tooltip: action.label,
    onPressed: action.onPressed,
    visualDensity: density,
    color: action.color,
    icon: Icon(action.icon),
  );
}

/// Every action as an entry of one menu; an action that is a menu contributes
/// its own entries.
Widget _overflowMenu(List<DetailsBarAction> actions) {
  final entries = <_OverflowEntry>[
    for (final action in actions)
      if (action.menu != null)
        for (final entry in action.menu!)
          _OverflowEntry(
            label: entry.label,
            icon: entry.icon ?? action.icon,
            onSelected: action.loading ? null : entry.onSelected,
          )
      else
        _OverflowEntry(
          label: action.loading ? '${action.label}…' : action.label,
          icon: action.icon,
          onSelected: action.loading ? null : action.onPressed,
        ),
  ];
  if (entries.isEmpty) return const SizedBox.shrink();

  return PopupMenuButton<int>(
    tooltip: 'More actions',
    onSelected: (index) => entries[index].onSelected?.call(),
    itemBuilder: (context) => [
      for (var i = 0; i < entries.length; i++)
        PopupMenuItem<int>(
          value: i,
          enabled: entries[i].onSelected != null,
          child: _MenuRow(icon: entries[i].icon, label: entries[i].label),
        ),
    ],
  );
}

class _OverflowEntry {
  final String label;
  final IconData icon;
  final VoidCallback? onSelected;

  const _OverflowEntry({
    required this.label,
    required this.icon,
    required this.onSelected,
  });
}

class _MenuRow extends StatelessWidget {
  final IconData? icon;
  final String label;

  const _MenuRow({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: 12,
      children: [
        if (icon != null) Icon(icon, size: 20),
        Flexible(child: Text(label)),
      ],
    );
  }
}
