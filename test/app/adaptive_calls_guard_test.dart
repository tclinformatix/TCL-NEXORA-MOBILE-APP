import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// `file:line` of every call to [name] in `lib/` outside [allowedIn], skipping
/// comment text.
List<String> _callsOutside(String name, String allowedIn) {
  final call = RegExp('\\b$name\\b\\s*(<[^()]*>)?\\s*\\(');
  final offenders = <String>[];
  for (final file in Directory('lib').listSync(recursive: true).whereType<File>()) {
    if (!file.path.endsWith('.dart') || file.path.endsWith(allowedIn)) continue;
    final lines = file.readAsLinesSync();
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final comment = line.indexOf('//');
      final code = comment < 0 ? line : line.substring(0, comment);
      if (call.hasMatch(code)) offenders.add('${file.path}:${i + 1}');
    }
  }
  return offenders;
}

/// Modals and pickers go through the app's adaptive wrappers. A direct call
/// would bring a phone sheet back to a desktop, or the dial back to a keyboard.
void main() {
  test('no showModalBottomSheet outside app_sheet.dart', () {
    expect(_callsOutside('showModalBottomSheet', 'lib/widgets/dialogs/app_sheet.dart'), isEmpty,
        reason: 'use showAppSheet (lib/widgets/dialogs/app_sheet.dart)');
  });

  for (final (raw, wrapper) in [
    ('showDatePicker', 'showAppDatePicker'),
    ('showTimePicker', 'showAppTimePicker'),
    ('showDateRangePicker', 'showAppDateRangePicker'),
  ]) {
    test('no $raw outside app_pickers.dart', () {
      expect(_callsOutside(raw, 'lib/widgets/general/app_pickers.dart'), isEmpty,
          reason: 'use $wrapper (lib/widgets/general/app_pickers.dart)');
    });
  }
}
