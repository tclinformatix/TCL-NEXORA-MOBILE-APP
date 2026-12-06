// SalaryDeductionTypeProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/salaryProviders/salary_deduction_type_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('SalaryDeductionTypeProvider answers every call', (w, backend) async {
    final p = w.read<SalaryDeductionTypeProvider>();
    await w.attempt(() => p.checkActionPermissions(context: w.context, forceRefresh: true));
    await w.attempt(() => p.fetchUtils(force: true));
    await w.attempt(() => p.selectCompany(1));
    await w.attempt(() => p.selectCategory('a'));
    await w.attempt(() => p.selectCalculationType('a'));
    await w.attempt(() => p.selectMandatory(true));
    await w.attempt(() => p.selectStatus(true));
    await w.attempt(() => p.resetFilters());
    await w.attempt(() => p.handleSearch('a'));
    await w.attempt(() => p.clearSearch());
    await w.attempt(() => p.goToFirstPage());
    await w.attempt(() => p.goToPreviousPage());
    await w.attempt(() => p.goToNextPage());
    await w.attempt(() => p.goToLastPage());
    await w.attempt(() => p.jumpToPage(1));
    await w.attempt(() => p.changePageSize(1));
    await w.attempt(() => p.fetchDeductionTypes());
    await w.attempt(() => p.refreshList());
    await w.attempt(() => p.createDeductionType(const {}));
    await w.attempt(() => p.fetchHistoryById(id: 1, force: true));
    await w.attempt(() async => p.clearHistoryById());
    await w.attempt(() async => p.restoreNavigationState(const {}));
    await w.attempt(() async => p.resetDataAndState());
    expect(p.hasListeners, isTrue, reason: 'still mounted in the app');
  });
}
