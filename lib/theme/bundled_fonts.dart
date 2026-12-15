import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

/// The app's two Google Fonts ship with it, in `assets/google_fonts/`:
/// Figtree Regular (every text style; heavier weights are drawn from it) and
/// JetBrains Mono SemiBold (the audit history values). google_fonts finds them
/// by file name in the asset manifest, so nothing is downloaded, text renders
/// the same offline, and desktop never swaps fonts after the first frame.
///
/// The files are the exact ones google_fonts would fetch (their SHA-256 matches
/// the hash pinned in the package), so the look does not change. If a new
/// weight or family is used, add its file here, or it fails to load.
///
/// Call once, before `runApp`. Tests call it too (`test/flutter_test_config.dart`),
/// so no test ever reaches for the network.
void useBundledFonts({AssetBundle? bundle, String assetRoot = 'assets/google_fonts'}) {
  GoogleFonts.config.allowRuntimeFetching = false;
  final source = bundle ?? rootBundle;

  // Both fonts are under the SIL Open Font License, which travels with them.
  // Read only when the licence page is opened.
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(
      ['Figtree (font)'],
      await source.loadString('$assetRoot/OFL-Figtree.txt'),
    );
    yield LicenseEntryWithLineBreaks(
      ['JetBrains Mono (font)'],
      await source.loadString('$assetRoot/OFL-JetBrainsMono.txt'),
    );
  });
}
