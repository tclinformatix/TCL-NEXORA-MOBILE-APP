// Gives every icon-only close, clear and back `IconButton` a `tooltip`. The
// tooltip is what a screen reader announces and what a mouse hover shows;
// without it the button is read as "button" with no name.
//
//   dart run tool/migrate_tooltips.dart lib/screens/payroll [more paths]
//   dart run tool/migrate_tooltips.dart --check lib   # lists, changes nothing
//
// Buttons with any other icon are listed for a hand-written tooltip, since
// their meaning depends on the screen.
import 'dart:io';

/// Icon name → tooltip.
const tooltipFor = {
  'close_rounded': 'Close',
  'close': 'Close',
  'clear_rounded': 'Clear',
  'clear': 'Clear',
  'arrow_back_ios_new_rounded': 'Back',
  'arrow_back': 'Back',
  'arrow_back_rounded': 'Back',
};

final _iconButton = RegExp(r'\bIconButton(\.(?!styleFrom\b)\w+)?\s*\(');

void main(List<String> args) {
  final check = args.contains('--check');
  final paths = args.where((a) => a != '--check').toList();
  if (paths.isEmpty) {
    stderr.writeln('usage: dart run tool/migrate_tooltips.dart [--check] <path>...');
    exit(64);
  }
  var files = 0, calls = 0;
  final manual = <String>[];
  for (final file in _dartFiles(paths)) {
    final source = file.readAsStringSync();
    final (out, n, left) = addTooltips(source);
    manual.addAll(left.map((line) => '${file.path}:$line'));
    if (n == 0) continue;
    files++;
    calls += n;
    stdout.writeln('${file.path}: $n');
    if (!check) file.writeAsStringSync(out);
  }
  stdout.writeln('${check ? 'would change' : 'changed'} $calls buttons in $files files');
  if (manual.isNotEmpty) {
    stdout.writeln('needs a tooltip by hand:\n  ${manual.join('\n  ')}');
  }
}

/// Returns [source] with tooltips added, how many were added, and the lines
/// of tooltip-less buttons whose icon is not in [tooltipFor].
(String, int, List<int>) addTooltips(String source) {
  final inserts = <(int, String)>[];
  final manual = <int>[];
  for (final m in _iconButton.allMatches(source)) {
    if (_inComment(source, m.start)) continue;
    final open = m.end - 1;
    final text = callText(source, open);
    if (hasTopLevelArg(text, 'tooltip')) continue;
    final icon = RegExp(r'Icons\.(\w+)').firstMatch(text)?.group(1);
    var tip = tooltipFor[icon];
    // A close icon that empties a field (search boxes) clears, not closes.
    if (tip == 'Close' && RegExp(r'onPressed:[^,]*[cC]lear').hasMatch(text)) tip = 'Clear';
    if (tip == null) {
      manual.add(_lineOf(source, m.start));
      continue;
    }
    inserts.add((open + 1, _argText(source, open, "tooltip: '$tip',")));
  }
  var out = source;
  for (final (at, text) in inserts.reversed) {
    out = out.replaceRange(at, at, text);
  }
  return (out, inserts.length, manual);
}

/// The argument, laid out like the call: on its own line, indented like the
/// next argument, or inline for a one-line call.
String _argText(String source, int open, String arg) {
  final nl = source.indexOf('\n', open);
  final firstArg = RegExp(r'\S').firstMatch(source.substring(open + 1))!.start + open + 1;
  if (nl < 0 || firstArg < nl) return '$arg ';
  final indent = RegExp(r'[ \t]*').matchAsPrefix(source, nl + 1)![0]!;
  return '\n$indent$arg';
}

/// The text of the call whose `(` is at [open], up to its matching `)`.
String callText(String source, int open) {
  var depth = 0;
  for (var i = open; i < source.length; i++) {
    if (source[i] == '(') depth++;
    if (source[i] == ')' && --depth == 0) return source.substring(open, i + 1);
  }
  return source.substring(open);
}

/// Whether the call text (starting at its `(`) passes [name] as its own
/// named argument, not inside a nested call.
bool hasTopLevelArg(String text, String name) {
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

bool _inComment(String source, int at) {
  final lineStart = source.lastIndexOf('\n', at) + 1;
  return source.substring(lineStart, at).contains('//');
}

int _lineOf(String source, int at) => '\n'.allMatches(source.substring(0, at)).length + 1;

Iterable<File> _dartFiles(List<String> paths) sync* {
  for (final p in paths) {
    if (FileSystemEntity.isDirectorySync(p)) {
      final entries = Directory(p).listSync(recursive: true).whereType<File>().toList()
        ..sort((a, b) => a.path.compareTo(b.path));
      yield* entries.where((f) => f.path.endsWith('.dart'));
    } else if (p.endsWith('.dart')) {
      yield File(p);
    }
  }
}
