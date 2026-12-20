import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

/// How every scrollable in the app behaves, set once on [MaterialApp].
///
/// - A mouse can drag-scroll too, so horizontal strips (charts, chips, wide
///   tables) scroll on a desktop without a touchpad.
/// - On desktop a vertical list keeps its scrollbar on screen and the thumb
///   can be dragged.
/// - Inside a [NestedScrollView] every tab's list shares one controller, and
///   a draggable scrollbar on a shared controller trips Flutter's "attached
///   to more than one ScrollPosition" assert. Those lists get a thumb drawn
///   from scroll notifications only: it shows where you are, the wheel and
///   drag still scroll, but the thumb itself cannot be grabbed.
class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  /// Wide enough to grab with a mouse; Material's desktop default is 8 only
  /// while hovered.
  static const double _thickness = 8;

  @override
  Set<PointerDeviceKind> get dragDevices => const {
    PointerDeviceKind.touch,
    PointerDeviceKind.stylus,
    PointerDeviceKind.invertedStylus,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.unknown,
    PointerDeviceKind.mouse,
  };

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    if (axisDirectionToAxis(details.direction) == Axis.horizontal) {
      return child;
    }
    switch (getPlatform(context)) {
      case TargetPlatform.linux:
      case TargetPlatform.macOS:
      case TargetPlatform.windows:
        if (context.findAncestorWidgetOfExactType<NestedScrollView>() !=
            null) {
          return PrimaryScrollController.none(
            child: Scrollbar(
              thickness: _thickness,
              interactive: false,
              child: child,
            ),
          );
        }
        return Scrollbar(
          controller: details.controller,
          thickness: _thickness,
          thumbVisibility: true,
          interactive: true,
          child: child,
        );
      case TargetPlatform.android:
      case TargetPlatform.fuchsia:
      case TargetPlatform.iOS:
        return child;
    }
  }
}
