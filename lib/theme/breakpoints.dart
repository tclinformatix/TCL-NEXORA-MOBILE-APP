import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// The Material 3 window size classes, by the width of the window in logical
/// pixels. Layouts pick their shape from these, never from the device type or
/// its pixel density.
enum WindowClass {
  /// Under 600: a phone, or a narrow window.
  compact,

  /// 600 to under 840: a tablet in portrait, a split screen, a small window.
  medium,

  /// 840 to under 1200: a tablet in landscape, a laptop window.
  expanded,

  /// 1200 and wider: a desktop window.
  large;

  static const double mediumMin = 600;
  static const double expandedMin = 840;
  static const double largeMin = 1200;

  static WindowClass of(double width) {
    if (width < mediumMin) return compact;
    if (width < expandedMin) return medium;
    if (width < largeMin) return expanded;
    return large;
  }

  bool operator >=(WindowClass other) => index >= other.index;
  bool operator <(WindowClass other) => index < other.index;
}

/// The widest the content of a page grows on a large window; it is centred
/// beyond that.
const double kContentMaxWidth = 1280;

/// The widest a sheet shown as a dialog grows (see `showAppSheet`).
const double kDialogMaxWidth = 720;

/// The width range of a confirmation dialog.
const double kConfirmDialogMinWidth = 320;
const double kConfirmDialogMaxWidth = 560;

/// The constraints of a dialog [width] wide at most, in a window of
/// [windowWidth]. With [fill], the dialog takes that whole width when the
/// window has room (forms and boxed content); otherwise it is at least
/// [kConfirmDialogMinWidth] and grows with its content. On a phone both come
/// down to the window less a 24-pixel margin each side.
BoxConstraints dialogConstraints(
  double windowWidth, {
  double width = kConfirmDialogMaxWidth,
  bool fill = false,
  double? maxHeight,
}) {
  final room = math.max(0.0, windowWidth - 48);
  final max = math.min(width, room);
  return BoxConstraints(
    minWidth: fill ? max : math.min(kConfirmDialogMinWidth, max),
    maxWidth: max,
    maxHeight: maxHeight ?? double.infinity,
  );
}

extension WindowClassContext on BuildContext {
  /// The size class of the window this widget is laid out in. Rebuilds only
  /// when the window's size changes.
  WindowClass get windowClass => WindowClass.of(MediaQuery.sizeOf(this).width);

  /// A phone-shaped window: drawer, bottom sheets.
  bool get isCompact => windowClass == WindowClass.compact;

  /// Anything wider than a phone: rail or sidebar, dialogs for sheets.
  bool get isWideLayout => windowClass >= WindowClass.medium;
}
