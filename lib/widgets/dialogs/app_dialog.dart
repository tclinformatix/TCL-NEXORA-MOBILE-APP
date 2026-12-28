import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoDialogRoute;
import 'package:material_ui/material_ui.dart';

/// Shows an alert-shaped dialog (an [AlertDialog], `DeleteDialog` or
/// `ActionConfirmationDialog`) the way the platform does.
///
/// * Android, Linux, Windows: [showDialog], unchanged.
/// * iOS and macOS: a Cupertino dialog route (fades and scales in, the iOS
///   barrier colour). The body is the caller's own widget either way.
///
/// iOS alerts do not close when the barrier is tapped, so there the barrier
/// defaults to not dismissible. macOS is a desktop: clicking outside and Esc
/// close the dialog, as on Linux and Windows. Flutter only lets Esc close a
/// route whose barrier is dismissible. A caller's explicit
/// [barrierDismissible] always wins.
///
/// Flutter's own `showAdaptiveDialog` is not used: on iOS it neither keeps
/// the caller's themes nor adds a safe area, and both [showDialog] does.
///
/// Custom [Dialog] and [SimpleDialog] bodies keep [showDialog].
Future<T?> showAppDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool? barrierDismissible,
  Color? barrierColor,
  String? barrierLabel,
  bool useSafeArea = true,
  bool useRootNavigator = true,
  RouteSettings? routeSettings,
  Offset? anchorPoint,
  TraversalEdgeBehavior? traversalEdgeBehavior,
  bool? requestFocus,
  AnimationStyle? animationStyle,
}) {
  final platform = Theme.of(context).platform;
  switch (platform) {
    case TargetPlatform.android:
    case TargetPlatform.fuchsia:
    case TargetPlatform.linux:
    case TargetPlatform.windows:
      return showDialog<T>(
        context: context,
        builder: builder,
        barrierDismissible: barrierDismissible ?? true,
        barrierColor: barrierColor,
        barrierLabel: barrierLabel,
        useSafeArea: useSafeArea,
        useRootNavigator: useRootNavigator,
        routeSettings: routeSettings,
        anchorPoint: anchorPoint,
        traversalEdgeBehavior: traversalEdgeBehavior,
        requestFocus: requestFocus,
        animationStyle: animationStyle,
      );
    case TargetPlatform.iOS:
    case TargetPlatform.macOS:
      final navigator = Navigator.of(context, rootNavigator: useRootNavigator);
      final themes = InheritedTheme.capture(
        from: context,
        to: navigator.context,
      );
      return navigator.push<T>(
        CupertinoDialogRoute<T>(
          context: context,
          builder: (dialogContext) {
            final Widget body = Builder(builder: builder);
            return themes.wrap(useSafeArea ? SafeArea(child: body) : body);
          },
          barrierDismissible:
              barrierDismissible ?? platform == TargetPlatform.macOS,
          barrierColor: barrierColor,
          barrierLabel: barrierLabel,
          settings: routeSettings,
          anchorPoint: anchorPoint,
          requestFocus: requestFocus,
        ),
      );
  }
}
