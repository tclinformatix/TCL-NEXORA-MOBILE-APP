import 'package:material_ui/material_ui.dart';

/// What [AppShell] tells the app bars inside it. On a wide window there is no
/// drawer button, so a top-level screen with somewhere to go back to gets a
/// back arrow that runs the shell's own back (unsaved-changes check included).
class AppShellScope extends InheritedWidget {
  /// Whether the screen's app bar should lead with a back arrow.
  final bool showBack;

  /// The shell's back: what the system back button does on this screen.
  final VoidCallback onBack;

  const AppShellScope({
    super.key,
    required this.showBack,
    required this.onBack,
    required super.child,
  });

  static AppShellScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppShellScope>();

  @override
  bool updateShouldNotify(AppShellScope oldWidget) =>
      showBack != oldWidget.showBack || onBack != oldWidget.onBack;
}
