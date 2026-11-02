import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/businessCompany/company_models.dart';

Map<String, String> _asMap(List<MapEntry<String, String>> fields) => {
  for (final entry in fields) entry.key: entry.value,
};

List<String> _all(List<MapEntry<String, String>> fields, String key) => [
  for (final entry in fields)
    if (entry.key == key) entry.value,
];

void main() {
  group('CompanyModel.fromJson', () {
    test('reads a list row', () {
      final model = CompanyModel.fromJson({
        'id': 3,
        'name': 'Tanvir Constructions',
        'short_name': 'TCL',
        'company_type': 'PLC',
        'company_type_display': 'Private Limited Company',
        'company_group': 7,
        'company_group_name': 'TCL Group',
        'is_parent_company': true,
        'email': 'a@b.co',
        'phone': '123',
        'city': 'Dhaka',
        'country': 'BD',
        'status': 'ACTIVE',
        'status_display': 'Active',
        'logo_url': 'https://x/logo.png',
        'small_logo_url': 'https://x/small.png',
        'created_at': '2025-03-14T10:30:00Z',
        'updated_at': '2025-03-15T10:30:00Z',
      });

      expect(model.id, 3);
      expect(model.companyGroupId, 7);
      expect(model.isParentCompany, isTrue);
      expect(model.country, 'BD');
      expect(model.typeLabel, 'Private Limited Company');
      expect(model.statusLabel, 'Active');
      // The small logo is the avatar; the big one is the fallback.
      expect(model.avatarUrl, 'https://x/small.png');
      expect(model.createdAt, isNotNull);
    });

    test('a sparse row falls back instead of throwing', () {
      final model = CompanyModel.fromJson({
        'id': '5',
        'company_type': 'LLC',
        'company_group': null,
        'country': null,
        'status': 'ACTIVE',
        'logo_url': '  ',
      });

      expect(model.id, 5);
      expect(model.name, '');
      expect(model.companyGroupId, isNull);
      expect(model.country, '');
      expect(model.isParentCompany, isFalse);
      // No display text: the stored code is shown.
      expect(model.typeLabel, 'LLC');
      expect(model.statusLabel, 'ACTIVE');
      expect(model.avatarUrl, isNull);
    });
  });

  group('CompanyDetailModel.fromJson', () {
    test('reads the details, the sisters and the images', () {
      final model = CompanyDetailModel.fromJson({
        'id': 3,
        'name': 'Tanvir Constructions',
        'company_type': 'PLC',
        'company_type_display': 'Private Limited Company',
        'company_group': 7,
        'company_group_name': 'TCL Group',
        'is_parent_company': false,
        'is_sister_concern': true,
        'sister_companies': [
          {'id': 2, 'name': 'Apex Textiles'},
        ],
        'founded_date': '2018-04-02',
        'country': 'BD',
        'full_address': 'Road 1, Dhaka, Bangladesh',
        'status': 'ACTIVE',
        'logo': 'https://x/stored-logo.png',
        'logo_url': 'https://x/logo.png',
        'favicon': 'https://x/fav.ico',
        'created_at': '2025-03-14T10:30:00Z',
      });

      expect(model.isSisterConcern, isTrue);
      expect(model.sisterCompanies.single.name, 'Apex Textiles');
      // A calendar date, at local midnight whatever the timezone.
      expect(model.foundedDate, DateTime(2018, 4, 2));
      expect(model.fullAddress, 'Road 1, Dhaka, Bangladesh');
      // `*_url` wins over the bare field, which is only a fallback.
      expect(model.assetUrl(CompanyAsset.logo), 'https://x/logo.png');
      expect(model.assetUrl(CompanyAsset.favicon), 'https://x/fav.ico');
      expect(model.assetUrl(CompanyAsset.bigLogo), isNull);
    });

    test('pairs each industry id with its name', () {
      final model = CompanyDetailModel.fromJson({
        'id': 1,
        'company_type': 'LLC',
        'status': 'ACTIVE',
        'industries': [4, '9'],
        'industries_names': ['Retail', 'Media'],
      });

      expect(model.industries.map((i) => i.id), [4, 9]);
      expect(model.industries.map((i) => i.name), ['Retail', 'Media']);
    });

    test('names that do not line up with the ids are not guessed at', () {
      final model = CompanyDetailModel.fromJson({
        'id': 1,
        'company_type': 'LLC',
        'status': 'ACTIVE',
        'industries': [4, 9],
        'industries_names': ['Retail'],
      });

      expect(model.industries.map((i) => i.id), [4, 9]);
      expect(model.industries.map((i) => i.name), [
        'Industry #4',
        'Industry #9',
      ]);
    });

    test('an empty record reads as empty values, not errors', () {
      final model = CompanyDetailModel.fromJson({});

      expect(model.name, '');
      expect(model.industries, isEmpty);
      expect(model.sisterCompanies, isEmpty);
      expect(model.foundedDate, isNull);
      for (final asset in CompanyAsset.values) {
        expect(model.assetUrl(asset), isNull);
      }
    });
  });

  group('CompanyUtilsResponse.fromJson', () {
    test('reads the choice maps', () {
      final utils = CompanyUtilsResponse.fromJson({
        'company_type': {'PLC': 'Private Limited Company', 'LLC': 'LLC Ltd'},
        'status': {'ACTIVE': 'Active'},
      });

      expect(utils.companyTypes.map((c) => c.value), ['PLC', 'LLC']);
      expect(utils.companyTypes.first.label, 'Private Limited Company');
      expect(utils.statuses.single.label, 'Active');
      // A flag that was not sent leaves its part absent, not empty.
      expect(utils.companyGroups, isNull);
      expect(utils.industries, isNull);
    });

    test('reads the paged group and industry lists', () {
      final utils = CompanyUtilsResponse.fromJson({
        'company_group': {
          'count': 25,
          'next': 'http://x/utils/?company_group=true&company_group_page=2',
          'results': [
            {'id': 7, 'name': 'TCL Group'},
          ],
        },
        'industry': {'count': 0, 'next': null, 'results': <dynamic>[]},
      });

      final groups = utils.companyGroups!;
      expect(groups.results.single.name, 'TCL Group');
      expect(groups.hasMore, isTrue);
      expect(groups.nextPageQueryParams?['company_group_page'], '2');
      expect(utils.industries!.results, isEmpty);
      expect(utils.industries!.hasMore, isFalse);
    });
  });

  group('CompanyFormData.toFields', () {
    const bare = CompanyFormData(name: ' Acme ', companyType: 'LLC');

    test('a create sends only what has a value', () {
      final fields = bare.toFields(forUpdate: false);

      expect(_asMap(fields), {
        'name': 'Acme',
        'company_type': 'LLC',
        'status': 'ACTIVE',
        'is_parent_company': 'false',
      });
    });

    test('an update sends every text field, so an empty one clears', () {
      final map = _asMap(bare.toFields(forUpdate: true));

      expect(map['legal_name'], '');
      expect(map['company_group'], '');
      expect(map['founded_date'], '');
      expect(map['country'], '');
      expect(map['name'], 'Acme');
      expect(map['is_parent_company'], 'false');
    });

    test('carries the group, the date and every industry as its own part', () {
      final fields = CompanyFormData(
        name: 'Acme',
        companyType: 'PLC',
        companyGroupId: 7,
        isParentCompany: true,
        foundedDate: DateTime(2018, 4, 2),
        industryIds: const [1, 4],
        country: 'BD',
        city: 'Dhaka',
      ).toFields(forUpdate: false);

      final map = _asMap(fields);
      expect(map['company_group'], '7');
      expect(map['is_parent_company'], 'true');
      expect(map['founded_date'], '2018-04-02');
      expect(map['country'], 'BD');
      expect(_all(fields, 'industries'), ['1', '4']);
    });

    test('no industries sends no industries part at all', () {
      expect(_all(bare.toFields(forUpdate: true), 'industries'), isEmpty);
    });
  });

  test('every asset offers the same image types, a favicon also .ico', () {
    expect(CompanyAsset.logo.allowedExtensions, ['png', 'jpg', 'jpeg', 'webp']);
    expect(CompanyAsset.favicon.allowedExtensions, contains('ico'));
    expect(CompanyAsset.values.map((a) => a.field), [
      'logo',
      'big_logo',
      'small_logo',
      'monochrome_logo',
      'favicon',
    ]);
  });
}
