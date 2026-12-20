import 'dart:async';

import 'package:alchemist/alchemist.dart';

import '../helpers/load_bundled_fonts.dart';

/// Goldens here are alchemist's CI goldens only: text is drawn as blocks and
/// shadows are flat, so an image is the same on Linux, macOS and Windows and
/// any machine can check or update them:
///
///   flutter test --update-goldens test/goldens
///
/// A mismatch writes the expected, actual and diff images to
/// test/goldens/failures/ (CI uploads that folder).
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  // The blocks take the size of the real text, so they need the real font.
  await loadBundledFonts();
  return AlchemistConfig.runWithConfig(
    config: const AlchemistConfig(
      platformGoldensConfig: PlatformGoldensConfig(enabled: false),
    ),
    run: () async => testMain(),
  );
}
