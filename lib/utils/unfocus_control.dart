import 'package:flutter/widgets.dart';

/// Takes focus off the focused control (a text field, a button) and leaves it
/// on that control's scope, so the keyboard still reaches the app shortcuts.
///
/// Unfocusing a scope instead hands focus to the scope above it. Repeated on
/// every navigation and drawer change, focus climbs past the app's Shortcuts
/// to the root scope, where Esc and every other key go unheard.
void unfocusControl() {
  final node = FocusManager.instance.primaryFocus;
  if (node != null && node is! FocusScopeNode) node.unfocus();
}
