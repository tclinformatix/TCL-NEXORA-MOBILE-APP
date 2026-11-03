import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/businessCompany/company_location_models.dart';

void main() {
  group('CompanyLocationUtilsResponse', () {
    test('reads the companies and the location types choices map', () {
      final utils = CompanyLocationUtilsResponse.fromJson({
        'companies': [
          {'id': 1, 'name': 'Tanvir Constructions', 'short_name': 'TCL'},
          {'id': 2, 'name': 'Apex Textiles', 'short_name': null},
        ],
        'location_type': {'HQ': 'Headquarters', 'SITE': 'Site'},
      });

      expect(utils.companies.map((c) => c.id), [1, 2]);
      expect(utils.companies.first.shortName, 'TCL');
      expect(utils.companies.last.shortName, '');
      expect(utils.locationTypes.map((t) => t.value), ['HQ', 'SITE']);
      expect(utils.locationTypes.first.label, 'Headquarters');
    });

    test('also reads types sent as a value / label list', () {
      final utils = CompanyLocationUtilsResponse.fromJson({
        'location_type': [
          {'value': 'HQ', 'label': 'Headquarters'},
          {'value': 'SITE'},
          {'label': 'No value'},
        ],
      });

      expect(utils.locationTypes.map((t) => t.value), ['HQ', 'SITE']);
      expect(utils.locationTypes.last.label, 'SITE');
    });

    test('a response with neither is empty, not an error', () {
      final utils = CompanyLocationUtilsResponse.fromJson({});

      expect(utils.companies, isEmpty);
      expect(utils.locationTypes, isEmpty);
    });
  });

  group('CompanyLocationListItem', () {
    test('reads a list row', () {
      final item = CompanyLocationListItem.fromJson({
        'id': '7',
        'name': 'Head Office',
        'short_name': 'HQ',
        'location_code': 'TCL-HQ-001',
        'company': 1,
        'company_name': 'Tanvir Constructions',
        'location_type': 'HQ',
        'location_type_display': 'Headquarters',
        'city': 'Dhaka',
        'country': 'BD',
        'phone': '+8801700000000',
        'email': 'hq@tcl.com',
        'is_active': true,
        'created_at': '2025-03-14T10:30:00Z',
      });

      expect(item.id, 7);
      expect(item.companyId, 1);
      expect(item.typeLabel, 'Headquarters');
      expect(item.statusLabel, 'Active');
      expect(item.createdAt, isNotNull);
    });

    test('is inactive only when the API says so', () {
      expect(
        CompanyLocationListItem.fromJson({'is_active': false}).isActive,
        isFalse,
      );
      expect(CompanyLocationListItem.fromJson({}).isActive, isTrue);
      expect(
        CompanyLocationListItem.fromJson({'is_active': false}).statusLabel,
        'Inactive',
      );
    });

    test('the type falls back to the stored code, and nulls to empty', () {
      final item = CompanyLocationListItem.fromJson({
        'id': 1,
        'location_type': 'SITE',
        'short_name': null,
        'city': null,
      });

      expect(item.typeLabel, 'SITE');
      expect(item.shortName, '');
      expect(item.city, '');
    });

    test('the list response reads its paging', () {
      final response = CompanyLocationListResponseModel.fromJson({
        'count': 45,
        'total_pages': 3,
        'current_page': 2,
        'page_size': 20,
        'results': [
          {'id': 1, 'name': 'A'},
          'not a map',
        ],
      });

      expect(response.count, 45);
      expect(response.totalPages, 3);
      expect(response.currentPage, 2);
      expect(response.results.length, 1);
    });
  });

  group('CompanyLocationDetailModel', () {
    test('reads the whole record', () {
      final details = CompanyLocationDetailModel.fromJson({
        'id': 3,
        'name': 'Head Office',
        'location_code': 'TCL-HQ-001',
        'location_id_prefix': '101',
        'company': 1,
        'company_name': 'Tanvir Constructions',
        'location_type': 'HQ',
        'location_type_display': 'Headquarters',
        'address_line1': 'Road 1',
        'address_line2': '',
        'city': 'Dhaka',
        'state_province': 'Dhaka Division',
        'postal_code': '1212',
        'country': 'BD',
        'full_address': 'Road 1, Dhaka, Bangladesh',
        'phone': '+8801700000000',
        'email': 'hq@tcl.com',
        'opening_date': '2018-04-02',
        'is_active': true,
        'created_at': '2025-03-14T10:30:00Z',
        'updated_at': '2025-04-02T09:05:00Z',
      });

      expect(details.locationIdPrefix, '101');
      expect(details.companyId, 1);
      expect(details.fullAddress, 'Road 1, Dhaka, Bangladesh');
      expect(details.typeLabel, 'Headquarters');
      expect(details.updatedAt, isNotNull);
    });

    test('the opening date is a calendar date at local midnight', () {
      final details = CompanyLocationDetailModel.fromJson({
        'id': 1,
        'opening_date': '2018-04-02T23:30:00Z',
      });

      expect(details.openingDate, DateTime(2018, 4, 2));
    });

    test('no opening date, or a malformed one, is null', () {
      expect(
        CompanyLocationDetailModel.fromJson({'opening_date': null}).openingDate,
        isNull,
      );
      expect(
        CompanyLocationDetailModel.fromJson({
          'opening_date': 'soon',
        }).openingDate,
        isNull,
      );
    });
  });

  group('CompanyLocationFormData.toJson', () {
    test('sends every field, in the names the API reads', () {
      final json = CompanyLocationFormData(
        companyId: 1,
        name: 'Head Office',
        shortName: 'HQ',
        locationType: 'HQ',
        locationIdPrefix: '101',
        openingDate: DateTime(2018, 4, 2),
        isActive: false,
        country: 'BD',
        city: 'Dhaka',
        addressLine1: 'Road 1',
        addressLine2: 'Floor 4',
        stateProvince: 'Dhaka Division',
        postalCode: '1212',
        phone: '+8801700000000',
        email: 'hq@tcl.com',
      ).toJson();

      expect(json, {
        'company': 1,
        'name': 'Head Office',
        'short_name': 'HQ',
        'location_type': 'HQ',
        'location_id_prefix': '101',
        'opening_date': '2018-04-02',
        'is_active': false,
        'country': 'BD',
        'city': 'Dhaka',
        'address_line1': 'Road 1',
        'address_line2': 'Floor 4',
        'state_province': 'Dhaka Division',
        'postal_code': '1212',
        'phone': '+8801700000000',
        'email': 'hq@tcl.com',
      });
    });

    test(
      'an optional field left empty is sent empty, a missing date as null',
      () {
        final json = const CompanyLocationFormData(
          companyId: 1,
          name: 'Site',
          locationType: 'SITE',
          locationIdPrefix: '5',
          country: 'BD',
          city: 'Dhaka',
          addressLine1: 'Road 1',
        ).toJson();

        expect(json['opening_date'], isNull);
        expect(json['short_name'], '');
        expect(json['phone'], '');
        expect(json['is_active'], isTrue);
      },
    );
  });

  test('history module data reads the model name and id', () {
    final data = CompanyLocationHistoryByIdData.fromJson({
      'model_name': 'CompanyLocation',
      'record_id': 5,
    });

    expect(data.modelName, 'CompanyLocation');
    expect(data.recordId, '5');
  });
}
