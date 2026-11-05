import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/businessCompany/company_relationship_models.dart';

void main() {
  group('CompanyRelationshipUtilsResponse', () {
    test('reads the companies and the relationship types choices map', () {
      final utils = CompanyRelationshipUtilsResponse.fromJson({
        'companies': [
          {'id': 1, 'name': 'Tanvir Constructions', 'short_name': 'TCL'},
          {'id': 2, 'name': 'Apex Textiles'},
          {'id': 0, 'name': 'Ignored'},
        ],
        'user_companies': [
          {'id': 1, 'name': 'Tanvir Constructions'},
        ],
        'relationship_types': {
          'SUBSIDIARY': 'Subsidiary',
          'SISTER': 'Sister Concern',
        },
      });

      expect(utils.companies.map((c) => c.id), [1, 2]);
      expect(utils.companies.first.shortName, 'TCL');
      expect(utils.companies.last.shortName, '');
      expect(utils.relationshipTypes.map((t) => t.value), [
        'SUBSIDIARY',
        'SISTER',
      ]);
      expect(utils.relationshipTypes.last.label, 'Sister Concern');
    });

    test('also reads types sent as value / label maps or pairs', () {
      final asMaps = CompanyRelationshipUtilsResponse.fromJson({
        'relationship_types': [
          {'value': 'VENDOR', 'label': 'Vendor'},
          {'label': 'No value'},
        ],
      });
      expect(asMaps.relationshipTypes.single.value, 'VENDOR');

      final asPairs = CompanyRelationshipUtilsResponse.fromJson({
        'relationship_types': [
          ['CLIENT', 'Client'],
          ['OTHER'],
        ],
      });
      expect(asPairs.relationshipTypes.map((t) => t.label), [
        'Client',
        'OTHER',
      ]);
    });

    test('a response with neither is empty, not an error', () {
      final utils = CompanyRelationshipUtilsResponse.fromJson({});
      expect(utils.companies, isEmpty);
      expect(utils.relationshipTypes, isEmpty);
    });
  });

  group('CompanyRelationshipListItem', () {
    test('reads a list row', () {
      final item = CompanyRelationshipListItem.fromJson({
        'id': 7,
        'from_company': 1,
        'from_company_name': 'Tanvir Constructions',
        'to_company': 2,
        'to_company_name': 'Apex Textiles',
        'relationship_type': 'SUBSIDIARY',
        'relationship_type_display': 'Subsidiary',
        'ownership_percentage': '51.00',
        'start_date': '2020-01-15',
        'end_date': null,
        'description': 'Majority holding',
        'is_active': true,
        'created_at': '2025-03-14T10:30:00Z',
        'updated_at': '2025-03-15T10:30:00Z',
      });

      expect(item.id, 7);
      expect(item.fromCompanyId, 1);
      expect(item.toCompanyName, 'Apex Textiles');
      expect(item.typeLabel, 'Subsidiary');
      expect(item.ownershipPercentage, 51);
      expect(item.startDate, DateTime(2020, 1, 15));
      expect(item.endDate, isNull);
      expect(item.description, 'Majority holding');
      expect(item.isActive, isTrue);
      expect(item.statusLabel, 'Active');
      expect(item.title, 'Tanvir Constructions → Apex Textiles');
      expect(item.createdAt, isNotNull);
    });

    test('the stake is read from a string or a number, or is absent', () {
      double? stake(dynamic raw) => CompanyRelationshipListItem.fromJson({
        'ownership_percentage': raw,
      }).ownershipPercentage;

      expect(stake('12.50'), 12.5);
      expect(stake(40), 40);
      expect(stake(33.3), 33.3);
      expect(stake(null), isNull);
      expect(stake(''), isNull);
      expect(stake('n/a'), isNull);
    });

    test('is expired only when the API says so', () {
      expect(
        CompanyRelationshipListItem.fromJson({'is_active': false}).isActive,
        isFalse,
      );
      expect(
        CompanyRelationshipListItem.fromJson({'is_active': false}).statusLabel,
        'Expired',
      );
      expect(CompanyRelationshipListItem.fromJson({}).isActive, isTrue);
    });

    test('the type falls back to the stored code, and nulls to empty', () {
      final item = CompanyRelationshipListItem.fromJson({
        'id': '9',
        'relationship_type': 'VENDOR',
        'from_company_name': null,
      });

      expect(item.id, 9);
      expect(item.typeLabel, 'VENDOR');
      expect(item.fromCompanyName, '');
      expect(item.title, 'Company → Company');
    });

    test('dates are calendar dates at local midnight; bad ones are null', () {
      final item = CompanyRelationshipListItem.fromJson({
        'start_date': '2024-12-31T23:30:00Z',
        'end_date': 'soon',
      });

      expect(item.startDate, DateTime(2024, 12, 31));
      expect(item.endDate, isNull);
    });

    test('the list response reads its paging', () {
      final response = CompanyRelationshipListResponseModel.fromJson({
        'count': 41,
        'total_pages': 3,
        'current_page': 2,
        'page_size': 20,
        'results': [
          {'id': 1, 'relationship_type': 'SISTER'},
          'junk',
          {'id': 2, 'relationship_type': 'PARTNER'},
        ],
      });

      expect(response.count, 41);
      expect(response.totalPages, 3);
      expect(response.currentPage, 2);
      expect(response.results.map((r) => r.id), [1, 2]);
    });
  });

  group('CompanyRelationshipDetailModel', () {
    test('reads the row and the two short names', () {
      final details = CompanyRelationshipDetailModel.fromJson({
        'id': 3,
        'from_company': 1,
        'from_company_name': 'Tanvir Constructions',
        'from_company_short_name': 'TCL',
        'to_company': 2,
        'to_company_name': 'Apex Textiles',
        'to_company_short_name': 'APX',
        'relationship_type': 'SUBSIDIARY',
        'relationship_type_display': 'Subsidiary',
        'ownership_percentage': '75.50',
        'start_date': '2020-01-15',
        'end_date': '2030-06-30',
        'description': 'Held through the trust',
        'is_active': true,
        'created_at': '2025-03-14T10:30:00Z',
        'updated_at': '2025-04-02T09:05:00Z',
      });

      expect(details.fromCompanyShortName, 'TCL');
      expect(details.toCompanyShortName, 'APX');
      expect(details.ownershipPercentage, 75.5);
      expect(details.endDate, DateTime(2030, 6, 30));
      expect(details.description, 'Held through the trust');
      expect(details.title, 'Tanvir Constructions → Apex Textiles');
    });

    test('missing short names are empty', () {
      final details = CompanyRelationshipDetailModel.fromJson({
        'id': 3,
        'relationship_type': 'OTHER',
      });
      expect(details.fromCompanyShortName, '');
      expect(details.toCompanyShortName, '');
    });
  });

  group('CompanyHierarchy', () {
    test('reads the company, its parents, subsidiaries and sisters', () {
      final hierarchy = CompanyHierarchy.fromJson({
        'company': {
          'id': 1,
          'name': 'Tanvir Constructions',
          'short_name': 'TCL',
        },
        'parent_companies': [
          {'id': 9, 'name': 'Holding Co', 'ownership_percentage': '60.00'},
        ],
        'subsidiaries': [
          {'id': 2, 'name': 'Apex Textiles', 'ownership_percentage': 25},
          {'id': 3, 'name': 'No Stake', 'ownership_percentage': null},
          {'id': 0, 'name': 'Ignored'},
        ],
        'sister_concerns': [
          {'id': 4, 'name': 'Delta Logistics'},
        ],
      });

      expect(hierarchy.companyId, 1);
      expect(hierarchy.companyShortName, 'TCL');
      expect(hierarchy.parents.single.ownershipPercentage, 60);
      expect(hierarchy.parents.single.isMajority, isTrue);
      expect(hierarchy.subsidiaries.map((s) => s.id), [2, 3]);
      expect(hierarchy.subsidiaries.first.isMajority, isFalse);
      expect(hierarchy.subsidiaries.last.ownershipPercentage, isNull);
      expect(hierarchy.sisters.single.name, 'Delta Logistics');
      expect(hierarchy.isEmpty, isFalse);
    });

    test('a company with nothing around it is empty', () {
      final hierarchy = CompanyHierarchy.fromJson({
        'company': {'id': 1, 'name': 'Solo'},
        'parent_companies': <dynamic>[],
      });
      expect(hierarchy.isEmpty, isTrue);
      expect(hierarchy.subsidiaries, isEmpty);
    });

    test('a bare or malformed body does not throw', () {
      final hierarchy = CompanyHierarchy.fromJson({'company': 'x'});
      expect(hierarchy.companyId, 0);
      expect(hierarchy.isEmpty, isTrue);
    });

    test('a stake of exactly 50 is not a majority', () {
      expect(
        const CompanyHierarchyLink(
          id: 1,
          name: 'Half',
          ownershipPercentage: 50,
        ).isMajority,
        isFalse,
      );
    });
  });

  group('CompanyRelationshipFormData.toJson', () {
    test('a create sends both companies and every field', () {
      final json = CompanyRelationshipFormData(
        fromCompanyId: 1,
        toCompanyId: 2,
        relationshipType: 'SUBSIDIARY',
        ownershipPercentage: 51.5,
        startDate: DateTime(2024, 1, 5),
        endDate: DateTime(2026, 12, 31),
        description: 'Terms',
      ).toJson();

      expect(json, {
        'from_company': 1,
        'to_company': 2,
        'relationship_type': 'SUBSIDIARY',
        'ownership_percentage': 51.5,
        'start_date': '2024-01-05',
        'end_date': '2026-12-31',
        'description': 'Terms',
      });
    });

    test('an edit leaves the companies out', () {
      final json = const CompanyRelationshipFormData(
        fromCompanyId: 1,
        toCompanyId: 2,
        relationshipType: 'PARTNER',
      ).toJson(includeCompanies: false);

      expect(json.containsKey('from_company'), isFalse);
      expect(json.containsKey('to_company'), isFalse);
      expect(json['relationship_type'], 'PARTNER');
    });

    test('an emptied stake, date or note is sent so it clears', () {
      final json = const CompanyRelationshipFormData(
        fromCompanyId: 1,
        toCompanyId: 2,
        relationshipType: 'OTHER',
      ).toJson();

      expect(json['ownership_percentage'], isNull);
      expect(json['start_date'], isNull);
      expect(json['end_date'], isNull);
      expect(json['description'], '');
      expect(json.containsKey('ownership_percentage'), isTrue);
    });
  });

  group('formatOwnershipPercentage', () {
    test('drops a zero fraction and a trailing zero', () {
      expect(formatOwnershipPercentage(51), '51%');
      expect(formatOwnershipPercentage(51.5), '51.5%');
      expect(formatOwnershipPercentage(51.25), '51.25%');
      expect(formatOwnershipPercentage(0), '0%');
      expect(formatOwnershipPercentage(100), '100%');
    });
  });

  test('history module data reads the model name and id', () {
    final data = CompanyRelationshipHistoryByIdData.fromJson({
      'model_name': 'CompanyRelationship',
      'record_id': 4,
    });
    expect(data.modelName, 'CompanyRelationship');
    expect(data.recordId, '4');
  });
}
