import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/businessCompany/company_group_models.dart';
import 'package:nexora/screens/businessAndCompany/utils/company_group_utils.dart';

import '../helpers/company_group_fixtures.dart';

void main() {
  group('CompanyGroupModel', () {
    test('reads a list row', () {
      final group = CompanyGroupModel.fromJson({
        'id': 4,
        'name': 'TCL Group',
        'website': 'https://tclgroup.com',
        'headquarters_country': 'BD',
        'headquarters_city': 'Dhaka',
        'company_count': 3,
        'logo_url': 'https://cdn/x/logo.png',
        'small_logo_url': 'https://cdn/x/small.png',
        'created_at': '2025-03-14T10:30:00Z',
        'updated_at': '2025-03-15T10:30:00Z',
      });

      expect(group.id, 4);
      expect(group.name, 'TCL Group');
      expect(group.headquartersCountry, 'BD');
      expect(group.headquartersCity, 'Dhaka');
      expect(group.companyCount, 3);
      expect(group.avatarUrl, 'https://cdn/x/small.png');
      expect(group.createdAt, DateTime.utc(2025, 3, 14, 10, 30));
    });

    test('is lenient about missing and oddly typed fields', () {
      final group = CompanyGroupModel.fromJson({
        'id': '7',
        'name': 'Bare',
        'headquarters_country': null,
        'company_count': '2',
        'logo_url': '',
        'small_logo_url': null,
        'created_at': 'not a date',
      });

      expect(group.id, 7);
      expect(group.website, '');
      expect(group.headquartersCountry, '');
      expect(group.headquartersCity, '');
      expect(group.companyCount, 2);
      expect(group.avatarUrl, isNull);
      expect(group.createdAt, isNull);
    });

    test('the avatar falls back to the main logo', () {
      final group = CompanyGroupModel.fromJson({
        'id': 1,
        'name': 'A',
        'logo_url': 'https://cdn/x/logo.png',
      });

      expect(group.avatarUrl, 'https://cdn/x/logo.png');
    });
  });

  group('CompanyGroupDetailModel', () {
    test('reads the record with its companies and images', () {
      final details = CompanyGroupDetailModel.fromJson({
        'id': 4,
        'name': 'TCL Group',
        'description': 'Holding group',
        'website': 'https://tclgroup.com',
        'founded_date': '2018-04-02',
        'headquarters_country': 'BD',
        'headquarters_city': 'Dhaka',
        'logo': 'https://cdn/x/logo.png',
        'logo_url': 'https://cdn/x/logo.png',
        'big_logo_url': 'https://cdn/x/big.png',
        'small_logo_url': null,
        'favicon_url': 'https://cdn/x/fav.ico',
        'company_count': 2,
        'companies': [
          {'id': 10, 'name': 'Tanvir Constructions'},
          {'id': 11, 'name': 'Tanvir Textiles'},
        ],
        'created_at': '2025-03-14T10:30:00Z',
        'updated_at': '2025-04-02T09:05:00Z',
      });

      expect(details.foundedDate, DateTime(2018, 4, 2));
      expect(details.companies.map((c) => c.name), [
        'Tanvir Constructions',
        'Tanvir Textiles',
      ]);
      expect(
        details.assetUrl(CompanyGroupAsset.logo),
        'https://cdn/x/logo.png',
      );
      expect(
        details.assetUrl(CompanyGroupAsset.bigLogo),
        'https://cdn/x/big.png',
      );
      expect(details.assetUrl(CompanyGroupAsset.smallLogo), isNull);
      expect(
        details.assetUrl(CompanyGroupAsset.favicon),
        'https://cdn/x/fav.ico',
      );
    });

    test(
      'the founded date is a calendar date, whatever the time part says',
      () {
        final details = CompanyGroupDetailModel.fromJson({
          'id': 1,
          'name': 'A',
          'founded_date': '2018-04-02T23:30:00-08:00',
        });

        expect(details.foundedDate, DateTime(2018, 4, 2));
      },
    );

    test('a bare image field is used when its url is missing', () {
      final details = CompanyGroupDetailModel.fromJson({
        'id': 1,
        'name': 'A',
        'logo': 'https://cdn/x/logo.png',
        'favicon': '',
      });

      expect(details.logoUrl, 'https://cdn/x/logo.png');
      expect(details.faviconUrl, isNull);
    });

    test('has no founded date, companies or images when none are sent', () {
      final details = CompanyGroupDetailModel.fromJson({
        'id': 1,
        'name': 'A',
        'founded_date': null,
      });

      expect(details.foundedDate, isNull);
      expect(details.companies, isEmpty);
      expect(details.companyCount, 0);
      for (final asset in CompanyGroupAsset.values) {
        expect(details.assetUrl(asset), isNull);
      }
    });
  });

  test('a list response reads its paging', () {
    final response = CompanyGroupListResponseModel.fromJson({
      'count': 41,
      'total_pages': 3,
      'current_page': 2,
      'page_size': 20,
      'results': [
        {'id': 1, 'name': 'A'},
        'junk',
        {'id': 2, 'name': 'B'},
      ],
    });

    expect(response.count, 41);
    expect(response.totalPages, 3);
    expect(response.currentPage, 2);
    expect(response.results.map((g) => g.id), [1, 2]);
  });

  group('CompanyGroupFormData', () {
    final full = CompanyGroupFormData(
      name: '  TCL Group ',
      description: ' Holding ',
      website: 'https://tclgroup.com',
      foundedDate: DateTime(2018, 4, 2),
      headquartersCountry: 'BD',
      headquartersCity: ' Dhaka ',
    );

    test('a create sends only the fields that have a value', () {
      expect(full.toFields(forUpdate: false), {
        'name': 'TCL Group',
        'description': 'Holding',
        'website': 'https://tclgroup.com',
        'founded_date': '2018-04-02',
        'headquarters_country': 'BD',
        'headquarters_city': 'Dhaka',
      });
      expect(
        const CompanyGroupFormData(name: 'Only').toFields(forUpdate: false),
        {'name': 'Only'},
      );
    });

    test('an update sends every field, so an empty one clears the value', () {
      expect(
        const CompanyGroupFormData(name: 'Only').toFields(forUpdate: true),
        {
          'name': 'Only',
          'description': '',
          'website': '',
          'founded_date': '',
          'headquarters_country': '',
          'headquarters_city': '',
        },
      );
    });

    test('the date is zero-padded', () {
      final data = CompanyGroupFormData(
        name: 'A',
        foundedDate: DateTime(987, 1, 5),
      );

      expect(data.toFields(forUpdate: false)['founded_date'], '0987-01-05');
    });

    test('images are not part of the text fields', () {
      final data = CompanyGroupFormData(
        name: 'A',
        files: {CompanyGroupAsset.logo: TestImageFile('l.png')},
      );

      expect(data.toFields(forUpdate: true).keys, isNot(contains('logo')));
      expect(data.files.keys, [CompanyGroupAsset.logo]);
    });
  });

  group('CompanyGroupAsset', () {
    test('uses the multipart part names the API reads', () {
      expect(CompanyGroupAsset.values.map((a) => a.field), [
        'logo',
        'big_logo',
        'small_logo',
        'favicon',
      ]);
    });

    test('offers raster formats, and .ico only for the favicon', () {
      expect(CompanyGroupAsset.logo.allowedExtensions, [
        'png',
        'jpg',
        'jpeg',
        'webp',
      ]);
      expect(CompanyGroupAsset.favicon.allowedExtensions, contains('ico'));
      expect(CompanyGroupAsset.logo.allowedExtensions, isNot(contains('svg')));
    });
  });

  group('website helpers', () {
    test('a missing scheme becomes https', () {
      expect(normalizeWebsite('example.com'), 'https://example.com');
      expect(
        normalizeWebsite('  example.com/about '),
        'https://example.com/about',
      );
      expect(normalizeWebsite('http://example.com'), 'http://example.com');
      expect(normalizeWebsite('HTTPS://Example.com'), 'HTTPS://Example.com');
      expect(normalizeWebsite('   '), '');
    });

    test('accepts what the backend accepts', () {
      for (final ok in [
        '',
        'example.com',
        'https://example.com',
        'http://sub.example.co.uk/path?q=1',
        'localhost',
        'http://localhost:3000',
      ]) {
        expect(isValidWebsite(ok), isTrue, reason: ok);
      }
    });

    test('rejects what the backend would refuse', () {
      for (final bad in [
        'not a url',
        'ftp://example.com',
        'https://',
        'https://nodots',
        'https://example.',
        'exa mple.com',
      ]) {
        expect(isValidWebsite(bad), isFalse, reason: bad);
      }
    });

    test('is shown without its scheme and trailing slash', () {
      expect(websiteLabel('https://example.com/'), 'example.com');
      expect(websiteLabel('http://example.com/a/'), 'example.com/a');
      expect(websiteLabel('example.com'), 'example.com');
    });
  });

  group('formatHeadquarters', () {
    test('joins the parts that exist', () {
      expect(
        formatHeadquarters(city: 'Dhaka', countryName: 'Bangladesh'),
        'Dhaka, Bangladesh',
      );
      expect(
        formatHeadquarters(city: '', countryName: 'Bangladesh'),
        'Bangladesh',
      );
      expect(formatHeadquarters(city: ' Dhaka ', countryName: null), 'Dhaka');
      expect(formatHeadquarters(city: '', countryName: ''), isNull);
      expect(formatHeadquarters(), isNull);
    });
  });
}
