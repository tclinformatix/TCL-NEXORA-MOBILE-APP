import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/payroll/payroll_group_models.dart';
import 'package:nexora/providers/payrollProviders/payroll_group_form_provider.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/utils/common_primitives.dart';

import '../helpers/payroll_group_fixtures.dart';

const _conflict = PayrollGroupConflict(
  id: 'E3',
  employeeId: 'TCL003',
  name: 'Dana Karim',
  groupId: 1,
  groupName: 'Drivers',
);

void main() {
  group('PayrollGroupFormProvider — a new group', () {
    late FakePayrollGroupRepository repo;
    late PayrollGroupFormProvider provider;

    setUp(() {
      repo = FakePayrollGroupRepository();
      provider = PayrollGroupFormProvider(repository: repo, companyId: 1);
    });

    test(
      'loads the company\'s employees and starts with nobody picked',
      () async {
        await provider.load();

        expect(repo.employeeRequests, [1]);
        expect(provider.employees, hasLength(3));
        expect(provider.employeesStatus, DataUiStatus.loaded);
        expect(provider.selectedCount, 0);
        // A new group has no record to load.
        expect(repo.detailRequests, isEmpty);
      },
    );

    test('the dropdown\'s selection replaces the picks', () async {
      await provider.load();

      provider.setSelected(['E2', 'E1']);
      expect(provider.selectedIds, {'E1', 'E2'});
      expect(provider.selectedEmployees.map((e) => e.name), [
        'Bilal Hossain',
        'Amina Rahman',
      ]);

      provider.setSelected(['E1']);
      expect(provider.selectedIds, {'E1'});
    });

    test('counts the picked people who sit in another group', () async {
      await provider.load();
      provider.setSelected(['E1', 'E3']);

      // Dana (E3) is in Drivers; saving moves her.
      expect(provider.pickedFromOtherGroups, 1);
    });

    test('saves the picked ids, sorted, without moving anybody', () async {
      await provider.load();
      provider.setSelected(['E2', 'E1']);

      final saved = await provider.save(
        name: 'Operators',
        description: 'Plant',
        isActive: true,
      );

      expect(saved?.name, 'Operators');
      expect(repo.created.single.companyId, 1);
      expect(repo.created.single.employeeIds, ['E1', 'E2']);
      expect(repo.created.single.moveExisting, isFalse);
    });

    test(
      'changing the company drops the picks and loads that company',
      () async {
        await provider.load();
        provider.setSelected(['E1']);

        await provider.selectCompany(2);

        expect(provider.companyId, 2);
        expect(provider.selectedCount, 0);
        expect(repo.employeeRequests, [1, 2]);
      },
    );

    test(
      'an employee in another group asks first, then moves on the second save',
      () async {
        repo.conflictForNextSave = [_conflict];
        await provider.load();
        provider.setSelected(['E3']);

        final first = await provider.save(
          name: 'Operators',
          description: '',
          isActive: true,
        );

        // Refused: nothing saved, and who would move is kept for the sheet.
        expect(first, isNull);
        expect(repo.created, isEmpty);
        expect(provider.hasConflicts, isTrue);
        expect(provider.conflicts.single.groupName, 'Drivers');
        expect(provider.submitError, isNull);

        final second = await provider.save(
          name: 'Operators',
          description: '',
          isActive: true,
        );

        expect(second, isNotNull);
        expect(repo.created.single.moveExisting, isTrue);
        expect(repo.created.single.employeeIds, ['E3']);
        expect(provider.hasConflicts, isFalse);
      },
    );

    test('changing who is picked forgets the confirmation', () async {
      repo.conflictForNextSave = [_conflict];
      await provider.load();
      provider.setSelected(['E3']);
      await provider.save(name: 'Operators', description: '', isActive: true);
      expect(provider.hasConflicts, isTrue);

      // The user changed their mind: the list of who moves is stale.
      provider.setSelected(const []);

      expect(provider.hasConflicts, isFalse);
    });

    test('another refusal is kept as the reason', () async {
      repo.mutationError = ApiException(
        statusCode: 400,
        message: 'A group named "Operators" already exists.',
      );
      await provider.load();

      final saved = await provider.save(
        name: 'Operators',
        description: '',
        isActive: true,
      );

      expect(saved, isNull);
      expect(provider.submitError, 'A group named "Operators" already exists.');
      expect(provider.hasConflicts, isFalse);
    });
  });

  group('PayrollGroupFormProvider — an existing group', () {
    test('starts from the group\'s members', () async {
      final repo = FakePayrollGroupRepository();
      final provider = PayrollGroupFormProvider(
        repository: repo,
        initial: groupRow(id: 2),
      );
      unawaited(provider.load());
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      expect(repo.detailRequests, [2]);
      expect(provider.recordStatus, DataUiStatus.loaded);
      expect(provider.selectedIds, {'E1', 'E2'});
      // The company is the group's own and cannot be changed.
      expect(provider.companyId, 1);
      await provider.selectCompany(2);
      expect(provider.companyId, 1);
    });

    test('its own members are not "in another group"', () async {
      final repo = FakePayrollGroupRepository(
        employees: const [
          PayrollGroupEmployeeOption(
            id: 'E1',
            employeeId: 'TCL001',
            name: 'Amina Rahman',
            groupId: 2,
            groupName: 'Operators',
          ),
        ],
      );
      final provider = PayrollGroupFormProvider(
        repository: repo,
        initial: groupRow(id: 2),
      );
      await provider.load();

      expect(provider.pickedFromOtherGroups, 0);
    });

    test('a member the list no longer offers stays picked', () async {
      final repo = FakePayrollGroupRepository();
      repo.membersByGroup = {
        2: const [
          PayrollGroupMember(id: 'E9', employeeId: 'TCL009', name: 'Left One'),
        ],
      };
      final provider = PayrollGroupFormProvider(
        repository: repo,
        initial: groupRow(id: 2),
      );
      await provider.load();

      expect(provider.selectedEmployees.single.name, 'Left One');
      expect(provider.selectedEmployees.single.employeeId, 'TCL009');
    });

    test('saves with an update that keeps the group\'s company', () async {
      final repo = FakePayrollGroupRepository();
      final provider = PayrollGroupFormProvider(
        repository: repo,
        initial: groupRow(id: 2),
      );
      await provider.load();
      provider.setSelected(['E1']);

      await provider.save(
        name: 'Operators B',
        description: '',
        isActive: false,
      );

      expect(repo.updated.single.id, 2);
      expect(repo.updated.single.data.name, 'Operators B');
      expect(repo.updated.single.data.isActive, isFalse);
      expect(repo.updated.single.data.employeeIds, ['E1']);
    });

    test('a group that cannot be read says so', () async {
      final repo = FakePayrollGroupRepository()
        ..detailError = ApiException(statusCode: 404, message: 'Not found.');
      final provider = PayrollGroupFormProvider(
        repository: repo,
        initial: groupRow(id: 2),
      );
      await provider.load();

      expect(provider.recordStatus, DataUiStatus.error);
      expect(provider.recordError, 'Not found.');
    });
  });
}
