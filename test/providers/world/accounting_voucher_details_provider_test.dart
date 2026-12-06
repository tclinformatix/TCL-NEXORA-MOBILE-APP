// AccountingVoucherDetailsProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/accounting/accounting_voucher_details_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('AccountingVoucherDetailsProvider answers every call', (w, backend) async {
    final p = w.read<AccountingVoucherDetailsProvider>();
    await w.attempt(() => p.reverseVoucher(voucherUuid: '1', reason: '1'));
    await w.attempt(() async => p.setCanResubmit(true));
    await w.attempt(
      () async => p.setPermissions(
        createPermission: true,
        editPermission: true,
        exportPermission: true,
        submitPermission: true,
        resubmitPermission: true,
        auditViewPermission: true,
      ),
    );
    await w.attempt(() => p.checkActionPermissions(forceRefresh: true, context: w.context));
    await w.attempt(() async => p.setVoucherLinesSearchText('a'));
    await w.attempt(() => p.fetchVoucherEntryById(voucherUuid: '1'));
    await w.attempt(() => p.fetchUtils());
    await w.attempt(() => p.fetchCanResubmit(voucherUuid: '1'));
    await w.attempt(() => p.submitVoucher(voucherUuid: '1'));
    await w.attempt(() => p.resubmitVoucher(voucherUuid: '1'));
    await w.attempt(() => p.updateVoucherInformation(voucherUuid: '1', data: const {}));
    await w.attempt(
      () => p.createVoucherLine(voucherUuid: '1', accountId: 1, costCenterId: '1', debit: 1.0, credit: 1.0),
    );
    await w.attempt(() => p.updateVoucherLine(voucherUuid: '1', voucherLineUuid: '1'));
    await w.attempt(() => p.deleteVoucherLine(voucherUuid: '1', voucherLineUuid: '1'));
    expect(p.hasListeners, isTrue, reason: 'still mounted in the app');
  });
}
