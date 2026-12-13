// Fails when line coverage in coverage/lcov.info falls below the floors in
// coverage_thresholds.json. Floors only go up: raise them when coverage rises.
//
//   dart run tool/check_coverage.dart [--update]
//
// --update writes the current numbers (rounded down to 0.1) as the new floors.
import 'dart:convert';
import 'dart:io';

const _areas = [
  'models',
  'utils',
  'repositories',
  'services',
  'providers',
  'routes',
  'screens',
  'widgets',
  'modals',
];

void main(List<String> args) {
  final lcov = File('coverage/lcov.info');
  if (!lcov.existsSync()) {
    stderr.writeln('coverage/lcov.info not found: run flutter test --coverage');
    exit(2);
  }
  // A file can appear once per test shard: a line counts once, as hit if
  // any shard ran it.
  final lines = <String, Map<int, bool>>{};
  String? file;
  for (final line in lcov.readAsLinesSync()) {
    if (line.startsWith('SF:')) {
      file = line.substring(3).replaceAll(r'\', '/');
    } else if (line.startsWith('DA:') && file != null) {
      final parts = line.substring(3).split(',');
      final byLine = lines.putIfAbsent(file, () => {});
      final n = int.parse(parts[0]);
      byLine[n] = (byLine[n] ?? false) || int.parse(parts[1]) > 0;
    }
  }
  final hit = <String, int>{}, found = <String, int>{};
  lines.forEach((file, byLine) {
    for (final key in ['total', _area(file)]) {
      if (key == null) continue;
      found[key] = (found[key] ?? 0) + byLine.length;
      hit[key] = (hit[key] ?? 0) + byLine.values.where((h) => h).length;
    }
  });
  double pct(String k) =>
      found[k] == null ? 0 : 100 * (hit[k] ?? 0) / found[k]!;

  final current = {
    for (final k in ['total', ..._areas])
      if (found[k] != null) k: pct(k),
  };
  final thresholdsFile = File('coverage_thresholds.json');

  if (args.contains('--update')) {
    final floors = {
      for (final e in current.entries) e.key: (e.value * 10).floor() / 10,
    };
    thresholdsFile.writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert(floors)}\n',
    );
    stdout.writeln('Floors updated.');
  }

  final floors = (jsonDecode(thresholdsFile.readAsStringSync()) as Map).map(
    (k, v) => MapEntry(k as String, (v as num).toDouble()),
  );
  var failed = false;
  stdout.writeln('| Area | Lines | Coverage | Floor |\n|---|---:|---:|---:|');
  for (final k in current.keys) {
    final floor = floors[k] ?? 0;
    final ok = current[k]! + 1e-9 >= floor;
    failed |= !ok;
    stdout.writeln(
      '| $k | ${found[k]} | ${current[k]!.toStringAsFixed(1)}% | '
      '${floor.toStringAsFixed(1)}%${ok ? '' : ' ❌'} |',
    );
  }
  if (failed) {
    stderr.writeln('Coverage fell below the floor.');
    exit(1);
  }
}

String? _area(String path) {
  final i = path.indexOf('lib/');
  if (i < 0) return null;
  final rest = path.substring(i + 4);
  final top = rest.split('/').first;
  return _areas.contains(top) ? top : null;
}
