// TaxSummaryProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:nexora/providers/payrollProviders/tax_summary_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('TaxSummaryProvider answers every call', (w, backend) async {
    final p = w.read<TaxSummaryProvider>();
    await w.attempt(
      () => p.checkActionPermissions(context: w.context, forceRefresh: true),
    );
    await w.attempt(() => p.fetchUtils(force: true));
    await w.attempt(() => p.loadLocationOptions());
    await w.attempt(() => p.searchLocations('a'));
    await w.attempt(() => p.loadMoreLocations());
    await w.attempt(() => p.selectCompany(1));
    await w.attempt(() => p.selectLocation(1));
    await w.attempt(() => p.setFiscalRange());
    await w.attempt(() => p.resetFilters());
    await w.attempt(() => p.handleSearch('a'));
    await w.attempt(() => p.clearSearch());
    await w.attempt(() => p.list.loadMore());
    await w.attempt(() => p.fetchRuns());
    await w.attempt(() => p.fetchRunSummary(1));
    await w.attempt(() => p.fetchEmployeesWithTax(1));
    await w.attempt(() => p.fetchEmployeeDetails(runId: 1, employeeId: '1'));
    await w.attempt(() => p.fetchFiscalSummary());
    await w.attempt(() async => p.resetDataAndState());
  });
}
