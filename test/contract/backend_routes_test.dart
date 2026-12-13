import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Every endpoint the app calls (as the repository tests send it) exists on
/// the backend it is sent to, by that backend's own URL table.
///
/// The tables are snapshots: refresh them with tool/dump_django_routes.py
/// when a backend's URLs change, and the app endpoints with
/// tool/build_sample_backend.dart.
List<RegExp> _routes(String file) => [
  for (final r
      in jsonDecode(File('test/contract/$file').readAsStringSync()) as List)
    // Python's named groups, in Dart's spelling.
    RegExp('^${(r as String).replaceAll('(?P<', '(?<')}\$'),
];

void main() {
  final routes = {
    'hrm': _routes('hrm_routes.json'),
    'erp': _routes('erp_routes.json'),
  };
  final endpoints =
      (jsonDecode(File('test/contract/app_endpoints.json').readAsStringSync())
              as List)
          .cast<Map<String, dynamic>>();

  test('the snapshots are not empty', () {
    expect(routes['hrm']!.length, greaterThan(1000));
    expect(routes['erp']!.length, greaterThan(1000));
    expect(endpoints.length, greaterThan(800));
  });

  test('every endpoint the app calls exists on its backend', () {
    final missing = <String>[];
    for (final e in endpoints) {
      final path = (e['path'] as String).replaceFirst(RegExp('^/'), '');
      final backend = e['backend'] as String;
      if (!routes[backend]!.any((r) => r.hasMatch(path))) {
        final elsewhere = routes[backend == 'hrm' ? 'erp' : 'hrm']!.any(
          (r) => r.hasMatch(path),
        );
        missing.add(
          '${e['method']} /$path ($backend${elsewhere ? ', but it is on the other backend' : ''})',
        );
      }
    }
    expect(
      missing,
      isEmpty,
      reason: '${missing.length} endpoints the backend does not have',
    );
  });
}
