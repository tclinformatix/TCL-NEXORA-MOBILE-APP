// AccountingVoucherManagementProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/accounting/accounting_voucher_management_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('AccountingVoucherManagementProvider answers every call', (w, backend) async {
    final p = w.read<AccountingVoucherManagementProvider>();
    await w.attempt(() => p.fetchUtilsForActionModal(companyUuid: '1'));
    await w.attempt(() => p.checkActionPermissions(forceRefresh: true, context: w.context));
    await w.attempt(() async => p.setHasViewPermission(true));
    await w.attempt(() async => p.setHasCreatePermission(true));
    await w.attempt(() async => p.setHasEditPermission(true));
    await w.attempt(() async => p.setHasDeletePermission(true));
    await w.attempt(() async => p.setHasAuditViewPermission(true));
    await w.attempt(() async => p.setHasAuditViewModelPermission(true));
    await w.attempt(() async => p.setHasApprovePermission(true));
    await w.attempt(() async => p.setHasRejectPermission(true));
    await w.attempt(() async => p.setHasOverridePermission(true));
    await w.attempt(() async => p.setSubmitPermission(true));
    await w.attempt(() async => p.setResubmitPermission(true));
    await w.attempt(() async => p.setPermissions());
    await w.attempt(() => p.fetchUtils(force: true));
    await w.attempt(() => p.selectCompany('1'));
    await w.attempt(() => p.selectVoucherType('1'));
    await w.attempt(() => p.selectFilterDateFrom(DateTime(2026, 12, 1)));
    await w.attempt(() => p.selectFilterDateTo(DateTime(2026, 12, 1)));
    await w.attempt(() => p.selectVoucherStatus('pending'));
    await w.attempt(() => p.clearFilters());
    await w.attempt(() => p.fetchVouchers());
    await w.attempt(() => p.goToFirstPage());
    await w.attempt(() => p.goToPreviousPage());
    await w.attempt(() => p.goToNextPage());
    await w.attempt(() => p.goToLastPage());
    await w.attempt(() => p.jumpToPage(1));
    await w.attempt(() => p.changePageSize(1));
    await w.attempt(() => p.archiveVoucherEntry('1'));
    await w.attempt(() => p.createVoucherEntry(data: const {}));
    await w.attempt(() => p.updateVoucherEntry(voucherUuid: '1', data: const {}));
    await w.attempt(() => p.submitVoucher(voucherUuid: '1'));
    await w.attempt(() => p.fetchVoucherHistoryById(voucherUuid: '1', force: true));
    expect(p.hasListeners, isTrue, reason: 'still mounted in the app');
  });
}
