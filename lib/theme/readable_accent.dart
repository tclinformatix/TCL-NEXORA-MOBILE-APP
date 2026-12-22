import 'package:material_ui/material_ui.dart';

/// The Material accents too dark to read on the dark theme's surfaces
/// (under 3:1 on #141A21 / #202831), mapped to the 300 shade, which clears
/// 4:1 on both. The others already read well there and are returned as given.
final Map<int, Color> _darkLifts = {
  Colors.indigo.toARGB32(): Colors.indigo.shade300,
  Colors.purple.toARGB32(): Colors.purple.shade300,
  Colors.deepPurple.toARGB32(): Colors.deepPurple.shade300,
};

/// [color] as it should be drawn on the current theme's surfaces.
Color readableAccent(BuildContext context, Color color) =>
    Theme.of(context).brightness == Brightness.dark
    ? _darkLifts[color.toARGB32()] ?? color
    : color;
