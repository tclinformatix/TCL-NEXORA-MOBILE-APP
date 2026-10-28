import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/employee/working_location_transfer_models.dart';

import '../helpers/working_location_transfer_fixtures.dart';

void main() {
  group('statuses', () {
    test('the keys are capitalised, as the backend sends them', () {
      expect(workingLocationTransferDefaultStatuses.keys, [
        'Draft',
        'Pending',
        'Approved',
        'Rejected',
        'Cancelled',
      ]);
    });

    test('a label comes from the utils map, then the built-in names', () {
      expect(workingLocationTransferStatusLabel('Draft'), 'Draft');
      expect(
        workingLocationTransferStatusLabel('Draft', {'Draft': 'Not Sent'}),
        'Not Sent',
      );
      expect(workingLocationTransferStatusLabel('Odd'), 'Odd');
      expect(workingLocationTransferStatusLabel(''), '—');
    });
  });

  group('utils response', () {
    test('reads the static lists', () {
      final utils = WorkingLocationTransferUtilsResponse.fromJson({
        'companies': [
          {'id': 7, 'name': 'Alpha Foods'},
        ],
        'status': {'Draft': 'Draft', 'Pending': 'Pending'},
      });

      expect(utils.companies.single.id, 7);
      expect(utils.statuses['Pending'], 'Pending');
      expect(utils.locations, isNull);
      expect(utils.employees, isNull);
    });

    test('reads the paged locations and employees', () {
      final utils = WorkingLocationTransferUtilsResponse.fromJson({
        'locations': {
          'count': 2,
          'next': 'http://x/utils/?locations_page=2',
          'results': [headOffice, annex],
        },
        'employees': {
          'count': 1,
          'next': null,
          'results': [
            {
              'employee_id': 'EMP-001',
              'employee_first_name': 'Jane',
              'employee_middle_name': '',
              'employee_last_name': 'Doe',
              'employee_department__name': 'Kitchen',
              'employee_designation__title': 'Cook',
            },
          ],
        },
      });

      expect(utils.locations!.results.map((l) => l.label), [
        'Head Office (HQ-01)',
        'Annex (AN-02)',
      ]);
      expect(utils.locations!.nextPageQueryParams, {'locations_page': '2'});
      expect(utils.employees!.results.single.label, 'Jane Doe (EMP-001)');
    });
  });

  group('locations', () {
    test('a location without a code is just its name', () {
      final location = WorkingLocationTransferLocation.fromJson(
        transferLocationJson(5, 'Depot'),
      );
      expect(location.label, 'Depot');
      expect(location.code, isNull);
    });
  });

  group('list item', () {
    test('reads a row', () {
      final item = transferItem(id: 4, status: 'Pending', applied: true);

      expect(item.id, 4);
      expect(item.employee.displayName, 'Jane Doe (EMP-001)');
      expect(item.currentLocation!.name, 'Head Office');
      expect(item.transferredLocation!.name, 'Annex');
      expect(item.transferDate, DateTime(2026, 11, 15));
      expect(item.status, 'Pending');
      expect(item.transferApplied, isTrue);
      expect(item.canEdit, isFalse);
    });

    test('a draft is editable', () {
      expect(transferItem().canEdit, isTrue);
    });

    test('says when HR filed it rather than the employee', () {
      expect(transferItem().filedByHr, isFalse);
      expect(transferItem(initiatedById: 'HR-009').filedByHr, isTrue);
    });
  });

  group('detail', () {
    test('reads the record, its locations and the can_* flags', () {
      final detail = transferDetail();

      expect(detail.reason, 'Closer to the project site');
      expect(detail.currentLocation!.id, 1);
      expect(detail.transferredLocation!.id, 2);
      expect(detail.canEdit, isTrue);
      expect(detail.canCancel, isTrue);
      expect(detail.canSubmit, isTrue);
      expect(detail.signatoryDetails, isNull);
    });

    test('a submitted transfer offers none of the draft actions', () {
      final detail = transferDetail(status: 'Pending');

      expect(detail.canEdit, isFalse);
      expect(detail.canSubmit, isFalse);
    });

    test('a missing location stays null', () {
      final detail = WorkingLocationTransferDetail.fromJson({
        ...transferDetailJson(),
        'transferred_location_details': null,
      });
      expect(detail.transferredLocation, isNull);
    });
  });

  group('form data', () {
    final date = DateTime(2026, 11, 15);

    test('a create names the employee', () {
      final data = WorkingLocationTransferFormData(
        employeeId: 'EMP-001',
        transferredLocationId: 2,
        transferDate: date,
        reason: 'Closer to site',
      );

      expect(data.toJson(isUpdate: false), {
        'employee': 'EMP-001',
        'transferred_location': 2,
        'transfer_date': '2026-11-15',
        'reason': 'Closer to site',
      });
    });

    test('an update never sends the employee', () {
      final data = WorkingLocationTransferFormData(
        employeeId: 'EMP-001',
        transferredLocationId: 2,
        transferDate: date,
        reason: 'Closer to site',
      );

      expect(data.toJson(isUpdate: true).containsKey('employee'), isFalse);
    });

    test('a self-service create has no employee at all', () {
      final data = WorkingLocationTransferFormData(
        transferredLocationId: 2,
        transferDate: date,
        reason: 'Closer to site',
      );

      expect(data.toJson(isUpdate: false).containsKey('employee'), isFalse);
    });
  });
}
