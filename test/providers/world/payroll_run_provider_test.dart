// PayrollRunProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/payrollProviders/payroll_run_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('PayrollRunProvider answers every call', (w, backend) async {
    final p = w.read<PayrollRunProvider>();
    await w.attempt(() => p.checkActionPermissions(context: w.context, forceRefresh: true));
    await w.attempt(() => p.fetchUtils(force: true));
    await w.attempt(() => p.selectCompany(1));
    await w.attempt(() => p.selectLocation(1));
    await w.attempt(() => p.selectPayPeriod(1));
    await w.attempt(() => p.selectStatus('pending'));
    await w.attempt(() => p.toggleStatus('pending'));
    await w.attempt(() => p.setStartDate(DateTime(2026, 12, 1)));
    await w.attempt(() => p.setEndDate(DateTime(2026, 12, 1)));
    await w.attempt(() => p.resetFilters());
    await w.attempt(() => p.searchLocations('a'));
    await w.attempt(() => p.loadMoreLocations());
    await w.attempt(() => p.searchPayPeriods('a'));
    await w.attempt(() => p.loadMorePayPeriods());
    await w.attempt(() => p.fetchRuns());
    await w.attempt(() => p.fetchSummary());
    await w.attempt(() => p.refreshAccountingStatus());
    await w.attempt(() => p.refresh());
    await w.attempt(() => p.handleSearch('a'));
    await w.attempt(() => p.clearSearch());
    await w.attempt(() => p.goToPage(1));
    await w.attempt(() => p.changePageSize(1));
    await w.attempt(() => p.createRun(const {}));
    await w.attempt(() => p.deleteRun(1));
    await w.attempt(() async => p.clearHistoryById());
    await w.attempt(() => p.fetchHistoryById(id: 1, force: true));
    await w.attempt(() async => p.restoreNavigationState(const {}));
    await w.attempt(() async => p.resetDataAndState());
    expect(p.hasListeners, isTrue, reason: 'still mounted in the app');
  });
}
