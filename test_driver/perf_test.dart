// Runs integration_test/perf_tour_test.dart under `flutter drive` and writes
// what it measured to $PERF_OUT.
import 'dart:convert';
import 'dart:io';

import 'package:integration_test/integration_test_driver.dart';

Future<void> main() => integrationDriver(
  responseDataCallback: (data) async {
    final out = Platform.environment['PERF_OUT'];
    if (out == null || data == null) return;
    File(
      out,
    ).writeAsStringSync(const JsonEncoder.withIndent(' ').convert(data));
  },
);
