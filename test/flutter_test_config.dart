import 'dart:async';

import 'helpers/load_bundled_fonts.dart';

/// Runs before every test file, except in folders with a config of their own.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  await loadBundledFonts();
  await testMain();
}
