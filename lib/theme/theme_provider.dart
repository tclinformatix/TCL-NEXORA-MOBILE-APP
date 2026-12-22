import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// Whether the app's text scales with the system's accessibility text
/// size setting, or with a user-defined [ThemeProvider.fontScaleFactor].
enum FontSizeMode { system, custom }

const double kMinFontScaleFactor = 0.5;
const double kMaxFontScaleFactor = 2.0;

/// The Provider that controls the app theme and text scale.
///
/// The default theme follows the device ([ThemeMode.system]), and the default font size mode is
/// [FontSizeMode.system].
class ThemeProvider extends SafeChangeNotifier {
  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  static const String _themeModeKey = "theme_mode";
  static const String _fontSizeModeKey = "font_size_mode";
  static const String _fontScaleFactorKey = "font_scale_factor";

  ThemeMode _themeMode = ThemeMode.system;
  FontSizeMode _fontSizeMode = FontSizeMode.system;
  double _fontScaleFactor = 1.0;

  ThemeMode get themeMode => _themeMode;
  FontSizeMode get fontSizeMode => _fontSizeMode;
  double get fontScaleFactor => _fontScaleFactor;

  /// Whether the effective (resolved) theme is dark — for [ThemeMode.system]
  /// this reflects the current platform brightness.
  bool get isDarkMode {
    if (_themeMode == ThemeMode.system) {
      return SchedulerBinding.instance.platformDispatcher.platformBrightness ==
          Brightness.dark;
    }
    return _themeMode == ThemeMode.dark;
  }

  /// The [TextScaler] to apply app-wide, or `null` when the system's own
  /// text scale setting should be used unmodified.
  TextScaler? get textScaler => _fontSizeMode == FontSizeMode.custom
      ? TextScaler.linear(_fontScaleFactor)
      : null;

  ThemeProvider() {
    _loadSettings();
  }

  // Preferences the device cannot keep are lost at the next start, no more.
  Future<String?> _read(String key) async {
    try {
      return await _storage.read(key: key);
    } on Object catch (error) {
      debugPrint('ThemeProvider could not read $key: $error');
      return null;
    }
  }

  Future<void> _write(String key, String value) async {
    try {
      await _storage.write(key: key, value: value);
    } on Object catch (error) {
      debugPrint('ThemeProvider could not write $key: $error');
    }
  }

  Future<void> _loadSettings() async {
    final storedThemeMode = await _read(_themeModeKey);
    _themeMode = switch (storedThemeMode) {
      "dark" => ThemeMode.dark,
      "light" => ThemeMode.light,
      // Nothing chosen yet: follow the device.
      _ => ThemeMode.system,
    };

    final storedFontSizeMode = await _read(_fontSizeModeKey);
    _fontSizeMode =
        storedFontSizeMode == "custom" ? FontSizeMode.custom : FontSizeMode.system;

    final storedFontScaleFactor = await _read(_fontScaleFactorKey);
    final parsedFactor = double.tryParse(storedFontScaleFactor ?? '');
    if (parsedFactor != null) {
      _fontScaleFactor = parsedFactor.clamp(kMinFontScaleFactor, kMaxFontScaleFactor);
    }

    notifyListeners();
  }

  /// The setter to be used in a quick theme switcher widget.
  ///
  /// `toggleTheme(true)` will set the theme to dark mode, and vice versa.
  /// This never selects [ThemeMode.system] — use [setThemeMode] for that.
  void toggleTheme(bool isOn) {
    setThemeMode(isOn ? ThemeMode.dark : ThemeMode.light);
  }

  /// The setter that can be used to manually set the app theme to a particular theme.
  void setThemeMode(ThemeMode mode) {
    _themeMode = mode;
    notifyListeners();
    _write(
      _themeModeKey,
      switch (mode) {
        ThemeMode.dark => "dark",
        ThemeMode.system => "system",
        ThemeMode.light => "light",
      },
    );
  }

  /// Switches between the system's text scale and a user-defined one.
  void setFontSizeMode(FontSizeMode mode) {
    _fontSizeMode = mode;
    notifyListeners();
    _write(
      _fontSizeModeKey,
      mode == FontSizeMode.custom ? "custom" : "system",
    );
  }

  /// Sets the user-defined font scale factor, clamped to
  /// [kMinFontScaleFactor]..[kMaxFontScaleFactor].
  void setFontScaleFactor(double factor) {
    _fontScaleFactor = factor.clamp(kMinFontScaleFactor, kMaxFontScaleFactor);
    notifyListeners();
    _write(_fontScaleFactorKey, _fontScaleFactor.toString());
  }
}
