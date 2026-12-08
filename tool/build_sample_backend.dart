// Builds test/fixtures/sample_backend.json, the answers the page tests' fake
// server gives, and test/contract/app_endpoints.json, every endpoint the app
// calls, from what the repository tests sent and read:
//
//   NEXORA_RECORD_BACKEND=/tmp/rec flutter test test/repositories
//   dart run tool/build_sample_backend.dart /tmp/rec
import 'dart:convert';
import 'dart:io';

/// Ids in a path become `{id}`, so one answer serves every record.
String endpointKey(String method, String path) =>
    '$method ${path.replaceAllMapped(RegExp(r'/(\d+|[0-9a-fA-F]{8}-[0-9a-fA-F-]{27,})(?=/|$)'), (_) => '/{id}')}';

bool _isEmpty(Object? body) =>
    body == null ||
    (body is Map && body.isEmpty) ||
    (body is List && body.isEmpty);

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln(
      'usage: dart run tool/build_sample_backend.dart <recording folder>',
    );
    exit(64);
  }
  final answers = <String, Object?>{};
  final endpoints = <String, Map<String, String>>{};
  final files =
      Directory(args.single)
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.jsonl'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  for (final file in files) {
    for (final line in file.readAsLinesSync()) {
      if (line.trim().isEmpty) continue;
      final row = jsonDecode(line) as Map<String, dynamic>;
      final key = endpointKey(row['method'] as String, row['path'] as String);
      endpoints.putIfAbsent(
        key,
        () => {
          'method': row['method'] as String,
          'path': row['path'] as String,
          'backend': (row['backend'] ?? 'hrm') as String,
        },
      );
      // The fullest answer wins: an empty one is the case's default.
      if (!answers.containsKey(key) ||
          (_isEmpty(answers[key]) && !_isEmpty(row['body']))) {
        answers[key] = row['body'];
      }
    }
  }
  final sorted = Map.fromEntries(
    answers.entries.toList()..sort((a, b) => a.key.compareTo(b.key)),
  );
  File(
    'test/fixtures/sample_backend.json',
  ).writeAsStringSync(const JsonEncoder.withIndent(' ').convert(sorted));
  File('test/contract/app_endpoints.json').writeAsStringSync(
    const JsonEncoder.withIndent(' ').convert([
      for (final k in (endpoints.keys.toList()..sort())) endpoints[k],
    ]),
  );
  stdout.writeln(
    '${sorted.length} endpoints, ${sorted.values.where((v) => !_isEmpty(v)).length} with data',
  );
}
