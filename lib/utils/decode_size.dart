import 'package:material_ui/material_ui.dart';

/// How many pixels to decode a picture to, for the size it is shown at.
///
/// A picture is held in memory at the size it is decoded to, not the size it
/// is drawn at: an uploaded 4000 x 3000 photo costs 48 MB in a 40 px avatar.
/// Pictures smaller than this are left as they are.
abstract final class DecodeSize {
  /// For a side the picture fits inside (`BoxFit.contain`).
  static int of(BuildContext context, double side) =>
      (side * MediaQuery.devicePixelRatioOf(context)).ceil();

  /// The width for a photo filling a square (`BoxFit.cover`). Half as much
  /// again, so that a landscape photo is still tall enough to fill it sharply.
  static int coverWidth(BuildContext context, double side) =>
      of(context, side * 1.5);
}
