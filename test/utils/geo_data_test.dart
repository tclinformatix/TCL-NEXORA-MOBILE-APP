import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/utils/geo_data.dart';

import '../helpers/company_group_fixtures.dart';

// These read the real bundled assets (`assets/geo/`), so they also prove the
// pubspec declares them and the generator's output matches what the app parses.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('countries', () {
    test('lists every country sorted by name, with ISO-2 codes', () async {
      final countries = await GeoData().countries();

      expect(countries.length, greaterThan(200));
      final names = countries.map((c) => c.name).toList();
      expect(names.first.compareTo(names.last), lessThan(0));
      final bd = countries.firstWhere((c) => c.isoCode == 'BD');
      expect(bd.name, 'Bangladesh');
      expect(bd.currency, 'BDT');
      expect(bd.phoneCode, isNotEmpty);
      expect(countries.every((c) => c.isoCode.length == 2), isTrue);
    });

    test('country() finds by code, ignoring case and spaces', () async {
      final geo = GeoData();

      expect((await geo.country(' bd '))?.name, 'Bangladesh');
      expect(await geo.country('ZZ'), isNull);
      expect(await geo.country(null), isNull);
      expect(await geo.country(''), isNull);
    });

    test('the synchronous lookups wait for the list to load', () async {
      final geo = GeoData();

      expect(geo.isLoaded, isFalse);
      // Not loaded yet: the stored code is shown, never a blank.
      expect(geo.countryName('bd'), 'BD');
      expect(geo.countryByCode('BD'), isNull);

      await geo.countries();

      expect(geo.isLoaded, isTrue);
      expect(geo.countryName('bd'), 'Bangladesh');
      expect(geo.countryName(' BD '), 'Bangladesh');
      expect(geo.countryFlag('BD'), isNotEmpty);
      expect(geo.countryByCode('BD')?.name, 'Bangladesh');
    });

    test('an unknown or empty code is shown as given', () async {
      final geo = GeoData();
      await geo.countries();

      expect(geo.countryName('zz'), 'ZZ');
      expect(geo.countryName(''), '');
      expect(geo.countryName(null), '');
      expect(geo.countryFlag('ZZ'), '');
    });
  });

  group('cities', () {
    test('a country\'s cities are sorted and unique', () async {
      final cities = await GeoData().cityNamesOf('BD');

      expect(cities, contains('Dhaka'));
      expect(cities, contains('Chittagong'));
      expect(cities.toSet().length, cities.length);
      // Pre-sorted by the generator, so the app never sorts at runtime.
      expect(cities.indexOf('Chittagong'), lessThan(cities.indexOf('Dhaka')));
    });

    test('a name in several states is listed once country-wide', () async {
      final geo = GeoData();
      final all = await geo.cityNamesOf('US');
      final springfields = all.where((n) => n == 'Springfield');

      expect(springfields.length, 1);
      expect(all.toSet().length, all.length);
    });

    test('a state narrows the list to its own cities', () async {
      final geo = GeoData();

      final texas = await geo.citiesOf('US', stateCode: 'TX');

      expect(texas.map((c) => c.name), contains('Austin'));
      expect(texas.every((c) => c.stateCode == 'TX'), isTrue);
      expect(texas.every((c) => c.countryCode == 'US'), isTrue);
      final all = await geo.citiesOf('US');
      expect(texas.length, lessThan(all.length));
    });

    test('lookups ignore the code\'s case', () async {
      final geo = GeoData();

      expect(await geo.cityNamesOf('bd'), await geo.cityNamesOf('BD'));
    });

    test('no country, or one without cities, is an empty list', () async {
      final geo = GeoData();

      expect(await geo.citiesOf(null), isEmpty);
      expect(await geo.citiesOf(''), isEmpty);
      // Antarctica is in the dataset with no cities: a real file, not an error.
      expect(await geo.citiesOf('AQ'), isEmpty);
    });

    test('a code that is not a country is an error, not "no cities"', () {
      expect(GeoData().citiesOf('ZZ'), throwsA(isA<FlutterError>()));
    });
  });

  group('states', () {
    test('lists a country\'s states sorted by name', () async {
      final states = await GeoData().statesOf('US');

      expect(states.map((s) => s.isoCode), contains('TX'));
      expect(states.firstWhere((s) => s.isoCode == 'TX').name, 'Texas');
      expect(states.every((s) => s.countryCode == 'US'), isTrue);
    });

    test('none for no country or one without states', () async {
      final geo = GeoData();

      expect(await geo.statesOf(null), isEmpty);
      expect(await geo.statesOf('AQ'), isEmpty);
    });
  });

  group('loading', () {
    test('each file is read once and then served from memory', () async {
      final bundle = FailingAssetBundle(fallback: rootBundle, failures: 0);
      final geo = GeoData(bundle: bundle);

      await geo.countries();
      await geo.countries();
      expect(bundle.reads, 1);

      await geo.citiesOf('BD');
      await geo.statesOf('BD');
      await geo.cityNamesOf('BD');
      expect(bundle.reads, 2);

      await geo.citiesOf('US');
      expect(bundle.reads, 3);
    });

    test('concurrent first calls share one read', () async {
      final bundle = FailingAssetBundle(fallback: rootBundle, failures: 0);
      final geo = GeoData(bundle: bundle);

      await Future.wait([geo.countries(), geo.countries(), geo.countries()]);
      await Future.wait([geo.citiesOf('BD'), geo.statesOf('BD')]);

      expect(bundle.reads, 2);
    });

    test('a failed countries load is retried by the next call', () async {
      final bundle = FailingAssetBundle(fallback: rootBundle);
      final geo = GeoData(bundle: bundle);

      await expectLater(geo.countries(), throwsA(isA<FlutterError>()));
      expect(geo.isLoaded, isFalse);

      expect((await geo.countries()).length, greaterThan(200));
      expect(geo.isLoaded, isTrue);
    });

    test('a failed region load is retried by the next call', () async {
      final bundle = FailingAssetBundle(fallback: rootBundle);
      final geo = GeoData(bundle: bundle);

      await expectLater(geo.citiesOf('BD'), throwsA(isA<FlutterError>()));

      expect(await geo.cityNamesOf('BD'), contains('Dhaka'));
    });
  });
}
