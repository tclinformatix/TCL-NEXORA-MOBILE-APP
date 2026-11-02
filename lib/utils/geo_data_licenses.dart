import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The name the licence page lists the bundled country / state / city data under.
const String geoDataLicensePackage =
    'Countries States Cities Database (country, state and city data)';

const String _unicodePackage = 'Unicode CLDR (country names)';

/// Adds the licences of the data bundled in `assets/geo/` to Flutter's
/// [LicenseRegistry], so they appear on the standard licence page
/// (`showLicensePage`) next to the licences of the app's packages.
///
/// The files are written by `tool/generate_geo_data.mjs` into
/// `assets/geo/licenses/` and are read **only when the licence page is opened**
/// (the registry calls the collector lazily), so this costs nothing at start-up.
/// Call it once, before `runApp`.
///
/// ODbL requires the attribution, the licence text and the third-party credits
/// to travel with the data; this is how they reach the user of the app.
void registerGeoDataLicenses({
  AssetBundle? bundle,
  String assetRoot = 'assets/geo/licenses',
}) {
  final source = bundle ?? rootBundle;

  LicenseRegistry.addLicense(() async* {
    final notice = await source.loadString('$assetRoot/NOTICE.txt');
    final odbl = await source.loadString('$assetRoot/ODbL-1.0.txt');
    final sources = await source.loadString('$assetRoot/SOURCES.txt');
    final unicode = await source.loadString('$assetRoot/Unicode-3.0.txt');

    yield LicenseEntryWithLineBreaks([geoDataLicensePackage], '$notice\n$odbl');
    yield LicenseEntryWithLineBreaks([
      geoDataLicensePackage,
    ], 'THIRD-PARTY SOURCES AND CREDITS\n\n$sources');
    yield LicenseEntryWithLineBreaks([_unicodePackage], unicode);
  });
}
