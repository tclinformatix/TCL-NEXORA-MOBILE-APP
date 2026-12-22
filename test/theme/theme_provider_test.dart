import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/theme/theme_provider.dart';

Future<ThemeMode> _loaded(Map<String, String> stored) async {
  FlutterSecureStorage.setMockInitialValues(stored);
  final provider = ThemeProvider();
  await pumpEventQueue();
  return provider.themeMode;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a first start follows the device', () async {
    expect(await _loaded({}), ThemeMode.system);
  });

  test('a value it does not know follows the device', () async {
    expect(await _loaded({'theme_mode': 'sepia'}), ThemeMode.system);
  });

  test('a stored choice is kept', () async {
    expect(await _loaded({'theme_mode': 'light'}), ThemeMode.light);
    expect(await _loaded({'theme_mode': 'dark'}), ThemeMode.dark);
    expect(await _loaded({'theme_mode': 'system'}), ThemeMode.system);
  });
}
