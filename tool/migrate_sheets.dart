// Moves `showModalBottomSheet` calls to `showAppSheet`, which opens a sheet on
// a phone and a centred dialog on wider windows. The arguments are left as
// they are: `showAppSheet` takes the same ones.
//
//   dart run tool/migrate_sheets.dart lib/screens/leaveManagement [more paths]
//   dart run tool/migrate_sheets.dart --check lib   # lists, changes nothing
//
// The renaming itself is [runMigration], shared with migrate_pickers.dart.
//
// Calls that must stay sheets get `forceSheet: true` by hand afterwards.
import 'dart:io';

const _wrapperPath = 'lib/widgets/dialogs/app_sheet.dart';
const _import = "import 'package:nexora/widgets/dialogs/app_sheet.dart';";

void main(List<String> args) => runMigration(
  args,
  wrapperPath: _wrapperPath,
  import: _import,
  renames: {'showModalBottomSheet': 'showAppSheet'},
);

/// Shared by the call codemods (`migrate_sheets.dart`, `migrate_pickers.dart`):
/// renames each call in [renames] in the paths given in [args], and adds
/// [import] where a call changed. [wrapperPath], the file that defines the
/// replacements, is skipped.
void runMigration(
  List<String> args, {
  required String wrapperPath,
  required String import,
  required Map<String, String> renames,
}) {
  final check = args.contains('--check');
  final paths = args.where((a) => a != '--check').toList();
  if (paths.isEmpty) {
    stderr.writeln('usage: dart run tool/<codemod>.dart [--check] <path>...');
    exit(64);
  }

  var files = 0, calls = 0;
  for (final file in _dartFiles(paths)) {
    if (file.path.replaceAll(r'\', '/').endsWith(wrapperPath)) continue;
    final source = file.readAsStringSync();
    final (out, n) = migrate(source, renames: renames, import: import);
    if (n == 0) continue;
    files++;
    calls += n;
    stdout.writeln('${file.path}: $n');
    if (!check) file.writeAsStringSync(out);
  }
  stdout.writeln(
    '${check ? 'would change' : 'changed'} $calls calls in $files files',
  );
}

/// Rewrites [source]; returns it with the number of calls changed. Lines that
/// are comments are left alone.
(String, int) migrate(
  String source, {
  required Map<String, String> renames,
  required String import,
}) {
  // A call, with or without type arguments, not inside a word.
  final call = RegExp(
    '\\b(${renames.keys.join('|')})\\b(?=\\s*(<[^()]*>)?\\s*\\()',
  );
  var n = 0;
  final lines = source.split('\n');
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    final comment = line.indexOf('//');
    final code = comment < 0 ? line : line.substring(0, comment);
    if (!call.hasMatch(code)) continue;
    final rest = comment < 0 ? '' : line.substring(comment);
    lines[i] =
        code.replaceAllMapped(call, (m) {
          n++;
          return renames[m[1]]!;
        }) +
        rest;
  }
  if (n == 0) return (source, 0);

  var out = lines.join('\n');
  if (!out.contains(import)) out = _addImport(out, import);
  return (out, n);
}

/// Puts the import after the last `package:` import, or before the first
/// import if there is none.
String _addImport(String source, String import) {
  final lines = source.split('\n');
  var at = -1;
  var first = -1;
  for (var i = 0; i < lines.length; i++) {
    if (!lines[i].startsWith('import ')) continue;
    if (first < 0) first = i;
    if (lines[i].startsWith("import 'package:")) at = i;
  }
  if (at >= 0) {
    // A multi-line import (`show`/`hide` lists) ends at its semicolon.
    while (!lines[at].trimRight().endsWith(';')) {
      at++;
    }
    lines.insert(at + 1, import);
  } else {
    lines.insert(first < 0 ? 0 : first, import);
  }
  return lines.join('\n');
}

Iterable<File> _dartFiles(List<String> paths) sync* {
  for (final p in paths) {
    if (FileSystemEntity.isDirectorySync(p)) {
      final entries =
          Directory(p).listSync(recursive: true).whereType<File>().toList()
            ..sort((a, b) => a.path.compareTo(b.path));
      yield* entries.where((f) => f.path.endsWith('.dart'));
    } else if (p.endsWith('.dart')) {
      yield File(p);
    }
  }
}
