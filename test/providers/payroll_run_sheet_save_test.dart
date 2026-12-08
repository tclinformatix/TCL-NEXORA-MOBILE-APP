import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/payroll/payroll_run_records_models.dart';
import 'package:nexora/providers/payrollProviders/payroll_run_records_provider.dart';

import '../helpers/payroll_run_fixtures.dart';

/// Holds each save until released, then re-prices the unpaid amount as the
/// server does after a day count changes.
class _SlowSheetRepository extends FakePayrollRunRepository {
  final gates = <Completer<void>>[];
  final payloads = <Map<String, dynamic>>[];

  @override
  Future<List<PayrollSheetRecord>> updateSheetRecords(
    List<Map<String, dynamic>> rows,
  ) async {
    payloads.add(rows.single);
    final gate = Completer<void>();
    gates.add(gate);
    await gate.future;
    return [
      PayrollSheetRecord({
        ...sheetRows.first,
        'days_present': rows.single['days_present'],
        'days_absent': rows.single['days_absent'],
        'unpaid_attendance': {'Unrecorded Deduction': '2000.00'},
      }),
    ];
  }
}

void main() {
  test('an edit made during a save sends the answered figures back', () async {
    final repository = _SlowSheetRepository()
      ..sheetRows = [
        {
          ...sheetRecordJson(basis: 'EARNED'),
          'unpaid_attendance': {'Unrecorded Deduction': '1000.00'},
        },
      ];
    final provider = PayrollRunSheetProvider(repository: repository, runId: 1);
    provider.configure(
      isApproved: false,
      canEditSalary: true,
      readOnly: false,
      locations: const [],
    );
    await provider.load();
    PayrollSheetColumn column(String key) =>
        provider.allColumns.firstWhere((c) => c.key == key);

    provider.commit(recordId: 11, column: column('days_present'), text: '20');
    provider.commit(recordId: 11, column: column('days_absent'), text: '2');
    repository.gates.first.complete();
    await Future<void>.delayed(Duration.zero);

    expect(repository.payloads, hasLength(2));
    // Not the 1000 still on screen, which the server would keep as typed.
    expect(repository.payloads.last['unpaid_attendance'], {
      'Unrecorded Deduction': '2000.00',
    });
    repository.gates.last.complete();
    await Future<void>.delayed(Duration.zero);
    provider.dispose();
  });
}
