/// One top-level destination in the [NavigationHistory]: a route name plus
/// the arguments it was opened with, which is everything `AppRoutes.routes`
/// needs to rebuild the screen.
class HistoryEntry {
  const HistoryEntry(this.route, [this.arguments, this.state]);

  final String route;
  final Object? arguments;

  /// What the screen chose to remember when it was left (its filters, search
  /// text, page), handed back when back returns to it. Values only, never
  /// data, widgets or controllers. In memory like the rest of the history.
  /// Not part of the entry's identity: see [isSameAs].
  final Map<String, Object?>? state;

  /// Same route opened with equal arguments. Maps and lists are compared by
  /// content (the screens pass fresh `{'projectTypeId': 3}` literals each
  /// time); anything else by `==`. [state] is ignored.
  bool isSameAs(HistoryEntry other) =>
      route == other.route && _argsEqual(arguments, other.arguments);

  HistoryEntry withState(Map<String, Object?>? state) =>
      HistoryEntry(route, arguments, state);

  @override
  String toString() => 'HistoryEntry($route, $arguments)';
}

bool _argsEqual(Object? a, Object? b) {
  if (identical(a, b)) return true;
  if (a is Map && b is Map) {
    if (a.length != b.length) return false;
    for (final key in a.keys) {
      if (!b.containsKey(key) || !_argsEqual(a[key], b[key])) return false;
    }
    return true;
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!_argsEqual(a[i], b[i])) return false;
    }
    return true;
  }
  return a == b;
}

/// A bounded, chronological trail of the top-level destinations the user
/// visited, newest last. The newest entry is the screen currently shown.
///
/// Only destinations reached through the drawer (or another deliberate
/// "switch") are recorded. Pushes inside a feature (list → details → edit)
/// stay on the real Navigator stack and never appear here.
///
/// Pure Dart, no widgets: `AppNavigation` owns the Navigator side.
class NavigationHistory {
  NavigationHistory({this.maxEntries = 50}) : assert(maxEntries >= 2);

  /// The oldest entries are dropped beyond this many.
  final int maxEntries;

  final List<HistoryEntry> _entries = [];

  List<HistoryEntry> get entries => List.unmodifiable(_entries);

  int get length => _entries.length;

  HistoryEntry? get current => _entries.isEmpty ? null : _entries.last;

  /// Whether there is an earlier destination to go back to. When false, back
  /// should offer to exit the app.
  bool get canGoBack => _entries.length > 1;

  /// Forgets everything and starts over from [seed] (oldest first).
  void reset([List<HistoryEntry> seed = const []]) {
    _entries
      ..clear()
      ..addAll(seed);
    _trim();
  }

  /// Records a switch to [entry]. Returns false, changing nothing, when it is
  /// the destination already on top.
  bool push(HistoryEntry entry) {
    if (current?.isSameAs(entry) ?? false) return false;
    _entries.add(entry);
    _trim();
    return true;
  }

  /// Swaps the current destination for [entry], for a screen that finishes
  /// by handing over to another (a completed add form → the list), so back
  /// doesn't return to the finished form. If [entry] equals the destination
  /// beneath, the current one is simply dropped.
  void replaceCurrent(HistoryEntry entry) {
    if (_entries.isNotEmpty) _entries.removeLast();
    if (_entries.isNotEmpty && _entries.last.isSameAs(entry)) return;
    _entries.add(entry);
    _trim();
  }

  /// Stores [state] on the current entry, replacing what it had. Null clears.
  void saveCurrentState(Map<String, Object?>? state) {
    if (_entries.isEmpty) return;
    _entries[_entries.length - 1] = _entries.last.withState(state);
  }

  /// Drops the current destination and returns the one now on top, or null
  /// (changing nothing) when there is nothing to go back to.
  HistoryEntry? popBack() {
    if (!canGoBack) return null;
    _entries.removeLast();
    return _entries.last;
  }

  void _trim() {
    final excess = _entries.length - maxEntries;
    if (excess > 0) _entries.removeRange(0, excess);
  }
}
