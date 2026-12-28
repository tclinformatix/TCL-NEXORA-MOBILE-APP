import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/config/app_config.dart';
import 'package:nexora/services/api_service.dart';

// A plain `flutter test` has no environment file: that pins what every
// developer's `flutter run` gets. Run it again with one to check that file:
//   flutter test test/config --dart-define-from-file=config/staging.json
void main() {
  final withFile = AppConfig.hrmApiOrigin.isNotEmpty;

  group('no environment file', skip: withFile, () {
    test('the flavor is dev in a debug build', () {
      expect(AppConfig.erpApiOrigin, isEmpty);
      expect(AppConfig.aiApiOrigin, isEmpty);
      expect(AppConfig.flavor, 'dev');
      expect(AppConfig.isProd, isFalse);
    });

    test('a debug build off Android talks to the local servers', () {
      expect(
        BackendConfig.apiBaseUrl(BackendSource.hrm),
        'http://127.0.0.1:8000/api',
      );
      expect(
        BackendConfig.apiBaseUrl(BackendSource.erp),
        'http://127.0.0.1:4000/api',
      );
    });

    test('absolute URLs join the base and leave full links alone', () {
      expect(
        BackendConfig.absoluteUrl(source: BackendSource.hrm, endpoint: '/a/'),
        'http://127.0.0.1:8000/api/a/',
      );
      expect(
        BackendConfig.absoluteUrl(source: BackendSource.erp, endpoint: 'b/'),
        'http://127.0.0.1:4000/api/b/',
      );
      expect(
        BackendConfig.absoluteUrl(
          source: BackendSource.hrm,
          endpoint: 'https://x.test/f',
        ),
        'https://x.test/f',
      );
    });
  });

  group('an environment file', skip: !withFile, () {
    test('names a known flavor and every backend over https', () {
      expect(AppConfig.flavor, isIn(['prod', 'staging']));
      for (final origin in [
        AppConfig.hrmApiOrigin,
        AppConfig.erpApiOrigin,
        AppConfig.aiApiOrigin,
      ]) {
        expect(origin, startsWith('https://'));
        expect(origin, isNot(endsWith('/')));
      }
    });

    test('its hosts are what the app talks to', () {
      expect(
        BackendConfig.apiBaseUrl(BackendSource.hrm),
        '${AppConfig.hrmApiOrigin}/api',
      );
      expect(
        BackendConfig.apiBaseUrl(BackendSource.erp),
        '${AppConfig.erpApiOrigin}/api',
      );
    });

    test('only a staging file points at staging hosts', () {
      expect(AppConfig.hrmApiOrigin.contains('staging'), AppConfig.isStaging);
      expect(AppConfig.erpApiOrigin.contains('staging'), AppConfig.isStaging);
    });
  });
}
