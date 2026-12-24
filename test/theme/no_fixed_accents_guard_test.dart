import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Folders already moved to `AppStatusColors` (lib/theme/app_status_colors.dart).
/// Each Phase 3 module pass adds its own folder here.
const _migrated = <String>[
  'lib/widgets/',
  'lib/screens/dashboards/',
  'lib/screens/employees/',
  'lib/screens/offboarding/',
];

/// Inside a migrated folder, these may still name fixed colours, with the
/// reason why.
const _exempt = <String, String>{
  // Shimmer placeholders: translucent grey shapes, no text and no meaning.
  'lib/widgets/loaders/': 'skeleton shimmer',
};

/// The Material hues that read badly as text on one theme or the other.
/// `Colors.white`, `Colors.black` and `Colors.transparent` stay allowed.
final _fixedAccent = RegExp(
  r'\bColors\.(green|lightGreen|lime|yellow|amber|orange|deepOrange|red|pink|'
  r'purple|deepPurple|indigo|blue|lightBlue|cyan|teal|brown|grey|blueGrey)'
  r'(Accent)?\b',
);

void main() {
  test('migrated folders draw accents through AppStatusColors', () {
    final offenders = <String>[];
    for (final file in Directory(
      'lib',
    ).listSync(recursive: true).whereType<File>()) {
      // Windows paths use backslashes; the lists above use slashes.
      final path = file.path.replaceAll(r'\', '/');
      if (!path.endsWith('.dart')) continue;
      if (!_migrated.any(path.startsWith)) continue;
      if (_exempt.keys.any(path.startsWith)) continue;
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        final comment = line.indexOf('//');
        final code = comment < 0 ? line : line.substring(0, comment);
        if (_fixedAccent.hasMatch(code)) offenders.add('$path:${i + 1}');
      }
    }
    expect(
      offenders,
      isEmpty,
      reason:
          'Use context.statusColors (text/fill/readable/series) or '
          'AppStatusColors.base(tone) instead of a fixed Colors.<hue>',
    );
  });

  test('the guard sees a fixed accent and ignores comments', () {
    expect(_fixedAccent.hasMatch('color: Colors.green,'), isTrue);
    expect(_fixedAccent.hasMatch('Colors.orangeAccent'), isTrue);
    expect(_fixedAccent.hasMatch('Colors.grey.shade700'), isTrue);
    expect(_fixedAccent.hasMatch('Colors.white'), isFalse);
    expect(_fixedAccent.hasMatch('Colors.transparent'), isFalse);
  });
}
