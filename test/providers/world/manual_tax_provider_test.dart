// ManualTaxProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/payrollProviders/manual_tax_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('ManualTaxProvider answers every call', (w, backend) async {
    final p = w.read<ManualTaxProvider>();
    await w.attempt(() => p.checkActionPermissions(context: w.context, forceRefresh: true));
    await w.attempt(() => p.loadFilterOptions());
    await w.attempt(() => p.searchLocations('a'));
    await w.attempt(() => p.loadMoreLocations());
    await w.attempt(() => p.searchDepartments('a'));
    await w.attempt(() => p.loadMoreDepartments());
    await w.attempt(() => p.searchDesignations('a'));
    await w.attempt(() => p.loadMoreDesignations());
    await w.attempt(() => p.searchEmployees('a'));
    await w.attempt(() => p.loadMoreEmployees());
    await w.attempt(() => p.loadFormEmployees());
    await w.attempt(() => p.searchFormEmployees('a'));
    await w.attempt(() => p.loadMoreFormEmployees());
    await w.attempt(() => p.fetchUtils(force: true));
    await w.attempt(() => p.selectCompany(1));
    await w.attempt(() => p.selectLocation(1));
    await w.attempt(() => p.selectDepartment(1));
    await w.attempt(() => p.selectDesignation(1));
    await w.attempt(() => p.selectEmployee('1'));
    await w.attempt(() => p.resetFilters());
    await w.attempt(() => p.handleSearch('a'));
    await w.attempt(() => p.clearSearch());
    await w.attempt(() => p.goToFirstPage());
    await w.attempt(() => p.goToPreviousPage());
    await w.attempt(() => p.goToNextPage());
    await w.attempt(() => p.goToLastPage());
    await w.attempt(() => p.jumpToPage(1));
    await w.attempt(() => p.changePageSize(1));
    await w.attempt(() => p.fetchManualTaxes());
    await w.attempt(() => p.createManualTax(const {}));
    await w.attempt(() => p.updateManualTax(1, const {}));
    await w.attempt(() => p.deleteManualTax(1));
    await w.attempt(() => p.fetchHistoryById(id: 1, force: true));
    await w.attempt(() async => p.clearHistoryById());
    await w.attempt(() async => p.resetDataAndState());
    expect(p.hasListeners, isTrue, reason: 'still mounted in the app');
  });
}
