import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/salaryAdvance/salary_advance_details_models.dart';
import 'package:nexora/providers/salaryAdvanceProviders/salary_advance_details_provider.dart';
import 'package:nexora/repositories/salaryAdvanceRepositories/salary_advance_management_repository.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:toastification/toastification.dart';

SalaryAdvanceDetailModel _details() => SalaryAdvanceDetailModel.fromJson({
  'id': 105,
  'employee': 'TCL10125',
  'advance_amount': '5000.00',
  'status': 'DISBURSED',
});

SalaryAdvanceEmployeeStatistics _stats() =>
    SalaryAdvanceEmployeeStatistics.fromJson({
      'employee': {'employee_id': 'TCL10125', 'company_id': 7},
      'current_advance': {'id': 105},
      'other_advances': <dynamic>[],
      'summary': <String, dynamic>{},
    });

SalaryAdvanceDisbursementsModel _disbursements() =>
    SalaryAdvanceDisbursementsModel.fromJson({
      'id': 105,
      'outstanding_to_disburse': '0.00',
      'disbursements': [
        {'id': 13, 'status': 'POSTED', 'payment_method': 'BANK'},
      ],
    });

/// Records every call and serves canned responses.
class _FakeRepository implements SalaryAdvanceManagementRepository {
  int detailsCalls = 0;
  int statsCalls = 0;
  int disbursementCalls = 0;
  final List<({int id, String reason, bool voidSiblings})> voidCalls = [];
  final List<Map<String, dynamic>> updateCalls = [];

  Object? detailsError;
  Object? disbursementsError;
  Object? Function(bool voidSiblings)? voidError;

  @override
  Future<SalaryAdvanceDetailModel> fetchDetails(int id) async {
    detailsCalls++;
    if (detailsError != null) throw detailsError!;
    return _details();
  }

  @override
  Future<SalaryAdvanceEmployeeStatistics> fetchEmployeeStatistics(
    int advanceId,
  ) async {
    statsCalls++;
    return _stats();
  }

  @override
  Future<SalaryAdvanceDisbursementsModel> fetchDisbursements(
    int advanceId,
  ) async {
    disbursementCalls++;
    if (disbursementsError != null) throw disbursementsError!;
    return _disbursements();
  }

  @override
  Future<SalaryAdvanceVoidResult> voidDisbursement(
    int disbursementId, {
    String reason = '',
    bool voidSiblings = false,
  }) async {
    voidCalls.add((
      id: disbursementId,
      reason: reason,
      voidSiblings: voidSiblings,
    ));
    final error = voidError?.call(voidSiblings);
    if (error != null) throw error;
    return SalaryAdvanceVoidResult.fromJson({
      'outcome': 'REVERSED',
      'reversed_by_voucher_no': 'JV-1',
      'voided_with_it': voidSiblings ? ['14'] : <String>[],
    });
  }

  @override
  Future<SalaryAdvanceDetailModel> updateSalaryAdvance(
    int id,
    Map<String, dynamic> data,
  ) async {
    updateCalls.add(data);
    return _details();
  }

  @override
  Future<String?> deleteSalaryAdvance(int pk) async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _sharedVoucherMessage =
    'This disbursement was paid on voucher JV-2026-000123 together with 1 '
    'other disbursement(s): TCL10126 (40000.00). A voucher is reversed whole, '
    'so voiding this one voids them all. Confirm with void_siblings to void '
    'every disbursement on the voucher.';

Future<void> _withToasts(WidgetTester tester) => tester.pumpWidget(
  const ToastificationWrapper(child: MaterialApp(home: SizedBox())),
);

void main() {
  test('loadAll fetches the three slices independently', () async {
    final repo = _FakeRepository()
      ..disbursementsError = ApiException(message: 'ERP down');
    final provider = SalaryAdvanceDetailsProvider(repository: repo);

    await provider.loadAll(105);

    expect(provider.detailsStatus, DataUiStatus.loaded);
    expect(provider.statsStatus, DataUiStatus.loaded);
    // A failed slice shows its own error and doesn't take the others down...
    expect(provider.disbursementsStatus, DataUiStatus.error);
    expect(provider.disbursementsError, 'ERP down');
    // ...and Disburse stays unavailable rather than guessing the outstanding
    // amount.
    expect(provider.disbursementsReady, isFalse);
  });

  test('the company falls back to the employee statistics', () async {
    final provider = SalaryAdvanceDetailsProvider(
      repository: _FakeRepository(),
    );
    expect(provider.companyId, isNull);

    await provider.fetchStats(105);
    expect(provider.companyId, 7);

    provider.setCompanyId(3);
    expect(provider.companyId, 3);
  });

  testWidgets('a batch-paid disbursement asks to confirm before voiding all', (
    tester,
  ) async {
    await _withToasts(tester);
    final repo = _FakeRepository()
      ..voidError = (voidSiblings) => voidSiblings
          ? null
          : ApiException(statusCode: 400, message: _sharedVoucherMessage);
    final provider = SalaryAdvanceDetailsProvider(repository: repo);

    final first = await provider.voidDisbursement(105, 13, reason: 'wrong');

    // Nothing changed server-side, so nothing is refetched.
    expect(first.status, SalaryAdvanceVoidStatus.needsSiblingConfirmation);
    expect(first.message, _sharedVoucherMessage);
    expect(repo.detailsCalls, 0);

    final second = await provider.voidDisbursement(
      105,
      13,
      reason: 'wrong',
      voidSiblings: true,
    );

    expect(second.status, SalaryAdvanceVoidStatus.success);
    expect(second.result?.voidedWith, ['14']);
    expect(repo.voidCalls.map((c) => c.voidSiblings), [false, true]);
    expect(repo.voidCalls.every((c) => c.reason == 'wrong'), isTrue);
    // The advance, its schedule and its disbursements all moved.
    expect(repo.detailsCalls, 1);
    expect(repo.statsCalls, 1);
    expect(repo.disbursementCalls, 1);
    expect(provider.isVoiding, isFalse);
    await tester.pumpAndSettle(const Duration(seconds: 6));
  });

  testWidgets('the SHARED_VOUCHER refusal carries the voucher and the others '
      'on it, with no void_siblings in its wording', (tester) async {
    await _withToasts(tester);
    final repo = _FakeRepository()
      ..voidError = (voidSiblings) => voidSiblings
          ? null
          : ApiException(
              statusCode: 400,
              message:
                  'This disbursement was paid on voucher JV-9 together with 1 '
                  'other disbursement(s). A voucher is reversed whole.',
              details: {
                'code': 'SHARED_VOUCHER',
                'voucher_no': 'JV-9',
                'siblings': [
                  {
                    'disbursement_id': 14,
                    'parent_id': 106,
                    'employee_id': 'TCL10126',
                    'employee_name': 'Syed Niloy',
                    'amount': '40000.00',
                    'disbursement_date': '2026-11-10',
                  },
                ],
              },
            );
    final provider = SalaryAdvanceDetailsProvider(repository: repo);

    final first = await provider.voidDisbursement(105, 13, reason: 'wrong');

    expect(first.status, SalaryAdvanceVoidStatus.needsSiblingConfirmation);
    expect(first.voucherNo, 'JV-9');
    expect(first.siblings, hasLength(1));
    expect(first.siblings.single.employeeName, 'Syed Niloy');
    expect(first.siblings.single.amount, '40000.00');
    expect(first.siblings.single.disbursementId, 14);
    expect(repo.detailsCalls, 0);
    await tester.pumpAndSettle(const Duration(seconds: 6));
  });

  testWidgets('any other refusal is a plain failure', (tester) async {
    await _withToasts(tester);
    final repo = _FakeRepository()
      ..voidError = (_) => ApiException(
        statusCode: 400,
        message: 'This disbursement has already been voided.',
      );
    final provider = SalaryAdvanceDetailsProvider(repository: repo);

    final attempt = await provider.voidDisbursement(105, 13);

    expect(attempt.status, SalaryAdvanceVoidStatus.failed);
    expect(repo.detailsCalls, 0);
    await tester.pumpAndSettle(const Duration(seconds: 6));
  });

  testWidgets('a refusal that names void_siblings is not asked twice', (
    tester,
  ) async {
    await _withToasts(tester);
    final repo = _FakeRepository()
      ..voidError = (_) =>
          ApiException(statusCode: 400, message: _sharedVoucherMessage);
    final provider = SalaryAdvanceDetailsProvider(repository: repo);

    // Already asked to void siblings: if the backend still refuses, that is an
    // error to show, not another confirmation to loop on.
    final attempt = await provider.voidDisbursement(
      105,
      13,
      voidSiblings: true,
    );

    expect(attempt.status, SalaryAdvanceVoidStatus.failed);
    await tester.pumpAndSettle(const Duration(seconds: 6));
  });

  testWidgets('update refetches the advance and its schedule', (tester) async {
    await _withToasts(tester);
    final repo = _FakeRepository();
    final provider = SalaryAdvanceDetailsProvider(repository: repo);

    final ok = await provider.updateAdvance(105, {'advance_amount': 6000});

    expect(ok, isTrue);
    expect(repo.updateCalls.single, {'advance_amount': 6000});
    expect(repo.detailsCalls, 1);
    expect(repo.statsCalls, 1);
    expect(repo.disbursementCalls, 0);
    await tester.pumpAndSettle(const Duration(seconds: 6));
  });

  testWidgets('delete leaves nothing to refetch', (tester) async {
    await _withToasts(tester);
    final repo = _FakeRepository();
    final provider = SalaryAdvanceDetailsProvider(repository: repo);

    expect(await provider.deleteAdvance(105), isTrue);
    expect(repo.detailsCalls, 0);
    await tester.pumpAndSettle(const Duration(seconds: 6));
  });
}
