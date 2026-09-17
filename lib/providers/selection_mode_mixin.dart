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
    if (initialId != null) _selectedIds.add(initialId);
    notifyListeners();
  }

  void exitSelectionMode() {
    _isSelectionMode = false;
    _selectedIds.clear();
    notifyListeners();
  }

  void toggleSelection(T id) {
    if (!_selectedIds.add(id)) _selectedIds.remove(id);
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
  }
}
