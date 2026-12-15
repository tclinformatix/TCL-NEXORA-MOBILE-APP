import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

/// Loads the app's bundled fonts (lib/theme/bundled_fonts.dart) before any test.
///
/// Loaded lazily, a font lands mid-test and tells the engine "system fonts
/// changed", and the frame that schedules outlives the test: "An animation is
/// still running even after the widget tree was disposed". A golden could also
/// be drawn before its font arrived.
Future<void> loadBundledFonts() async {
  // Never the network: a test that runs real async work would fail on it.
  GoogleFonts.config.allowRuntimeFetching = false;
  TestWidgetsFlutterBinding.ensureInitialized();
  await GoogleFonts.pendingFonts([
    GoogleFonts.figtree(),
    GoogleFonts.jetBrainsMono(fontWeight: FontWeight.w600),
  ]);
}
