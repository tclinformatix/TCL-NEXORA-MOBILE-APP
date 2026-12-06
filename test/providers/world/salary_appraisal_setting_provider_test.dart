// SalaryAppraisalSettingProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/salaryAppraisalProviders/salary_appraisal_setting_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('SalaryAppraisalSettingProvider answers every call', (w, backend) async {
    final p = w.read<SalaryAppraisalSettingProvider>();
    await w.attempt(() => p.checkActionPermissions(context: w.context, forceRefresh: true));
    await w.attempt(() => p.fetchUtils(force: true));
    await w.attempt(() => p.selectCompany(1));
    await w.attempt(() => p.resetFilters());
    await w.attempt(() => p.goToFirstPage());
    await w.attempt(() => p.goToPreviousPage());
    await w.attempt(() => p.goToNextPage());
    await w.attempt(() => p.goToLastPage());
    await w.attempt(() => p.jumpToPage(1));
    await w.attempt(() => p.changePageSize(1));
    await w.attempt(() => p.fetchSettings());
    await w.attempt(() => p.refreshList());
    await w.attempt(() => p.createSetting(const {}));
    await w.attempt(() => p.fetchHistoryById(id: 1, force: true));
    await w.attempt(() async => p.clearHistoryById());
    await w.attempt(() async => p.restoreNavigationState(const {}));
    await w.attempt(() async => p.resetDataAndState());
    expect(p.hasListeners, isTrue, reason: 'still mounted in the app');
  });
}
