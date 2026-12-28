import 'package:nexora/utils/unfocus_control.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/app/app_scroll_behavior.dart';
import 'package:nexora/app/app_shortcuts.dart';
import 'package:nexora/widgets/general/force_update_gate.dart';
import 'package:nexora/widgets/general/live_sync.dart';
import 'package:nexora/widgets/general/push_sync.dart';
import 'package:nexora/widgets/general/update_notice.dart';
import 'package:provider/provider.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/theme/theme_provider.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:toastification/toastification.dart';

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();

    return PushSync(
      child: LiveSync(
        child: ToastificationWrapper(
          child: MaterialApp(
            title: 'Nexora',
            scrollBehavior: const AppScrollBehavior(),
            debugShowCheckedModeBanner: false,
            navigatorKey: AppRoutes.navigatorKey,
            navigatorObservers: [ClearFocusObserver()],
            themeMode: themeProvider.themeMode,
            theme: AppTheme.lightTheme,
            themeAnimationCurve: Curves.easeInOut,
            themeAnimationDuration: const Duration(milliseconds: 400),
            darkTheme: AppTheme.darkTheme,
            initialRoute: AppRoutes.splash,
            routes: AppRoutes.routes,
            onGenerateRoute: AppRoutes.onGenerateRoute,
            builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
              // What a screen with no app bar of its own gets.
              value: AppTheme.statusBarStyle(Theme.of(context).brightness),
              child: _TextScaleOverride(
                child: _KeyboardAvoider(
                  // Above the navigator, so an outdated app shows no screen of it.
                  child: ForceUpdateGate(
                    child: AppShortcuts(
                      child: UpdateNotice(
                        child: child ?? const SizedBox.shrink(),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Pushes the whole app above the on-screen keyboard, in one place, instead
/// of every screen/modal/drawer/bottom sheet having to add its own
/// `MediaQuery.viewInsets.bottom` padding.
///
/// Sits above the [Navigator] (via [MaterialApp.builder]), so it covers
/// every route, dialog, bottom sheet, and drawer the app pushes — not just
/// the widget that happens to be focused. It consumes `viewInsets.bottom`
/// itself (as padding) and zeroes it out in the [MediaQuery] handed to
/// [child], so nested consumers — a `Scaffold`'s own
/// `resizeToAvoidBottomInset`, or a modal's now-unnecessary manual
/// `viewInsets.bottom` padding — see no keyboard inset left to react to and
/// don't double-compensate.
///
/// Applies [ThemeProvider.textScaler] app-wide, when the user has opted
/// into a custom font scale — otherwise leaves the platform's own text
/// scale setting untouched.
class _TextScaleOverride extends StatelessWidget {
  final Widget? child;

  const _TextScaleOverride({required this.child});

  @override
  Widget build(BuildContext context) {
    final textScaler = context.watch<ThemeProvider>().textScaler;
    if (textScaler == null) return child ?? const SizedBox.shrink();

    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: textScaler),
      child: child ?? const SizedBox.shrink(),
    );
  }
}

class _KeyboardAvoider extends StatelessWidget {
  final Widget? child;

  const _KeyboardAvoider({required this.child});

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final viewInsets = mediaQuery.viewInsets;

    return MediaQuery(
      data: mediaQuery.copyWith(
        viewInsets: EdgeInsets.only(
          left: viewInsets.left,
          top: viewInsets.top,
          right: viewInsets.right,
        ),
      ),

      /// Deliberately a plain [Padding], not an animated one — matching
      /// `Scaffold`'s own (non-animated) body resize. Widgets elsewhere that
      /// reposition themselves off a measured global position (e.g. the
      /// searchable dropdowns' overlay panels, which re-measure on
      /// `WidgetsBindingObserver.didChangeMetrics`) read that position the very
      /// next frame after the keyboard inset changes; an `AnimatedPadding` here
      /// would still be mid-animation at that point, so they'd measure a stale,
      /// pre-shift position every time. The keyboard's own native slide
      /// animation already makes the transition feel smooth regardless.
      child: Padding(
        padding: EdgeInsets.only(bottom: viewInsets.bottom),
        child: child,
      ),
    );
  }
}

class ClearFocusObserver extends NavigatorObserver {
  void _clearFocus() {
    // Removes focus from any active TextField; never from a scope.
    unfocusControl();
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    _clearFocus();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    _clearFocus();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    _clearFocus();
  }
}
