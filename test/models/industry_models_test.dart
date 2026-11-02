import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/businessCompany/industry_models.dart';

void main() {
  test('utils reads the {value: label} map in order', () {
    final utils = IndustryUtilsResponse.fromJson({
      'industry_type': {
        'IT': 'Information Technology',
        'Food & Beverage': 'Food & Beverage',
      },
    });

    expect(utils.industryTypes.map((t) => t.value), ['IT', 'Food & Beverage']);
    expect(utils.industryTypes.first.label, 'Information Technology');
  });

  test('utils also reads a [{value, label}] list', () {
    final utils = IndustryUtilsResponse.fromJson({
      'industry_type': [
        {'value': 'IT', 'label': 'Information Technology'},
        {'label': 'no value'},
      ],
    });

    expect(utils.industryTypes.single.value, 'IT');
  });

  test('utils without the key is an empty list', () {
    expect(IndustryUtilsResponse.fromJson({}).industryTypes, isEmpty);
  });

  test('an industry parses defensively', () {
    final full = IndustryModel.fromJson({
      'id': '10',
      'name': 'adadad',
      'industry_type': 'Finance',
      'description': 'dadadad',
    });
    expect(full.id, 10);
    expect(full.name, 'adadad');
    expect(full.industryType, 'Finance');
    expect(full.description, 'dadadad');

    final bare = IndustryModel.fromJson({'id': 1, 'description': null});
    expect(bare.name, '');
    expect(bare.industryType, '');
    expect(bare.description, '');
  });

  test('the list response reads the paging fields', () {
    final response = IndustryListResponseModel.fromJson({
      'count': 9,
      'total_pages': 1,
      'current_page': 1,
      'page_size': 20,
      'next': null,
      'previous': null,
      'results': [
        {'id': 10, 'name': 'a', 'industry_type': 'IT', 'description': ''},
      ],
    });

    expect(response.count, 9);
    expect(response.totalPages, 1);
    expect(response.pageSize, 20);
    expect(response.results.single.id, 10);

    final empty = IndustryListResponseModel.fromJson({});
    expect(empty.totalPages, 1);
    expect(empty.results, isEmpty);
  });
}
