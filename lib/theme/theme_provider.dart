import 'package:flutter/material.dart';

/// The Provider that controls the app theme.
///
/// The default theme is [ThemeMode.light].
class ThemeProvider extends ChangeNotifier {
  ThemeMode _themeMode = ThemeMode.dark;

  ThemeMode get themeMode => _themeMode;

  bool get isDarkMode => _themeMode == ThemeMode.dark;

  /// The setter to be used in a theme switcher widget.
  ///
  /// `toggleTheme(true)` will set the theme to dark mode, and vice versa.
  void toggleTheme(bool isOn) {
    _themeMode = isOn ? ThemeMode.dark : ThemeMode.light;
    notifyListeners();
  }

  /// The setter that can be used to manually set the app theme to a particular theme.
  void setThemeMode(ThemeMode mode) {
    _themeMode = mode;
    notifyListeners();
  }
}
