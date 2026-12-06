// PayrollDisbursementDetailsProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/payrollProviders/payroll_disbursement_details_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('PayrollDisbursementDetailsProvider answers every call', (w, backend) async {
    final p = w.read<PayrollDisbursementDetailsProvider>();
    await w.attempt(() => p.checkPermissions(context: w.context, forceRefresh: true));
    await w.attempt(() async => p.startRun(1));
    await w.attempt(() => p.fetchRun(1));
    await w.attempt(() => p.fetchAdvices());
    await w.attempt(() => p.refreshAfterChange());
    await w.attempt(() => p.fetchToPay());
    await w.attempt(() => p.setToPayState('1'));
    await w.attempt(() => p.setToPayLocation(1));
    await w.attempt(() => p.setToPayGroup(1));
    await w.attempt(() => p.resetToPayFilters());
    await w.attempt(() => p.searchToPay('a'));
    await w.attempt(() => p.toPayGoTo(1));
    await w.attempt(() => p.toPayChangePageSize(1));
    await w.attempt(() => p.fetchPaid());
    await w.attempt(() => p.setPaidFilters());
    await w.attempt(() => p.setPaidGroup(1));
    await w.attempt(() => p.resetPaidFilters());
    await w.attempt(() => p.searchPaid('a'));
    await w.attempt(() => p.paidGoTo(1));
    await w.attempt(() => p.paidChangePageSize(1));
    await w.attempt(() => p.fetchPayments());
    await w.attempt(() => p.searchPayments('a'));
    await w.attempt(() => p.paymentsGoTo(1));
    await w.attempt(() => p.paymentsChangePageSize(1));
    await w.attempt(() async => p.beginSelection());
    await w.attempt(() async => p.endSelection());
    await w.attempt(() async => p.clearSelection());
    await w.attempt(() => p.toggleSelectAllMatching());
    await w.attempt(() => p.loadRoster());
    await w.attempt(() => p.loadAdviceLines(1));
    await w.attempt(() => p.loadChequeLeaves(companyId: 1, chequeBookId: '1'));
    await w.attempt(() => p.disburse(const {}));
    await w.attempt(() => p.ensureHoldCategories());
    await w.attempt(() => p.holdSelected(category: '1', reason: '1'));
    await w.attempt(() async => p.resetDataAndState());
    expect(p.hasListeners, isTrue, reason: 'still mounted in the app');
  });
}
