import 'dart:convert';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Offline country / state / city lists, for any selector that needs them.
///
/// The backend has no endpoints for these (a company group stores the country's
/// ISO-2 code and the city as free text), so the web ships the
/// `country-state-city` package, which is built from the Countries States
/// Cities Database; the app ships that database (ODbL 1.0) as assets under
/// `assets/geo/`, built by `tool/generate_geo_data.mjs`. The ISO-2 country codes
/// the two clients store are therefore identical. The licence notices live in
/// `assets/geo/licenses/` and are shown by the app's licence page (see
/// `registerGeoDataLicenses`).
///
/// ```dart
/// final geo = GeoData.instance;
/// final countries = await geo.countries();          // for a country picker
/// final cities = await geo.citiesOf('BD');           // for a city picker
/// final states = await geo.statesOf('US');
/// final austin = await geo.citiesOf('US', stateCode: 'TX');
/// geo.countryName('BD');                             // 'Bangladesh', sync
/// ```
///
/// Countries load once (about 22 KB). States and cities load **per country**,
/// on first use, and are cached; a failed load is not cached, so the next call
/// retries. Once something is cached, asking for it again completes
/// synchronously (a [SynchronousFuture]), so a picker opened a second time has
/// its options on the first frame instead of flashing a loading state.
/// Lookups by code ignore case and surrounding spaces.
class GeoData {
  /// [bundle] defaults to [rootBundle]; tests pass their own.
  GeoData({AssetBundle? bundle, this.assetRoot = 'assets/geo'})
    : _bundle = bundle ?? rootBundle;

  /// The app-wide instance.
  static final GeoData instance = GeoData();

  final AssetBundle _bundle;

  /// The folder holding `countries.json` and `regions/<ISO>.json`.
  final String assetRoot;

  Future<List<GeoCountry>>? _countriesFuture;
  List<GeoCountry>? _countries;
  Map<String, GeoCountry> _countriesByCode = const {};
  final Map<String, Future<_GeoRegion>> _regions = {};
  final Map<String, _GeoRegion> _loadedRegions = {};

  /// Normalises an ISO code the way every lookup does.
  static String normalizeCode(String? code) =>
      (code ?? '').trim().toUpperCase();

  // ── Countries ─────────────────────────────────────────────────────────────

  /// Every country, sorted by name.
  Future<List<GeoCountry>> countries() {
    final loaded = _countries;
    if (loaded != null) return SynchronousFuture(loaded);
    final cached = _countriesFuture;
    if (cached != null) return cached;
    final future = _loadCountries();
    _countriesFuture = future;
    // A failure must not stick: let the next call try again.
    future.catchError((Object _) {
      if (identical(_countriesFuture, future)) _countriesFuture = null;
      return const <GeoCountry>[];
    });
    return future;
  }

  Future<List<GeoCountry>> _loadCountries() async {
    final raw = await _bundle.loadString('$assetRoot/countries.json');
    final decoded = jsonDecode(raw);
    final list = <GeoCountry>[
      if (decoded is List)
        for (final item in decoded)
          if (item is Map<String, dynamic>) GeoCountry.fromJson(item),
    ];
    _countries = List.unmodifiable(list);
    _countriesByCode = {for (final c in list) c.isoCode: c};
    return _countries!;
  }

  /// Whether [countries] has finished, so the synchronous lookups
  /// ([countryName], [countryFlag], [countryByCode]) can answer.
  bool get isLoaded => _countries != null;

  /// The countries if they have loaded, else `null`: for a widget that wants
  /// them in `initState` without waiting a frame.
  List<GeoCountry>? get loadedCountries => _countries;

  /// The country with this ISO-2 code, or `null` when unknown.
  Future<GeoCountry?> country(String? code) async {
    await countries();
    return _countriesByCode[normalizeCode(code)];
  }

  /// Synchronous [country]: `null` until [countries] has loaded, and for an
  /// unknown code.
  GeoCountry? countryByCode(String? code) =>
      _countriesByCode[normalizeCode(code)];

  /// The country's name for display. Before the countries have loaded, or for
  /// a code that is not in the dataset, the code itself (upper-cased), so a
  /// stored value is never hidden; an empty code gives an empty string.
  String countryName(String? code) {
    final normalized = normalizeCode(code);
    return _countriesByCode[normalized]?.name ?? normalized;
  }

  /// The country's flag emoji, or an empty string.
  String countryFlag(String? code) => countryByCode(code)?.flag ?? '';

  // ── States and cities ─────────────────────────────────────────────────────

  /// The states / provinces / divisions of a country, sorted by name. Empty for
  /// a country the dataset has none for.
  Future<List<GeoState>> statesOf(String? countryCode) async {
    final code = normalizeCode(countryCode);
    if (code.isEmpty) return const [];
    return (await _region(code)).states;
  }

  /// The cities of a country, sorted by name.
  ///
  /// With no [stateCode] the names are **de-duplicated** (the same name can
  /// exist in several states, and a country-wide picker should list it once,
  /// as the web does). With a [stateCode] only that state's cities are
  /// returned.
  Future<List<GeoCity>> citiesOf(
    String? countryCode, {
    String? stateCode,
  }) async {
    final code = normalizeCode(countryCode);
    if (code.isEmpty) return const [];
    final region = await _region(code);

    final state = (stateCode ?? '').trim();
    if (state.isNotEmpty) {
      return [
        for (final city in region.cities)
          if (city.stateCode == state) city,
      ];
    }
    final seen = <String>{};
    return [
      for (final city in region.cities)
        if (seen.add(city.name)) city,
    ];
  }

  /// [citiesOf] as plain names, which is all a company group needs.
  Future<List<String>> cityNamesOf(
    String? countryCode, {
    String? stateCode,
  }) async {
    final cities = await citiesOf(countryCode, stateCode: stateCode);
    return [for (final city in cities) city.name];
  }

  Future<_GeoRegion> _region(String countryCode) {
    final loaded = _loadedRegions[countryCode];
    if (loaded != null) return SynchronousFuture(loaded);
    final cached = _regions[countryCode];
    if (cached != null) return cached;
    final future = _loadRegion(countryCode);
    _regions[countryCode] = future;
    future.catchError((Object _) {
      if (identical(_regions[countryCode], future)) {
        _regions.remove(countryCode);
      }
      return _GeoRegion.empty;
    });
    return future;
  }

  Future<_GeoRegion> _loadRegion(String countryCode) async {
    final raw = await _bundle.loadString(
      '$assetRoot/regions/$countryCode.json',
    );
    final region = raw.length < _isolateThreshold
        ? _parseRegion(raw, countryCode)
        : await _parseRegionInIsolate(raw, countryCode);
    _loadedRegions[countryCode] = region;
    return region;
  }

  /// Below this many characters, decoding costs less than starting an isolate.
  static const _isolateThreshold = 50 * 1024;

  // Static, so the isolate is sent the text and not this object.
  static Future<_GeoRegion> _parseRegionInIsolate(String raw, String code) =>
      Isolate.run(() => _parseRegion(raw, code));

  static _GeoRegion _parseRegion(String raw, String countryCode) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) return _GeoRegion.empty;

    final states = <GeoState>[];
    for (final item in decoded['states'] as List<dynamic>? ?? const []) {
      if (item is List && item.length >= 2) {
        states.add(
          GeoState(
            isoCode: item[0].toString(),
            name: item[1].toString(),
            countryCode: countryCode,
          ),
        );
      }
    }
    final cities = <GeoCity>[];
    for (final item in decoded['cities'] as List<dynamic>? ?? const []) {
      if (item is List && item.isNotEmpty) {
        cities.add(
          GeoCity(
            name: item[0].toString(),
            stateCode: item.length > 1 ? item[1].toString() : '',
            countryCode: countryCode,
          ),
        );
      }
    }
    return _GeoRegion(
      List.unmodifiable(states),
      List.unmodifiable(cities),
    );
  }
}

class _GeoRegion {
  final List<GeoState> states;
  final List<GeoCity> cities;

  const _GeoRegion(this.states, this.cities);

  static const empty = _GeoRegion([], []);
}

class GeoCountry {
  /// ISO 3166-1 alpha-2 ("BD"): the value the backend stores.
  final String isoCode;
  final String name;

  /// Flag emoji, empty when the dataset has none.
  final String flag;
  final String phoneCode;
  final String currency;

  const GeoCountry({
    required this.isoCode,
    required this.name,
    this.flag = '',
    this.phoneCode = '',
    this.currency = '',
  });

  factory GeoCountry.fromJson(Map<String, dynamic> json) {
    return GeoCountry(
      isoCode: GeoData.normalizeCode(json['isoCode']?.toString()),
      name: json['name']?.toString() ?? '',
      flag: json['flag']?.toString() ?? '',
      phoneCode: json['phoneCode']?.toString() ?? '',
      currency: json['currency']?.toString() ?? '',
    );
  }
}

class GeoState {
  /// The state's code within its country ("TX"; numeric for some countries).
  final String isoCode;
  final String name;
  final String countryCode;

  const GeoState({
    required this.isoCode,
    required this.name,
    required this.countryCode,
  });
}

class GeoCity {
  final String name;

  /// The [GeoState.isoCode] it belongs to; empty when the dataset has none.
  final String stateCode;
  final String countryCode;

  const GeoCity({
    required this.name,
    required this.stateCode,
    required this.countryCode,
  });
}
