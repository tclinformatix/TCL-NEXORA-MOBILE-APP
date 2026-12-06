// CompanyHolidayProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/attendanceProviders/company_holiday_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('CompanyHolidayProvider answers every call', (w, backend) async {
    final p = w.read<CompanyHolidayProvider>();
    await w.attempt(() => p.checkActionPermissions(context: w.context, forceRefresh: true));
    await w.attempt(() => p.fetchUtils(force: true));
    await w.attempt(() => p.selectCompany(1));
    await w.attempt(() => p.selectLocation(1));
    await w.attempt(() => p.searchLocations('a'));
    await w.attempt(() => p.loadMoreLocations());
    await w.attempt(() => p.resetFilters());
    await w.attempt(() => p.handleSearch('a'));
    await w.attempt(() => p.fetchHolidays(force: true));
    await w.attempt(() => p.goToFirstPage());
    await w.attempt(() => p.goToPreviousPage());
    await w.attempt(() => p.goToNextPage());
    await w.attempt(() => p.goToLastPage());
    await w.attempt(() => p.jumpToPage(1));
    await w.attempt(() => p.changePageSize(1));
    await w.attempt(() => p.createHoliday(const {}));
    await w.attempt(() => p.fetchDetailsForEdit(1));
    await w.attempt(() => p.updateHoliday(1, const {}));
    await w.attempt(() => p.deleteHoliday(1));
    await w.attempt(() => p.fetchHistory(1, force: true));
    await w.attempt(() => p.loadFormLocations(companyId: 1));
    await w.attempt(() => p.searchFormLocations(1, 'a'));
    await w.attempt(() => p.loadMoreFormLocations(1));
    await w.attempt(() async => p.restoreNavigationState(const {}));
    await w.attempt(() async => p.resetDataAndState());
    expect(p.hasListeners, isTrue, reason: 'still mounted in the app');
  });
}
