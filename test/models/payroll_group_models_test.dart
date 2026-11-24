import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/payroll/payroll_group_models.dart';

void main() {
  group('PayrollGroupModel', () {
    test('a list row carries the member count and no members', () {
      final row = PayrollGroupModel.fromJson({
        'id': 2,
        'company': 1,
        'company_details': {'id': 1, 'name': 'Tanvir', 'short_name': 'TCL'},
        'name': 'Operators',
        'description': 'Plant operators',
        'is_active': true,
        'member_count': 12,
        'members': null,
        'created_at': '2026-11-22T10:30:00+06:00',
      });

      expect(row.id, 2);
      expect(row.companyId, 1);
      expect(row.companyName, 'Tanvir');
      expect(row.memberCount, 12);
      expect(row.members, isNull);
      expect(row.isActive, isTrue);
      expect(row.createdAt, isNotNull);
    });

    test('the detail answer lists the members and counts them', () {
      final detail = PayrollGroupModel.fromJson({
        'id': 2,
        'company': 1,
        'company_details': {'id': 1, 'name': 'Tanvir'},
        'name': 'Operators',
        'is_active': false,
        'member_count': 2,
        'members': [
          {'id': 'E1', 'employee_id': 'TCL001', 'name': 'Amina Rahman'},
          {'id': 7, 'employee_id': 'TCL002', 'name': 'Bilal Hossain'},
        ],
      });

      expect(detail.isActive, isFalse);
      expect(detail.members, hasLength(2));
      // An employee primary key is read as text either way.
      expect(detail.members!.last.id, '7');
      expect(detail.members!.first.employeeId, 'TCL001');
    });

    test('without a member_count the members are counted', () {
      final detail = PayrollGroupModel.fromJson({
        'id': 2,
        'company': 1,
        'name': 'Operators',
        'members': [
          {'id': 'E1', 'employee_id': 'TCL001', 'name': 'Amina Rahman'},
        ],
      });
      expect(detail.memberCount, 1);
    });

    test('the list response reads its paging', () {
      final page = PayrollGroupListResponseModel.fromJson({
        'count': 1,
        'total_pages': 3,
        'current_page': 2,
        'page_size': 20,
        'results': [
          {'id': 1, 'company': 1, 'name': 'Drivers'},
        ],
      });
      expect(page.totalPages, 3);
      expect(page.currentPage, 2);
      expect(page.results.single.name, 'Drivers');
    });
  });

  group('member picker', () {
    test('an employee in another group says which', () {
      final option = PayrollGroupEmployeeOption.fromJson({
        'id': 'E3',
        'employee_id': 'TCL003',
        'name': 'Dana Karim',
        'location': 'Chattogram',
        'department': 'Store',
        'group': {'id': 1, 'name': 'Drivers'},
      });

      expect(option.subtitle, 'Chattogram · Store');
      expect(option.groupName, 'Drivers');
      // Editing group 2: Dana is in another group; editing group 1 she is home.
      expect(option.inAnotherGroup(2), isTrue);
      expect(option.inAnotherGroup(null), isTrue);
      expect(option.inAnotherGroup(1), isFalse);
    });

    test('an employee in no group is never in another one', () {
      final option = PayrollGroupEmployeeOption.fromJson({
        'id': 'E1',
        'employee_id': 'TCL001',
        'name': 'Amina Rahman',
        'group': null,
      });
      expect(option.groupId, isNull);
      expect(option.inAnotherGroup(2), isFalse);
      expect(option.subtitle, isEmpty);
    });
  });

  group('conflicts', () {
    test('a 409 body lists who is in which group', () {
      final conflicts = PayrollGroupConflict.listFrom({
        'error': 'Some employees already belong to another group.',
        'code': 'members_in_other_groups',
        'conflicts': [
          {
            'id': 'E3',
            'employee_id': 'TCL003',
            'name': 'Dana Karim',
            'group_id': 1,
            'group': 'Drivers',
          },
        ],
      });

      expect(conflicts, hasLength(1));
      expect(conflicts.single.name, 'Dana Karim');
      expect(conflicts.single.groupName, 'Drivers');
      expect(conflicts.single.groupId, 1);
    });

    test('any other body has none', () {
      expect(
        PayrollGroupConflict.listFrom({'error': 'Name is required.'}),
        isEmpty,
      );
      expect(PayrollGroupConflict.listFrom(null), isEmpty);
      expect(
        PayrollGroupConflict.listFrom({
          'code': 'something_else',
          'conflicts': [
            {'id': 'E3'},
          ],
        }),
        isEmpty,
      );
    });
  });

  group('PayrollGroupFormData', () {
    const data = PayrollGroupFormData(
      companyId: 1,
      name: 'Operators',
      description: 'Plant',
      employeeIds: ['E1', 'E2'],
      moveExisting: true,
    );

    test('create carries the company', () {
      expect(data.toJson(), {
        'company': 1,
        'name': 'Operators',
        'description': 'Plant',
        'is_active': true,
        'employee_ids': ['E1', 'E2'],
        'move_existing': true,
      });
    });

    test('an update never moves the group to another company', () {
      expect(data.toJson(forUpdate: true).containsKey('company'), isFalse);
    });
  });

  test('the utils answer drops a company with no id', () {
    final utils = PayrollGroupUtilsResponse.fromJson({
      'companies': [
        {'id': 1, 'name': 'Tanvir', 'short_name': 'TCL'},
        {'name': 'No id'},
      ],
    });
    expect(utils.companies.map((c) => c.id), [1]);
  });
}
