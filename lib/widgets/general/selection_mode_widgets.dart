import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/breakpoints.dart';

/// Leading inset before the checkbox in both [SelectionModeBar] and
/// [SelectableListItem], so the "Select All" checkbox and every row's own
/// checkbox land in the same vertical column. Change this in one place if
/// the app's overall side padding convention (currently 16) ever changes.
const double selectionModeLeadingInset = 16;

/// The height of [SelectionModeBar]: its text button's touch target.
const double selectionModeBarHeight = 48;

/// The height of what a list screen pins under its app bar's title: the search
/// field, and the [SelectionModeBar] while [selecting]. The field then keeps
/// 4 below it instead of 8.
double listHeaderHeight({required bool selecting}) =>
    kToolbarHeight + 6 + (selecting ? selectionModeBarHeight - 4 : 0);

/// The extra row a list screen adds under its search field (inside the
/// `appbarBottomWidget`'s `PreferredSize`) while in selection mode — a
/// "Select All"/"Deselect All" checkbox on the left, a running count, and a
/// Cancel button on the right.
///
/// Pairs with `SelectionModeMixin` (`lib/providers/selection_mode_mixin.dart`)
/// and `SelectableListItem`/`BulkActionBar` below. See
/// `salary_advance_management.dart` for the reference wiring (long-press +
/// an app-bar "Bulk …" menu entry both call `enterSelectionMode`).
class SelectionModeBar extends StatelessWidget {
  final int selectedCount;
  final int selectableCount;

  /// Whether everything selectable is ticked. Pass it when ticks can be on rows
  /// outside the list shown, where comparing the two counts proves nothing.
  final bool? allSelected;
  final VoidCallback onToggleSelectAll;
  final VoidCallback onCancel;

  const SelectionModeBar({
    super.key,
    required this.selectedCount,
    required this.selectableCount,
    this.allSelected,
    required this.onToggleSelectAll,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final allSelected =
        this.allSelected ??
        (selectableCount > 0 && selectedCount >= selectableCount);

    return Container(
      height: selectionModeBarHeight,
      padding: const EdgeInsets.only(
        left: selectionModeLeadingInset,
        right: 16,
      ),
      child: Row(
        children: [
          Checkbox(
            value: allSelected,
            tristate: selectedCount > 0 && !allSelected,
            onChanged: selectableCount == 0 ? null : (_) => onToggleSelectAll(),
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            visualDensity: VisualDensity.compact,
          ),
          GestureDetector(
            onTap: selectableCount == 0 ? null : onToggleSelectAll,
            child: Text(
              allSelected ? 'Deselect All' : 'Select All',
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
          const Spacer(),
          Text(
            '$selectedCount selected',
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(width: 8),
          TextButton(onPressed: onCancel, child: const Text('Cancel')),
        ],
      ),
    );
  }
}

/// Wraps any list-item widget (`Card`, `ListTile`, whatever) so it can take
/// part in selection mode without that widget needing to know selection
/// mode exists. The checkbox is rendered *outside* [child] — to its left,
/// starting at the same [selectionModeLeadingInset] as
/// [SelectionModeBar]'s own "Select All" checkbox, so the two line up in
/// one column — rather than being threaded into the child's own layout.
///
/// This is a pure UI wrapper: it has no opinion on which rows are eligible
/// for the bulk action. Pass the feature's own eligibility check as
/// [isSelectable] (e.g. "only `APPROVED` rows" for Salary Advance's bulk
/// disburse) — an ineligible row's checkbox disables itself and [child]
/// dims slightly once selection mode is active, but [onLongPress] is still
/// called (so the feature can, for example, toast "only approved rows can
/// be selected" instead of the press silently doing nothing).
///
/// [child] should drop whatever horizontal margin it used to own itself —
/// this widget's [padding] now provides it — but keep its own vertical
/// margin between rows. [padding] only insets the *visible* checkbox+child
/// row; the ink splash itself still reaches both screen edges, since it's
/// painted by the outer, unpadded `InkWell`.
///
/// With a mouse and keyboard:
/// - a right-click does what a long-press does ([onLongPress]);
/// - outside selection mode, a Ctrl-, Cmd- or Shift-click also does that, so
///   it starts selection mode the way a file manager would;
/// - in selection mode a Ctrl- or Cmd-click toggles the row (as a plain
///   click does), and a Shift-click calls [onRangeSelect] to tick every row
///   from the last one toggled to this one. Without [onRangeSelect] it
///   toggles the row.
class SelectableListItem extends StatelessWidget {
  final Widget child;
  final bool isSelectionMode;
  final bool isSelected;
  final bool isSelectable;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onToggleSelected;

  /// Shift-click in selection mode. Wire it to the provider's
  /// `selectRangeTo` (see `SelectionModeMixin`).
  final VoidCallback? onRangeSelect;
  final EdgeInsetsGeometry padding;

  const SelectableListItem({
    super.key,
    required this.child,
    this.isSelectionMode = false,
    this.isSelected = false,
    this.isSelectable = true,
    this.onTap,
    this.onLongPress,
    this.onToggleSelected,
    this.onRangeSelect,
    this.padding = const EdgeInsets.only(
      left: selectionModeLeadingInset,
      right: 16,
    ),
  });

  VoidCallback? get _tapAction {
    if (!isSelectionMode) return onTap;
    return isSelectable ? onToggleSelected : null;
  }

  /// What a primary click does once the held modifier keys are known. Read at
  /// tap time, not build time: the keys change without a rebuild.
  void _handleTap() {
    final keys = HardwareKeyboard.instance;
    final shift = keys.isShiftPressed;
    final toggleKey = keys.isControlPressed || keys.isMetaPressed;
    if (!isSelectionMode && (shift || toggleKey) && onLongPress != null) {
      onLongPress!();
      return;
    }
    if (isSelectionMode && shift && !toggleKey && onRangeSelect != null) {
      if (isSelectable) onRangeSelect!();
      return;
    }
    _tapAction?.call();
  }

  @override
  Widget build(BuildContext context) {
    final tapAction = _tapAction;
    // InkWell is the outermost widget — full edge-to-edge screen width, no
    // padding — so its splash reaches both screen edges. [padding] moves
    // *inside* it, insetting only the visible checkbox+child row, not the
    // ink itself. (Putting Padding outside InkWell, as before, shrinks the
    // InkWell's own box to the padded-in size and crops the splash to
    // match — the fix is ordering, not padding value.)
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onLongPress: onLongPress,
        onSecondaryTapUp: onLongPress == null ? null : (_) => onLongPress!(),
        // A modified click can start selection mode on a row whose plain
        // click does nothing, so the tap stays live whenever either does.
        onTap: tapAction == null && onLongPress == null ? null : _handleTap,
        child: Padding(
          padding: padding,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // The checkbox column grows in (and shrinks out) rather than
              // popping, so the row's content slides over instead of jumping.
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, animation) => SizeTransition(
                  sizeFactor: animation,
                  axis: Axis.horizontal,
                  alignment: Alignment.centerLeft,
                  child: FadeTransition(opacity: animation, child: child),
                ),
                layoutBuilder: (current, previous) => Stack(
                  alignment: Alignment.centerLeft,
                  children: [...previous, ?current],
                ),
                child: isSelectionMode
                    ? Checkbox(
                        key: const ValueKey('selection-checkbox'),
                        value: isSelected,
                        onChanged: isSelectable
                            ? (_) => onToggleSelected?.call()
                            : null,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.compact,
                      )
                    : const SizedBox.shrink(key: ValueKey('no-checkbox')),
              ),
              Expanded(
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 150),
                  opacity: isSelectionMode && !isSelectable ? 0.5 : 1,
                  child: child,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Replaces a list screen's `floatingActionButton` while in selection mode
/// — a full-width-ish row of bulk-action buttons (e.g. "Disburse
/// Selected"), per the "screenSize.width - 36" spec (the screen already
/// pads 16 either side; the FAB's own default end-float margin accounts
/// for the rest). Pass 2+ [actions] once a feature grows more than one
/// bulk action; each gets equal width via `Expanded`.
class BulkActionBar extends StatelessWidget {
  final List<Widget> actions;

  const BulkActionBar({super.key, required this.actions});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: math.min(
        MediaQuery.sizeOf(context).width - 36,
        kConfirmDialogMaxWidth,
      ),
      child: Row(
        spacing: 12,
        children: [for (final action in actions) Expanded(child: action)],
      ),
    );
  }
}
