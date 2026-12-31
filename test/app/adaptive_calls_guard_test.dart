import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// `file:line` of every call to [name] in `lib/` outside [allowedIn], skipping
/// comment text.
List<String> _callsOutside(String name, String allowedIn) {
  final call = RegExp('\\b$name\\b\\s*(<[^()]*>)?\\s*\\(');
  final offenders = <String>[];
  for (final file in Directory(
    'lib',
  ).listSync(recursive: true).whereType<File>()) {
    // [allowedIn] is written with `/`; Windows lists paths with `\`.
    final path = file.path.replaceAll(r'\', '/');
    if (!path.endsWith('.dart') || path.endsWith(allowedIn)) continue;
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

final _dialogBody = RegExp(
  r'\b(AlertDialog(?:\.adaptive)?|DeleteDialog|ActionConfirmationDialog|SimpleDialog|Dialog(?:\.fullscreen)?)\s*\(',
);
const _alertShaped = {
  'AlertDialog',
  'AlertDialog.adaptive',
  'DeleteDialog',
  'ActionConfirmationDialog',
};

/// The text of the call whose `(` is at [open], up to its matching `)`.
String _callText(String source, int open) {
  var depth = 0;
  for (var i = open; i < source.length; i++) {
    if (source[i] == '(') depth++;
    if (source[i] == ')' && --depth == 0) return source.substring(open, i + 1);
  }
  return source.substring(open);
}

/// Whether the call text (from its `(`) passes [name] as its own named
/// argument, not inside a nested call.
bool _hasTopLevelArg(String text, String name) {
  var depth = 0;
  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if ('([{'.contains(c)) depth++;
    if (')]}'.contains(c)) depth--;
    if (depth == 1 &&
        text.startsWith(RegExp('$name\\s*:'), i) &&
        (i == 0 || !RegExp(r'\w').hasMatch(text[i - 1]))) {
      return true;
    }
  }
  return false;
}

/// `file:line` of every `showDialog` whose body is alert-shaped: written in
/// the call, or built by the widget class the builder returns.
List<String> _alertShapedShowDialogs() {
  final sources = {
    for (final f in Directory(
      'lib',
    ).listSync(recursive: true).whereType<File>())
      if (f.path.endsWith('.dart')) f.path: f.readAsStringSync(),
  };
  // Private names repeat across files, so a class is looked up in the
  // caller's file first.
  final classes = <String, List<(String, int)>>{};
  for (final MapEntry(key: path, value: s) in sources.entries) {
    for (final m in RegExp(r'\bclass\s+(\w+)\b').allMatches(s)) {
      (classes[m.group(1)!] ??= []).add((path, m.start));
    }
  }
  String? bodyOf(String name, String fromPath, [int depth = 0]) {
    final all = classes[name];
    if (all == null || depth > 3) return null;
    final at = all.firstWhere((c) => c.$1 == fromPath, orElse: () => all.first);
    final s = sources[at.$1]!.substring(at.$2);
    // Only this class's own text: the next class may have a createState too.
    final next = s.indexOf('\nclass ', 1);
    final state = RegExp(
      r'createState\(\)\s*=>\s*(\w+)\(',
    ).firstMatch(next < 0 ? s : s.substring(0, next));
    if (state != null) return bodyOf(state.group(1)!, at.$1, depth + 1);
    final build = s.indexOf('Widget build(');
    if (build < 0) return null;
    final end = build + 6000 < s.length ? build + 6000 : s.length;
    return _dialogBody.firstMatch(s.substring(build, end))?.group(1);
  }

  final call = RegExp(r'\bshowDialog\s*(<[^()]*>)?\s*\(');
  final offenders = <String>[];
  for (final MapEntry(key: path, value: s) in sources.entries) {
    for (final m in call.allMatches(s)) {
      final lineStart = s.lastIndexOf('\n', m.start) + 1;
      if (s.substring(lineStart, m.start).contains('//')) continue;
      final text = _callText(s, m.end - 1);
      var body = _dialogBody.firstMatch(text)?.group(1);
      if (body == null) {
        final root = RegExp(
          r'builder\s*:\s*\([^)]*\)\s*(?:=>|\{[^}]*?return)\s*(?:const\s+)?(\w+)\s*\(',
        ).firstMatch(text);
        if (root != null) body = bodyOf(root.group(1)!, path);
      }
      if (_alertShaped.contains(body)) {
        offenders.add(
          '$path:${'\n'.allMatches(s.substring(0, m.start)).length + 1}',
        );
      }
    }
  }
  return offenders;
}

/// Modals, dialogs, pickers and switches go through the app's adaptive wrappers. A direct call
/// would bring a phone sheet back to a desktop, or the dial back to a keyboard.
void main() {
  test('no showModalBottomSheet outside app_sheet.dart', () {
    expect(
      _callsOutside(
        'showModalBottomSheet',
        'lib/widgets/dialogs/app_sheet.dart',
      ),
      isEmpty,
      reason: 'use showAppSheet (lib/widgets/dialogs/app_sheet.dart)',
    );
  });

  for (final (raw, wrapper) in [
    ('showDatePicker', 'showAppDatePicker'),
    ('showTimePicker', 'showAppTimePicker'),
    ('showDateRangePicker', 'showAppDateRangePicker'),
  ]) {
    test('no $raw outside app_pickers.dart', () {
      expect(
        _callsOutside(raw, 'lib/widgets/general/app_pickers.dart'),
        isEmpty,
        reason: 'use $wrapper (lib/widgets/general/app_pickers.dart)',
      );
    });
  }

  test('alert-shaped dialogs use showAppDialog', () {
    expect(
      _alertShapedShowDialogs(),
      isEmpty,
      reason:
          'an AlertDialog, DeleteDialog or ActionConfirmationDialog opens with showAppDialog '
          '(lib/widgets/dialogs/app_dialog.dart); custom Dialog bodies keep showDialog',
    );
  });

  test('no showAdaptiveDialog outside app_dialog.dart', () {
    expect(
      _callsOutside(
        'showAdaptiveDialog',
        'lib/widgets/dialogs/app_dialog.dart',
      ),
      isEmpty,
      reason:
          'use showAppDialog: it keeps Esc on macOS and the caller\'s themes on iOS',
    );
  });

  test('every selectable list row takes Shift-click ranges', () {
    final offenders = <String>[];
    for (final f in Directory('lib/screens').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final s = f.readAsStringSync();
      for (final m in RegExp(r'\bSelectableListItem\s*\(').allMatches(s)) {
        final text = _callText(s, m.end - 1);
        if (text.contains('onToggleSelected:') && !text.contains('onRangeSelect:')) {
          offenders.add('${f.path}:${'\n'.allMatches(s.substring(0, m.start)).length + 1}');
        }
      }
    }
    expect(offenders, isEmpty,
        reason: 'pass onRangeSelect: () => provider.selectRangeTo(...) (SelectionModeMixin)');
  });

  test('a header holding the selection bar takes its height from the bar', () {
    final offenders = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final s = f.readAsStringSync();
      if (s.contains('SelectionModeBar(') &&
          s.contains('Size.fromHeight(') &&
          !s.contains('listHeaderHeight(') &&
          !s.contains('selectionModeBarHeight')) {
        offenders.add(f.path);
      }
    }
    expect(offenders, isEmpty,
        reason: 'use listHeaderHeight(selecting: ...): a number of its own overflows');
  });

  test('details pages pushed without a route name still get DetailsSelectionArea', () {
    final offenders = <String>[];
    for (final f in Directory('lib/screens').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final s = f.readAsStringSync();
      for (final m in RegExp(r'\bMaterialPageRoute\s*(<[^()]*>)?\s*\(').allMatches(s)) {
        final text = _callText(s, m.end - 1);
        if (RegExp(r'\b\w*Details\w*Screen\s*\(').hasMatch(text) &&
            !text.contains('DetailsSelectionArea(')) {
          offenders.add('${f.path}:${'\n'.allMatches(s.substring(0, m.start)).length + 1}');
        }
      }
    }
    expect(offenders, isEmpty,
        reason: 'wrap the page: builder: (_) => DetailsSelectionArea(child: ...)');
  });

  test('every IconButton has a tooltip (its screen-reader name)', () {
    final offenders = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final s = f.readAsStringSync();
      for (final m in RegExp(r'\bIconButton(\.(?!styleFrom\b)\w+)?\s*\(').allMatches(s)) {
        final lineStart = s.lastIndexOf('\n', m.start) + 1;
        if (s.substring(lineStart, m.start).contains('//')) continue;
        if (!_hasTopLevelArg(_callText(s, m.end - 1), 'tooltip')) {
          offenders.add('${f.path}:${'\n'.allMatches(s.substring(0, m.start)).length + 1}');
        }
      }
    }
    expect(offenders, isEmpty,
        reason: "add tooltip: 'Close' / 'Back' / ... (dart run tool/migrate_tooltips.dart)");
  });

  for (final control in ['Switch', 'SwitchListTile']) {
    test('$control is always .adaptive', () {
      expect(
        _callsOutside(control, '<nowhere>'),
        isEmpty,
        reason: 'use $control.adaptive: a Cupertino switch on iOS and macOS',
      );
    });
  }
}
