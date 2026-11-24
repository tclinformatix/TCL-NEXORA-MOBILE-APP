import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/salaryAdvance/emergency_advance_payout_models.dart';
import 'package:nexora/providers/salaryAdvanceProviders/emergency_advance_bulk_provider.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/utils/common_primitives.dart';

import '../helpers/fake_emergency_advance_repository.dart';

EmergencyAdvanceBulkProvider _provider(FakeEmergencyAdvanceRepository repo) =>
    EmergencyAdvanceBulkProvider(repository: repo, companyId: 1);

/// Fills the first line with the fake's employee and period.
Future<void> _fill(
  EmergencyAdvanceBulkProvider provider, {
  int line = 0,
  String amount = '',
}) async {
  final key = provider.lines[line].key;
  await provider.loadEmployees();
  await provider.setEmployee(key, 'TCL10126');
  provider.setPeriod(key, 26);
  if (amount.isNotEmpty) provider.setAmount(key, amount);
}

void main() {
  group('lines', () {
    test(
      'start with one empty line, and the last one is cleared not removed',
      () {
        final provider = _provider(FakeEmergencyAdvanceRepository());

        expect(provider.lines, hasLength(1));
        expect(provider.readyCount, 0);

        provider.removeLine(provider.lines.single.key);
        expect(provider.lines, hasLength(1));
      },
    );

    test('lines are added and removed', () {
      final provider = _provider(FakeEmergencyAdvanceRepository())..addLine();
      expect(provider.lines, hasLength(2));

      provider.removeLine(provider.lines.first.key);
      expect(provider.lines, hasLength(1));
    });

    test('picking an employee loads their pay periods', () async {
      final repo = FakeEmergencyAdvanceRepository();
      final provider = _provider(repo);
      await provider.loadEmployees();

      await provider.setEmployee(provider.lines.single.key, 'TCL10126');

      expect(repo.periodCalls.single['employeeId'], 'TCL10126');
      expect(provider.lines.single.periods.items, hasLength(1));
      // An employee alone is not enough to check.
      expect(provider.lines.single.isReady, isFalse);
    });

    test('changing the employee drops the period', () async {
      final provider = _provider(FakeEmergencyAdvanceRepository());
      await _fill(provider);
      expect(provider.readyCount, 1);

      await provider.setEmployee(provider.lines.single.key, null);

      expect(provider.lines.single.payPeriodId, isNull);
      expect(provider.readyCount, 0);
    });

    test('one employee and period twice is named', () async {
      final provider = _provider(FakeEmergencyAdvanceRepository());
      await _fill(provider);
      provider.addLine();
      final second = provider.lines.last.key;
      await provider.setEmployee(second, 'TCL10126');
      provider.setPeriod(second, 26);

      expect(provider.repeatedLines, {second: 1});
      expect(provider.canCheck, isFalse);
    });
  });

  group('check and record', () {
    test('nothing records before a check', () async {
      final provider = _provider(FakeEmergencyAdvanceRepository());
      await _fill(provider);
      provider.setReason('Medical');

      expect(provider.isChecked, isFalse);
      expect(provider.canRecord, isFalse);
      expect(await provider.record(), isNull);
    });

    test(
      'a check shows each line and unlocks recording once a reason is given',
      () async {
        final repo = FakeEmergencyAdvanceRepository();
        final provider = _provider(repo);
        await _fill(provider);

        await provider.check();

        expect(repo.bulkPreviewCalls.single['rows'], [
          {
            'employee': 'TCL10126',
            'pay_period': 26,
            'acknowledge_over_cap': false,
          },
        ]);
        final preview = provider.lines.single.preview!;
        expect(preview.route, 'PAYROLL');
        expect(preview.cap, 48500);
        expect(provider.total, 48500);
        expect(provider.isChecked, isTrue);
        // Still no reason.
        expect(provider.canRecord, isFalse);

        provider.setReason('Medical');
        expect(provider.canRecord, isTrue);
      },
    );

    test('an edit after a check makes it stale', () async {
      final provider = _provider(FakeEmergencyAdvanceRepository());
      await _fill(provider);
      provider.setReason('Medical');
      await provider.check();
      expect(provider.canRecord, isTrue);

      provider.setAmount(provider.lines.single.key, '1000');

      expect(provider.isChecked, isFalse);
      expect(provider.lines.single.preview, isNull);
      expect(provider.canRecord, isFalse);
    });

    test('remarks do not make the check stale', () async {
      final provider = _provider(FakeEmergencyAdvanceRepository());
      await _fill(provider);
      provider.setReason('Medical');
      await provider.check();

      provider.setRemarks(provider.lines.single.key, 'urgent');

      expect(provider.isChecked, isTrue);
      expect(provider.canRecord, isTrue);
    });

    test('a blocked line stops recording and says why', () async {
      final repo = FakeEmergencyAdvanceRepository()
        ..bulkBlockedEmployees = {'TCL10126'};
      final provider = _provider(repo);
      await _fill(provider);
      provider.setReason('Medical');

      await provider.check();

      expect(provider.blockedCount, 1);
      expect(
        provider.lines.single.preview!.blockedReason,
        'Nothing is left to pay on this salary.',
      );
      expect(provider.canRecord, isFalse);
    });

    test('an amount above the prediction needs its confirmation', () async {
      final repo = FakeEmergencyAdvanceRepository();
      final provider = _provider(repo);
      await _fill(provider, amount: '60000');
      provider.setReason('Medical');

      await provider.check();

      expect(provider.lines.single.preview!.isOverCap, isTrue);
      expect(provider.unconfirmedCount, 1);
      expect(provider.canRecord, isFalse);

      // Confirming does not need a new check: it answers the check.
      provider.setAcknowledge(provider.lines.single.key, true);
      expect(provider.isChecked, isTrue);
      expect(provider.canRecord, isTrue);

      final result = await provider.record();
      expect(result?.count, 1);
      expect(repo.bulkCreateCalls.single['reason'], 'Medical');
      expect(repo.bulkCreateCalls.single['rows'], [
        {
          'employee': 'TCL10126',
          'pay_period': 26,
          'amount': '60000',
          'acknowledge_over_cap': true,
        },
      ]);
    });

    test(
      'a confirmation is withdrawn when the amount no longer exceeds',
      () async {
        final provider = _provider(FakeEmergencyAdvanceRepository());
        await _fill(provider, amount: '60000');
        await provider.check();
        provider.setAcknowledge(provider.lines.single.key, true);

        provider.setAmount(provider.lines.single.key, '40000');
        await provider.check();

        expect(provider.lines.single.acknowledgeOverCap, isFalse);
      },
    );

    test('a refused record names the lines and saves nothing', () async {
      final repo = FakeEmergencyAdvanceRepository()
        ..bulkCreateError = ApiException(
          statusCode: 400,
          message: '1 of 1 rows could not be recorded, so none was.',
          details: {
            'error': '1 of 1 rows could not be recorded, so none was.',
            'rows': [
              {
                'index': 0,
                'employee': 'TCL10126',
                'pay_period': 26,
                'error': 'Emergency record #5 is already open.',
              },
            ],
          },
        );
      final provider = _provider(repo);
      await _fill(provider);
      provider.setReason('Medical');
      await provider.check();

      final result = await provider.record();

      expect(result, isNull);
      expect(provider.submitError, contains('none was'));
      expect(
        provider.lines.single.error,
        'Emergency record #5 is already open.',
      );
    });

    test('a failed check keeps the sheet as it was', () async {
      final provider = _provider(_FailingCheck());
      await _fill(provider);

      await provider.check();

      expect(provider.checkStatus, DataUiStatus.error);
      expect(provider.checkError, 'Server is busy.');
      expect(provider.isChecked, isFalse);
    });
  });
}

class _FailingCheck extends FakeEmergencyAdvanceRepository {
  @override
  Future<EmergencyAdvanceBulkPreview> previewBulkCreate({
    required int companyId,
    required String reason,
    required List<EmergencyAdvanceBulkRow> rows,
  }) => Future.error(ApiException(statusCode: 500, message: 'Server is busy.'));
}
