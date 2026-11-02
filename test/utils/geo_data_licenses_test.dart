import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/utils/geo_data_licenses.dart';

// The bundled country / state / city data is ODbL: the credit, the licence text
// and the third-party notices must ship with it, and the script that makes the
// alterations must be offered with it (ODbL 4.6). These guard each of those.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<String> asset(String name) =>
      rootBundle.loadString('assets/geo/licenses/$name');

  group('bundled notices', () {
    test(
      'the attribution names the database, its URL and the licence',
      () async {
        final notice = await asset('NOTICE.txt');

        expect(notice, contains('Data by Countries States Cities Database'));
        expect(
          notice,
          contains('https://github.com/dr5hn/countries-states-cities-database'),
        );
        expect(notice, contains('ODbL v1.0'));
      },
    );

    test(
      'the licence text and third-party credits are the originals',
      () async {
        expect(
          await asset('ODbL-1.0.txt'),
          contains('ODC Open Database License'),
        );
        expect(await asset('SOURCES.txt'), contains('CSC'));
        expect(await asset('SOURCES.txt'), contains('OpenStreetMap'));
        expect(await asset('Unicode-3.0.txt'), contains('Unicode'));
      },
    );

    test('the notice says what changed and where the script is', () async {
      final notice = await asset('NOTICE.txt');

      expect(notice, contains('CHANGES made to the original database'));
      expect(notice, contains('generate_geo_data.mjs'));
    });

    test('the bundled script is the one in tool/ (no drift)', () async {
      final bundled = await asset('generate_geo_data.mjs');
      final source = File('tool/generate_geo_data.mjs').readAsStringSync();

      expect(bundled.replaceAll('\r\n', '\n'), source.replaceAll('\r\n', '\n'));
    });

    test('the notice names the commit the script is pinned to', () async {
      final pinned = RegExp(
        r"PINNED_COMMIT = '([0-9a-f]{40})'",
      ).firstMatch(await asset('generate_geo_data.mjs'))!.group(1)!;

      expect(await asset('NOTICE.txt'), contains(pinned));
    });
  });

  test('the licences appear in Flutter\'s licence registry', () async {
    registerGeoDataLicenses();

    final entries = await LicenseRegistry.licenses.toList();
    final ours = entries
        .where((e) => e.packages.contains(geoDataLicensePackage))
        .toList();

    expect(ours, hasLength(2));
    final text = ours
        .map((e) => e.paragraphs.map((p) => p.text).join('\n'))
        .join('\n');
    expect(text, contains('Data by Countries States Cities Database'));
    expect(text, contains('ODC Open Database License'));
    expect(text, contains('THIRD-PARTY SOURCES AND CREDITS'));
    expect(
      entries.any((e) => e.packages.contains('Unicode CLDR (country names)')),
      isTrue,
    );
  });
}
