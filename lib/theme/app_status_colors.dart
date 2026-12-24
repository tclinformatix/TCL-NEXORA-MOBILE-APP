import 'package:material_ui/material_ui.dart';

import 'app_theme.dart';

/// What a status means, independent of the colour used to draw it.
enum StatusTone { success, warning, danger, info, neutral, accent }

/// Hues for categories with no status meaning; see [AppStatusColors.hue].
enum AccentHue {
  teal,
  cyan,
  amber,
  lightBlue,
  purple,
  deepPurple,
  pink,
  brown,
  deepOrange,
  indigo,
}

/// WCAG contrast ratio between two opaque colours (1 to 21).
double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

/// Status and accent colours that stay readable on one theme's surfaces.
///
/// Colours are never hand-picked per theme: [readable] keeps a colour's hue
/// and moves its lightness (darker on light themes, lighter on dark ones)
/// until it clears [textContrast] on every surface and on its own [fill].
/// So `Colors.green` and `Colors.teal` still look different from each other,
/// on both themes, and both can be read.
@immutable
class AppStatusColors extends ThemeExtension<AppStatusColors> {
  const AppStatusColors._(this.brightness, this.surfaces);

  /// For [AppTheme.lightTheme]: scaffold, cards and sheets.
  static const AppStatusColors light = AppStatusColors._(Brightness.light, [
    AppTheme.primaryBackgroundColor,
    AppTheme.secondaryBackgroundColor,
    AppTheme.tertiaryBackgroundColor,
  ]);

  /// For [AppTheme.darkTheme]: scaffold, cards and sheets.
  static const AppStatusColors dark = AppStatusColors._(Brightness.dark, [
    AppTheme.primaryBackgroundColorDark,
    AppTheme.secondaryBackgroundColorDark,
    AppTheme.tertiaryBackgroundColorDark,
  ]);

  static AppStatusColors forBrightness(Brightness b) =>
      b == Brightness.dark ? dark : light;

  /// Minimum contrast for text (WCAG AA, normal size).
  static const double textContrast = 4.5;

  /// Minimum contrast for chart marks, icons and borders (WCAG 1.4.11).
  static const double graphicContrast = 3.0;

  final Brightness brightness;

  /// The surfaces text in this theme is drawn on.
  final List<Color> surfaces;

  bool get isDark => brightness == Brightness.dark;

  /// Cache key: instances with the same brightness and surfaces share results.
  int get _key => Object.hash(brightness, Object.hashAll(surfaces));

  /// The base hue of each tone, before it is made readable.
  static const Map<StatusTone, Color> _toneBase = {
    StatusTone.success: Colors.green,
    StatusTone.warning: Colors.orange,
    StatusTone.danger: AppTheme.dangerColor,
    StatusTone.info: Colors.blue,
    StatusTone.neutral: Colors.blueGrey,
    StatusTone.accent: AppTheme.primaryColor,
  };

  /// The categorical hues for charts and legends, in order.
  static const List<Color> _seriesBase = [
    AppTheme.primaryColor,
    Colors.blue,
    Colors.green,
    Colors.orange,
    AppTheme.dangerColor,
    Colors.teal,
    Colors.purple,
    Colors.amber,
  ];

  /// The raw hue of [tone], before it is made readable. For code with no
  /// theme at hand (helpers that return a colour later resolved by a chip,
  /// toasts drawn by the platform). Never draw text in it directly.
  static Color base(StatusTone tone) => _toneBase[tone]!;

  /// The raw colour of [hue]: for categories that must look different but
  /// carry no status (calendar event kinds, leave policies, quick actions).
  /// Like [base], resolve it with [readable] or [readableGraphic] before
  /// drawing text or marks in it.
  static Color hue(AccentHue hue) => _hueBase[hue]!;

  static const Map<AccentHue, Color> _hueBase = {
    AccentHue.teal: Colors.teal,
    AccentHue.cyan: Colors.cyan,
    AccentHue.amber: Colors.amber,
    AccentHue.lightBlue: Colors.lightBlue,
    AccentHue.purple: Colors.purple,
    AccentHue.deepPurple: Colors.deepPurple,
    AccentHue.pink: Colors.pink,
    AccentHue.brown: Colors.brown,
    AccentHue.deepOrange: Colors.deepOrange,
    AccentHue.indigo: Colors.indigo,
  };

  /// Background for white text in [tone] (buttons, solid badges, toasts).
  Color solid(StatusTone tone) => solidBackground(base(tone));

  /// Text and icon colour for [tone].
  Color text(StatusTone tone) => readable(_toneBase[tone]!);

  /// Tinted background for [tone] (badges, banners).
  Color fill(StatusTone tone) => tint(text(tone));

  /// Border for [tone] on its [fill].
  Color border(StatusTone tone) => text(tone).withAlpha(isDark ? 120 : 100);

  /// Eight categorical colours, each at least [graphicContrast] on every
  /// surface, for chart series and legend swatches.
  List<Color> get series =>
      _series[_key] ??= [for (final c in _seriesBase) readableGraphic(c)];

  /// The translucent tint drawn behind [color] in a badge.
  Color tint(Color color) => color.withAlpha(isDark ? 46 : 31);

  /// [color] with its hue kept and its lightness moved until text in it can be
  /// read on every surface and on its own tint. Already-readable colours are
  /// returned unchanged. Transparency is ignored.
  Color readable(Color color) => (_text[_key] ??= {})[color.toARGB32()] ??=
      _adjust(color, textContrast, withTint: true);

  /// Like [readable], to [graphicContrast]: for marks that are not text.
  Color readableGraphic(Color color) =>
      (_graphic[_key] ??= {})[color.toARGB32()] ??= _adjust(
        color,
        graphicContrast,
        withTint: false,
      );

  /// A background for white text: [color], darkened until white reads on it.
  Color solidBackground(Color color) =>
      (_solid[_key] ??= {})[color.toARGB32()] ??= _towards(
        color.withAlpha(255),
        darker: true,
        ok: (c) => contrastRatio(Colors.white, c) >= textContrast,
      );

  Color _adjust(Color color, double target, {required bool withTint}) {
    final opaque = color.withAlpha(255);
    bool ok(Color c) {
      for (final s in surfaces) {
        if (contrastRatio(c, s) < target) return false;
        if (withTint &&
            contrastRatio(c, Color.alphaBlend(tint(c), s)) < target) {
          return false;
        }
      }
      return true;
    }

    return _towards(opaque, darker: !isDark, ok: ok);
  }

  static Color _towards(
    Color color, {
    required bool darker,
    required bool Function(Color) ok,
  }) {
    if (ok(color)) return color;
    var hsl = HSLColor.fromColor(color);
    for (var i = 0; i < 50; i++) {
      final l = (hsl.lightness + (darker ? -0.02 : 0.02)).clamp(0.0, 1.0);
      hsl = hsl.withLightness(l);
      final c = hsl.toColor();
      if (ok(c) || l == 0 || l == 1) return c;
    }
    return hsl.toColor();
  }

  static final Map<int, Map<int, Color>> _text = {};
  static final Map<int, Map<int, Color>> _graphic = {};
  static final Map<int, Map<int, Color>> _solid = {};
  static final Map<int, List<Color>> _series = {};

  @override
  AppStatusColors copyWith({Brightness? brightness, List<Color>? surfaces}) =>
      AppStatusColors._(
        brightness ?? this.brightness,
        surfaces ?? this.surfaces,
      );

  @override
  AppStatusColors lerp(ThemeExtension<AppStatusColors>? other, double t) =>
      other is AppStatusColors && t >= 0.5 ? other : this;
}

extension AppStatusColorsContext on BuildContext {
  /// The current theme's [AppStatusColors]. Themes built without the
  /// extension (many tests) get the instance for their brightness.
  AppStatusColors get statusColors {
    final theme = Theme.of(this);
    return theme.extension<AppStatusColors>() ??
        AppStatusColors.forBrightness(theme.brightness);
  }
}
