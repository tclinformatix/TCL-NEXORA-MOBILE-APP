// AccountingVoucherTypeProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/accounting/accounting_voucher_type_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('AccountingVoucherTypeProvider answers every call', (w, backend) async {
    final p = w.read<AccountingVoucherTypeProvider>();
    await w.attempt(() => p.checkActionPermissions(forceRefresh: true, context: w.context));
    await w.attempt(() async => p.setHasViewPermission(true));
    await w.attempt(() async => p.setHasCreatePermission(true));
    await w.attempt(() async => p.setHasEditPermission(true));
    await w.attempt(() async => p.setHasDeletePermission(true));
    await w.attempt(() async => p.setHasAuditViewPermission(true));
    await w.attempt(() async => p.setHasAuditViewModelPermission(true));
    await w.attempt(() async => p.setPermissions());
    await w.attempt(() => p.fetchUtils(force: true));
    await w.attempt(() => p.fetchUtilsForActionModal());
    await w.attempt(() => p.selectCompany('1'));
    await w.attempt(() => p.fetchVoucherTypes(companyUuid: '1'));
    await w.attempt(() => p.deleteVoucherType(voucherTypeUuid: '1'));
    await w.attempt(() => p.fetchVoucherTypeHistoryById(voucherTypeUuid: '1', force: true));
    expect(p.hasListeners, isTrue, reason: 'still mounted in the app');
  });
}
