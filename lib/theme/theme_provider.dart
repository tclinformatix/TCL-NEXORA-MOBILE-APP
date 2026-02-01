import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The Provider that controls the app theme.
///
/// The default theme is [ThemeMode.light].
class ThemeProvider extends ChangeNotifier {
  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  final String _key = "theme_mode";

  ThemeMode _themeMode = ThemeMode.dark;

  ThemeMode get themeMode => _themeMode;

  bool get isDarkMode => _themeMode == ThemeMode.dark;

  ThemeProvider() {
    _loadThemeMode();
  }

  void _loadThemeMode() async {
    final themeMode = await _storage.read(key: _key);
    _themeMode = themeMode == "dark" ? ThemeMode.dark : ThemeMode.light;
    notifyListeners();
  }

  /// The setter to be used in a theme switcher widget.
  ///
  /// `toggleTheme(true)` will set the theme to dark mode, and vice versa.
  void toggleTheme(bool isOn) {
    _themeMode = isOn ? ThemeMode.dark : ThemeMode.light;
    notifyListeners();
    _storage.write(key: _key, value: isOn ? "dark" : "light");
  }

  /// The setter that can be used to manually set the app theme to a particular theme.
  void setThemeMode(ThemeMode mode) {
    _themeMode = mode;
    notifyListeners();
    _storage.write(key: _key, value: mode == ThemeMode.dark ? "dark" : "light");
  }
}
