import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/leaveManagement/signatory_layer_models.dart';

const _signatoryJson = {
  'employee_id': 'TCL10114',
  'name': 'Md. Jahid Hasan',
  'designation': 'Manager',
  'department': 'HR & Admin',
  'working_location': 'Head Office',
};

void main() {
  test('utils parse each flag-dependent list with its own shape', () {
    final utils = SignatoryLayerUtilsModel.fromJson({
      'companies': [
        {'id': 1, 'name': 'Tanvir Constructions Limited', 'short_name': 'TCL'},
      ],
      'leave': {
        'count': 1,
        'next': null,
        'results': [
          {'id': 1, 'leave_type': 'Casual Leave'},
        ],
      },
      'locations': {
        'count': 23,
        'next':
            'https://example.test/utils/?location=true&company_id=1&locations_page=2',
        'results': [
          {'id': 20, 'name': 'Pangaon Project', 'location_code': 'PAN-1'},
        ],
      },
      'departments': {
        'count': 1,
        'next': null,
        'results': [
          {
            'id': 104,
            'name': 'Digital Marketing',
            'department_code': 'DIG-1',
            'location__id': 1,
            'location__name': 'Head Office',
          },
        ],
      },
      'employees': {
        'count': 1,
        'next': null,
        'results': [
          {
            'employee_id': 'TCL99999',
            'employee_first_name': 'TCL',
            'employee_middle_name': 'Informatix',
            'employee_last_name': 'Ltd Admin',
            'employee_department__name': 'test 4',
            'employee_designation__title': 'test-1',
          },
        ],
      },
    });

    expect(utils.companies.single.shortName, 'TCL');
    expect(utils.leaveTypes!.results.single.leaveType, 'Casual Leave');
    expect(utils.locations!.hasMore, isTrue);
    expect(utils.locations!.nextPageQueryParams?['locations_page'], '2');
    expect(
      utils.locations!.results.single.displayLabel,
      'Pangaon Project (PAN-1)',
    );
    final department = utils.departments!.results.single;
    expect(department.displayLabel, 'Digital Marketing (DIG-1)');
    expect(department.locationId, 1);
    final employee = utils.employees!.results.single;
    expect(employee.name, 'TCL Informatix Ltd Admin');
    expect(employee.displayName, 'TCL Informatix Ltd Admin (TCL99999)');
    expect(employee.subtitle, 'test-1 • test 4');
  });

  test('lists that were not requested stay null', () {
    final utils = SignatoryLayerUtilsModel.fromJson({
      'companies': [
        {'id': 1, 'name': 'A'},
      ],
    });

    expect(utils.leaveTypes, isNull);
    expect(utils.locations, isNull);
    expect(utils.departments, isNull);
    expect(utils.employees, isNull);
  });

  test('list item parses the documented shape', () {
    final item = SignatoryLayerListItemModel.fromJson({
      'id': 9,
      'company_leave_policy': {'id': 1, 'leave_type': 'Casual Leave'},
      'signatory_layer': 1,
      'signatory_location': {'id': 1, 'name': 'Head Office'},
      'signatory_department': {'id': 7, 'name': 'HR & Admin'},
      'signatory_count': 3,
      'signatories': [_signatoryJson],
      'created_at': '2025-08-17T11:23:24.544750+06:00',
    });

    expect(item.id, 9);
    expect(item.leavePolicy.leaveType, 'Casual Leave');
    expect(item.layer, 1);
    expect(item.location.name, 'Head Office');
    expect(item.department?.name, 'HR & Admin');
    // The count comes from the API, not from the (possibly shorter) list.
    expect(item.signatoryCount, 3);
    expect(item.signatories.single.workingLocation, 'Head Office');
    expect(item.createdAt, isNotNull);
  });

  test('a layer without a department applies to all departments', () {
    for (final department in [null, <String, dynamic>{}]) {
      final item = SignatoryLayerListItemModel.fromJson({
        'id': 2,
        'company_leave_policy': {'id': 1, 'leave_type': 'Casual Leave'},
        'signatory_layer': 2,
        'signatory_location': {'id': 1, 'name': 'Head Office'},
        'signatory_department': department,
        'signatories': [_signatoryJson, _signatoryJson],
      });

      expect(item.department, isNull);
      // No signatory_count → falls back to the list length.
      expect(item.signatoryCount, 2);
    }
  });

  test('detail parses status, company and timestamps', () {
    final detail = SignatoryLayerDetailModel.fromJson({
      'id': 9,
      'company_id': 1,
      'company_leave_policy': {'id': 1, 'leave_type': 'Casual Leave'},
      'signatory_layer': 1,
      'signatory_location': {'id': 1, 'name': 'Head Office'},
      'signatory_department': {'id': 7, 'name': 'HR & Admin'},
      'signatories': [
        {..._signatoryJson, 'status': 'Active'},
      ],
      'created_at': '2025-08-17T11:23:24.544750+06:00',
      'updated_at': '2025-11-05T12:06:24.552436+06:00',
    });

    expect(detail.companyId, 1);
    expect(detail.signatories.single.status, 'Active');
    expect(detail.updatedAt!.isAfter(detail.createdAt!), isTrue);
  });

  test('parsing tolerates missing and string-typed values', () {
    final item = SignatoryLayerListItemModel.fromJson({'id': '5'});

    expect(item.id, 5);
    expect(item.layer, 0);
    expect(item.leavePolicy.leaveType, '');
    expect(item.signatories, isEmpty);
    expect(item.createdAt, isNull);
  });

  test('edit seed carries the list item and adds the known company id', () {
    final item = SignatoryLayerListItemModel.fromJson({
      'id': 9,
      'company_leave_policy': {'id': 1, 'leave_type': 'Casual Leave'},
      'signatory_layer': 1,
      'signatory_location': {'id': 1, 'name': 'Head Office'},
      'signatory_department': {'id': 7, 'name': 'HR & Admin'},
      'signatories': [_signatoryJson],
    });

    final seed = SignatoryLayerEditSeed.fromListItem(item, companyId: 4);

    expect(seed.id, 9);
    expect(seed.companyId, 4);
    expect(seed.department?.id, 7);
    expect(
      SignatoryLayerEmployeeModel.fromSignatory(
        seed.signatories.single,
      ).displayName,
      'Md. Jahid Hasan (TCL10114)',
    );
  });

  test('page model reads pagination metadata', () {
    final page = SignatoryLayerPageModel.fromJson({
      'count': 22,
      'total_pages': 2,
      'current_page': 1,
      'page_size': 20,
      'next': 'https://example.test/?page=2',
      'previous': null,
      'results': [
        {'id': 25, 'name': 'Alma Stewart'},
      ],
    }, SignatoryLayerLocationModel.fromJson);

    expect(page.totalPages, 2);
    expect(page.next, isNotNull);
    expect(page.results.single.name, 'Alma Stewart');
  });

  test('history title degrades to whichever parts are known', () {
    final full = SignatoryLayerHistoryByIdData.fromJson({
      'module_data': {
        'signatory_layer': 2,
        'company_leave_policy': {'id': 1, 'leave_type': 'Casual Leave'},
      },
    });
    final layerOnly = SignatoryLayerHistoryByIdData.fromJson({
      'signatory_layer': 3,
    });
    final none = SignatoryLayerHistoryByIdData.fromJson({});

    expect(full.title, 'Layer 2 (Casual Leave)');
    expect(layerOnly.title, 'Layer 3');
    expect(none.title, isNull);
  });
}
