// AssetMeterReadingProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/assetManagementProviders/asset_meter_reading_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('AssetMeterReadingProvider answers every call', (w, backend) async {
    final p = w.read<AssetMeterReadingProvider>();
    await w.attempt(() => p.checkActionPermissions(forceRefresh: true, context: w.context));
    await w.attempt(() => p.fetchUtils());
    await w.attempt(() => p.fetchUtilsForModal('1'));
    await w.attempt(() => p.fetchDetailById('1'));
    await w.attempt(() => p.selectCompany('1'));
    await w.attempt(() => p.selectAsset(1));
    await w.attempt(() => p.selectMeterType('1'));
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
    await w.attempt(() => p.createReading(const {}));
    await w.attempt(() => p.updateReading('1', const {}));
    await w.attempt(() => p.deleteReading('1'));
    await w.attempt(() => p.fetchHistoryById(id: '1', force: true));
    await w.attempt(() async => p.resetDataAndState());
    expect(p.hasListeners, isTrue, reason: 'still mounted in the app');
  });
}
