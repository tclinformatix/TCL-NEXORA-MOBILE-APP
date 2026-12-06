import 'dart:convert';
import 'dart:io';

import 'fake_server.dart';

/// The answers the repository tests read, by endpoint (ids as `{id}`), from
/// test/fixtures/sample_backend.json (tool/build_sample_backend.dart).
final Map<String, Object?> sampleAnswers = () {
  final recorded = (jsonDecode(File('test/fixtures/sample_backend.json').readAsStringSync()) as Map)
      .cast<String, Object?>();
  // Where a test answered with nothing, an answer built from the model the
  // app reads it into (tool/synthesize_samples.py).
  final synthesized = (jsonDecode(File('test/fixtures/synthesized_backend.json').readAsStringSync()) as Map)
      .cast<String, Object?>();
  bool empty(Object? v) => v == null || (v is Map && v.isEmpty) || (v is List && v.isEmpty);
  return {
    ...recorded,
    for (final e in synthesized.entries)
      if (empty(recorded[e.key])) e.key: e.value,
  };
}();

String sampleKey(String method, String path) =>
    '$method ${path.replaceAllMapped(RegExp(r'/(\d+|[0-9a-fA-F]{8}-[0-9a-fA-F-]{27,})(?=/|$)'), (_) => '/{id}')}';

/// Answers every request the repository tests know with their sample answer,
/// and anything else with an empty success.
/// Requests that got a sample answer, and those that did not.
final sampleHits = <String>{};
final sampleMisses = <String>{};

void serveSampleData(FakeServer server) {
  server.handle((r) {
    final key = sampleKey(r.method, r.path);
    if (sampleAnswers.containsKey(key)) {
      sampleHits.add(key);
      return FakeResponse(200, sampleAnswers[key]);
    }
    // Fixture paths keep the ids the tests used ("K1", "P1"): match on the
    // rest of the path.
    for (final e in sampleAnswers.entries) {
      if (_sameShape(e.key, key)) {
        sampleHits.add(key);
        return FakeResponse(200, e.value);
      }
    }
    sampleMisses.add(key);
    return const FakeResponse(200, <String, dynamic>{});
  });
}

bool _sameShape(String known, String asked) {
  final a = known.split(RegExp(r'[ /]'));
  final b = asked.split(RegExp(r'[ /]'));
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] == b[i] || a[i] == '{id}' || b[i] == '{id}') continue;
    // A test's made-up key, such as K1 or Y1.
    if (RegExp(r'^[A-Z]\d+$').hasMatch(a[i])) continue;
    return false;
  }
  return true;
}
