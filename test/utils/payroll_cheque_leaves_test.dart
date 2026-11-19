import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/payroll/payroll_disbursement_models.dart';
import 'package:nexora/screens/payroll/utils/payroll_cheque_leaves.dart';

import '../helpers/payroll_disbursement_fixtures.dart';

PayrollDisbursementRecord _person(String id) =>
    PayrollDisbursementRecord.fromJson(disbursementRecordJson(id));

List<PayrollChequeLeaf> _book(int pages) => [
  for (var i = 1; i <= pages; i++)
    PayrollChequeLeaf(id: 'l$i', label: '0001${i.toString().padLeft(2, '0')}'),
];

void main() {
  group('default pages', () {
    test('open on the next free pages, in page order', () {
      expect(payrollDefaultLeafIds(_book(5), 3), ['l1', 'l2', 'l3']);
    });

    test('never more than the book has, never negative', () {
      expect(payrollDefaultLeafIds(_book(2), 5), ['l1', 'l2']);
      expect(payrollDefaultLeafIds(_book(2), -1), isEmpty);
      expect(payrollDefaultLeafIds(const [], 3), isEmpty);
    });
  });

  group('handing pages out', () {
    final people = [_person('E001'), _person('E002'), _person('E003')];

    test('the first cheque payee gets the first page', () {
      expect(payrollAssignLeaves(people, ['l1', 'l2', 'l3']), {
        'E001': 'l1',
        'E002': 'l2',
        'E003': 'l3',
      });
    });

    test('pages chosen out of order are handed out lowest page first', () {
      expect(
        payrollAssignLeaves(
          people,
          ['l3', 'l1', 'l2'],
          pageOrder: ['l1', 'l2', 'l3'],
        ),
        {'E001': 'l1', 'E002': 'l2', 'E003': 'l3'},
      );
    });

    test('anybody beyond the pages chosen gets none', () {
      expect(payrollAssignLeaves(people, ['l1']), {'E001': 'l1'});
    });

    test('a page the book order does not know sorts first, as on the web', () {
      expect(
        payrollAssignLeaves(
          people.take(2),
          ['l2', 'ghost'],
          pageOrder: ['l1', 'l2'],
        ),
        {'E001': 'ghost', 'E002': 'l2'},
      );
    });
  });

  group('selection errors', () {
    test('nothing is needed, nothing is wrong', () {
      expect(payrollLeafSelectionError(const [], 0), isNull);
    });

    test('a book with too few free pages says so first', () {
      expect(
        payrollLeafSelectionError(['l1', 'l2'], 3, available: 2),
        'This book has only 2 free page(s) but 3 cheque(s) are needed.',
      );
    });

    test('the count must match exactly', () {
      expect(
        payrollLeafSelectionError(['l1'], 2),
        'Select exactly 2 cheque page(s) — 1 selected.',
      );
      expect(
        payrollLeafSelectionError(['l1', 'l2', 'l3'], 2),
        'Select exactly 2 cheque page(s) — 3 selected.',
      );
      expect(payrollLeafSelectionError(['l1', 'l2'], 2), isNull);
    });
  });

  group('toggling a page', () {
    test('adds, then removes', () {
      var chosen = payrollToggleLeaf(const [], 'l1', 2);
      expect(chosen, ['l1']);
      chosen = payrollToggleLeaf(chosen, 'l2', 2);
      expect(chosen, ['l1', 'l2']);
      expect(payrollToggleLeaf(chosen, 'l1', 2), ['l2']);
    });

    test('never grows past the number of cheques', () {
      expect(payrollToggleLeaf(['l1', 'l2'], 'l3', 2), ['l1', 'l2']);
      expect(payrollToggleLeaf(['l1', 'l2'], 'l3', null), ['l1', 'l2', 'l3']);
    });
  });
}
