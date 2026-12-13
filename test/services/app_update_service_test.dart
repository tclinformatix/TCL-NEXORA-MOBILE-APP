import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/services/app_update_service.dart';
import 'package:nexora/services/platform_capabilities.dart';
import 'package:nexora/widgets/general/update_notice.dart';
import 'package:toastification/toastification.dart';

import '../helpers/fake_server.dart';

const _origin = 'https://downloads.test';

Map<String, dynamic> _manifest({
  int build = 1042,
  String url = '$_origin/stable/1042/nexora.tar.gz',
}) => {
  'version': '1.2.0',
  'build': build,
  'linux': {'url': url},
};

({AppUpdateService service, FakeServer server}) _service(
  FakeResponse answer, {
  PlatformCapabilities capabilities = const PlatformCapabilities(
    updatesItself: true,
  ),
  String origin = _origin,
  int? running = 1041,
}) {
  final server = FakeServer()..on('GET', '/stable.json', (_) => answer);
  final dio = Dio()..httpClientAdapter = server;
  return (
    server: server,
    service: AppUpdateService(
      dio: dio,
      capabilities: capabilities,
      origin: origin,
      channel: 'stable',
      os: 'linux',
      build: () async => running,
    ),
  );
}

void main() {
  group('check', () {
    test('finds a newer build', () async {
      final update = await _service(
        FakeResponse(200, _manifest()),
      ).service.check();
      expect(update?.version, '1.2.0');
      expect(update?.build, 1042);
      expect('${update?.url}', '$_origin/stable/1042/nexora.tar.gz');
    });

    final none = <String, AppUpdateService Function()>{
      'the same build': () =>
          _service(FakeResponse(200, _manifest(build: 1041))).service,
      'a failing site': () => _service(const FakeResponse(500, {})).service,
      'a manifest without this platform': () => _service(
        const FakeResponse(200, {'version': '1.2.0', 'build': 1042}),
      ).service,
      'a link to another site': () => _service(
        FakeResponse(200, _manifest(url: 'https://evil.test/nexora.tar.gz')),
      ).service,
      'an unencrypted link': () => _service(
        FakeResponse(200, _manifest(url: 'http://downloads.test/a.tar.gz')),
      ).service,
      'an app that does not know its own build': () =>
          _service(FakeResponse(200, _manifest()), running: null).service,
    };
    for (final MapEntry(key: name, value: make) in none.entries) {
      test('offers nothing for $name', () async {
        expect(await make().check(), isNull);
      });
    }

    test(
      'asks nothing where a store updates the app, or with no site',
      () async {
        for (final s in [
          _service(
            FakeResponse(200, _manifest()),
            capabilities: const PlatformCapabilities(),
          ),
          _service(FakeResponse(200, _manifest()), origin: ''),
        ]) {
          expect(await s.service.check(), isNull);
          expect(s.server.requests, isEmpty);
        }
      },
    );
  });

  testWidgets('the notice opens the download', (tester) async {
    Uri? opened;
    await tester.pumpWidget(
      ToastificationWrapper(
        child: MaterialApp(
          home: UpdateNotice(
            service: _FoundUpdate(),
            open: (url) async {
              opened = url;
              return true;
            },
            child: const SizedBox(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nexora 1.2.0 is available'));
    await tester.pumpAndSettle();
    expect('$opened', '$_origin/a');
    expect(find.text('Nexora 1.2.0 is available'), findsNothing);
  });
}

class _FoundUpdate extends AppUpdateService {
  @override
  Future<AppUpdate?> check() async =>
      AppUpdate(version: '1.2.0', build: 1042, url: Uri.parse('$_origin/a'));
}
