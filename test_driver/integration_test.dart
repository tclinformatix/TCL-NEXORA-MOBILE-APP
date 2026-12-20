// Runs an integration test under `flutter drive`; screenshots the test hands
// back in its report data are written to $SHOTS_OUT.
import 'dart:convert';
import 'dart:io';

import 'package:integration_test/integration_test_driver.dart';

Future<void> main() => integrationDriver(
  responseDataCallback: (data) async {
    final out = Platform.environment['SHOTS_OUT'];
    final shots = (data?['shots'] as Map?)?.cast<String, String>() ?? {};
    if (out == null || shots.isEmpty) return;
    Directory(out).createSync(recursive: true);
    for (final e in shots.entries) {
      File('$out/${e.key}.png').writeAsBytesSync(base64Decode(e.value));
    }
  },
);
