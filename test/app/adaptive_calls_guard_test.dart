import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Modals go through `showAppSheet`, which is a sheet on a phone and a dialog
/// on a wider window. A direct `showModalBottomSheet` would put a phone sheet
/// on a desktop again.
void main() {
  test('no showModalBottomSheet outside app_sheet.dart', () {
    final call = RegExp(r'\bshowModalBottomSheet\b\s*(<[^()]*>)?\s*\(');
    final offenders = <String>[];
    for (final file in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      if (file.path.endsWith('lib/widgets/dialogs/app_sheet.dart')) continue;
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        final comment = line.indexOf('//');
        final code = comment < 0 ? line : line.substring(0, comment);
        if (call.hasMatch(code)) offenders.add('${file.path}:${i + 1}');
      }
    }
    expect(offenders, isEmpty, reason: 'use showAppSheet (lib/widgets/dialogs/app_sheet.dart)');
  });
}
