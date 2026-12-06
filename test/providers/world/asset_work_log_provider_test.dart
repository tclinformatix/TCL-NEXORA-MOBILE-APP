// AssetWorkLogProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/assetManagementProviders/asset_work_log_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('AssetWorkLogProvider answers every call', (w, backend) async {
    final p = w.read<AssetWorkLogProvider>();
    await w.attempt(() => p.checkActionPermissions(forceRefresh: true, context: w.context));
    await w.attempt(() => p.fetchUtils());
    await w.attempt(() => p.fetchUtilsForModal());
    await w.attempt(() => p.fetchDetailById(1));
    await w.attempt(() => p.fetchMeterReadingDetailById('1'));
    await w.attempt(() => p.fetchFuelLogDetailById('1'));
    await w.attempt(() => p.selectCompany('1'));
    await w.attempt(() => p.selectAsset(1));
    await w.attempt(() => p.selectProject('1'));
    await w.attempt(() => p.selectOperator('1'));
    await w.attempt(() => p.selectDateFrom(DateTime(2026, 12, 1)));
    await w.attempt(() => p.selectDateTo(DateTime(2026, 12, 1)));
    await w.attempt(() => p.goToFirstPage());
    await w.attempt(() => p.goToPreviousPage());
    await w.attempt(() => p.goToNextPage());
    await w.attempt(() => p.goToLastPage());
    await w.attempt(() => p.jumpToPage(1));
    await w.attempt(() => p.changePageSize(1));
    await w.attempt(() => p.handleSearch('a'));
    await w.attempt(() async => p.clearSearch());
    await w.attempt(() => p.fetchList());
    await w.attempt(() => p.createLog(const {}));
    await w.attempt(() => p.updateLog('1', const {}));
    await w.attempt(() => p.deleteLog('1'));
    await w.attempt(() => p.fetchHistoryById(id: '1', force: true));
    await w.attempt(() async => p.resetDataAndState());
    expect(p.hasListeners, isTrue, reason: 'still mounted in the app');
  });
}
