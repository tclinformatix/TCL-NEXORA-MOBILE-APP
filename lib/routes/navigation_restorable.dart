/// A provider whose list screen can get its filters back when back navigation
/// returns to it (see `AppNavigation.bindState`).
///
/// Opt-in per feature; the screen still runs `resetDataAndState()` first, so
/// data and permissions are always fresh and nothing carries between users.
/// Only what the user *chose* is carried over.
///
/// What to put in the snapshot: the user's choices as plain values (ids,
/// strings, enums, dates, a page number, a tab index), and at most the few
/// selected option objects a dropdown needs to show. Never rows or other loaded
/// data, and never a widget, `State`, `BuildContext`, controller or provider:
/// the snapshot is kept in the navigation history for as long as that entry
/// lives, and a stray reference would keep a whole disposed screen alive. Debug
/// builds assert on the obvious mistakes.
abstract interface class NavigationRestorable {
  /// The choices to remember, or null when there is nothing worth keeping (the
  /// screen never got as far as having filters).
  Map<String, Object?>? captureNavigationState();

  /// Applies a snapshot taken by [captureNavigationState]. Called straight
  /// after `resetDataAndState()` and before the first fetch, so it only sets
  /// fields; the fetch that follows uses them. A value that no longer fits
  /// (a company the user lost access to) is validated against the freshly
  /// loaded options by the provider, falling back to its normal default.
  void restoreNavigationState(Map<String, Object?> state);
}
