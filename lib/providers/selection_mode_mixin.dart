import 'package:flutter/foundation.dart';

/// Reusable "selection mode for bulk actions" state, mixed into a list
/// screen's `ChangeNotifier` provider.
///
/// Pairs with `SelectionModeBar` + `BulkActionBar`
/// (`lib/widgets/general/selection_mode_widgets.dart`) for the UI half of
/// the pattern. A screen enters selection mode via [enterSelectionMode]
/// (long-press on a row, or a "Bulk <Action>" app-bar menu entry), toggles
/// individual rows with [toggleSelection], and drives a "Select All" /
/// "Deselect All" control with [selectableIds] + [selectAll] /
/// [deselectAll]. [T] is the selected items' id type (`int`, `String`, …).
///
/// A feature typically exposes its own `selectableIds` getter (e.g. only
/// rows whose status allows the bulk action) rather than "every loaded
/// row" — this mixin only owns the selection *set*, not which ids are
/// eligible.
mixin SelectionModeMixin<T> on ChangeNotifier {
  bool _isSelectionMode = false;
  final Set<T> _selectedIds = {};

  /// The row a Shift-click range starts from: the last row ticked or unticked
  /// one at a time, or the row that started selection mode.
  T? _rangeAnchor;
  T? get rangeAnchor => _rangeAnchor;

  bool get isSelectionMode => _isSelectionMode;
  Set<T> get selectedIds => _selectedIds;
  int get selectedCount => _selectedIds.length;
  bool get hasSelection => _selectedIds.isNotEmpty;

  bool isSelected(T id) => _selectedIds.contains(id);

  /// Enters selection mode, optionally pre-selecting [initialId] — the
  /// shape a long-press on a row takes. Calling this again while already
  /// in selection mode is a no-op beyond adding [initialId].
  void enterSelectionMode([T? initialId]) {
    _isSelectionMode = true;
    if (initialId != null) {
      _selectedIds.add(initialId);
      _rangeAnchor = initialId;
    }
    notifyListeners();
  }

  void exitSelectionMode() {
    _isSelectionMode = false;
    _selectedIds.clear();
    _rangeAnchor = null;
    notifyListeners();
  }

  void toggleSelection(T id) {
    if (!_selectedIds.add(id)) _selectedIds.remove(id);
    _rangeAnchor = id;
    notifyListeners();
  }

  /// Shift-click: ticks every selectable row of [items] (in list order) from
  /// [rangeAnchor] to [target], both included. Rows already ticked stay ticked
  /// and the anchor does not move, so a second Shift-click re-ranges from the
  /// same row. With no anchor in [items] (none yet, or it was filtered out)
  /// only [target] is ticked, and it becomes the anchor.
  ///
  /// [select] ticks one row; pass the provider's own per-row method when it
  /// keeps more than the id (say a map of the ticked rows). It is only called
  /// for rows [isSelectable] allows and that are not yet ticked.
  void selectRangeTo<I>(
    List<I> items,
    I target, {
    required T Function(I item) idOf,
    bool Function(I item)? isSelectable,
    void Function(I item)? select,
  }) {
    final targetIndex = items.indexOf(target);
    if (targetIndex < 0) return;
    final anchor = _rangeAnchor;
    final anchorIndex = anchor == null
        ? -1
        : items.indexWhere((item) => idOf(item) == anchor);
    final from = anchorIndex < 0 ? targetIndex : anchorIndex;
    final start = from < targetIndex ? from : targetIndex;
    final end = from < targetIndex ? targetIndex : from;
    for (var i = start; i <= end; i++) {
      final item = items[i];
      if (isSelectable != null && !isSelectable(item)) continue;
      if (_selectedIds.contains(idOf(item))) continue;
      if (select != null) {
        select(item);
      } else {
        _selectedIds.add(idOf(item));
      }
    }
    _rangeAnchor = anchorIndex < 0 ? idOf(target) : anchor;
    notifyListeners();
  }

  /// Replaces the current selection with every id in [ids] — the "Select
  /// All" action. Pass the feature's own eligible-ids list (e.g. only
  /// `APPROVED` rows), not necessarily every loaded row.
  void selectAll(Iterable<T> ids) {
    _selectedIds
      ..clear()
      ..addAll(ids);
    notifyListeners();
  }

  void deselectAll() {
    _selectedIds.clear();
    notifyListeners();
  }

  /// Resets selection-mode state without notifying — call from a
  /// provider's own `resetDataAndState()`.
  void resetSelectionMode() {
    _isSelectionMode = false;
    _selectedIds.clear();
    _rangeAnchor = null;
  }
}
