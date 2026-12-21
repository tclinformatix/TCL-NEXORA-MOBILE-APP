import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

/// Makes the text of a details page selectable and copyable with a mouse on
/// desktop. `AppRoutes.routes` wraps every details route in it, so no screen
/// adds its own.
///
/// Desktop only. On a phone a long-press on text would start a selection
/// instead of the row actions that long-press means everywhere else in the
/// app.
///
/// Inside it a mouse drag selects text instead of scrolling (the app lets a
/// mouse drag scroll everywhere else, see `AppScrollBehavior`): the two would
/// fight for the same gesture, and the vertical scroll would win. The wheel,
/// the scrollbar, the trackpad and Shift+wheel still scroll.
class DetailsSelectionArea extends StatelessWidget {
  final Widget child;

  const DetailsSelectionArea({super.key, required this.child});

  /// Platforms that get the selection area.
  static bool appliesTo(TargetPlatform platform) => switch (platform) {
    TargetPlatform.linux ||
    TargetPlatform.macOS ||
    TargetPlatform.windows => true,
    TargetPlatform.android ||
    TargetPlatform.iOS ||
    TargetPlatform.fuchsia => false,
  };

  @override
  Widget build(BuildContext context) {
    if (!appliesTo(Theme.of(context).platform)) return child;
    final behavior = ScrollConfiguration.of(context);
    return SelectionArea(
      child: ScrollConfiguration(
        behavior: behavior.copyWith(
          dragDevices: {...behavior.dragDevices}
            ..remove(PointerDeviceKind.mouse),
        ),
        child: child,
      ),
    );
  }
}
