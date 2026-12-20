// BoqManagementProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:nexora/providers/projectManagementProviders/boq_management_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('BoqManagementProvider answers every call', (w, backend) async {
    final p = w.read<BoqManagementProvider>();
    await w.attempt(
      () => p.checkActionPermissions(context: w.context, forceRefresh: true),
    );
    await w.attempt(() => p.fetchUtils(force: true));
    await w.attempt(() => p.fetchUtilsForCompany('1'));
    await w.attempt(() => p.fetchUtilsForProject('1', '1'));
    await w.attempt(() => p.fetchProjectsForCompany('1'));
    await w.attempt(() => p.fetchProjectWorksForProject('1', '1'));
    await w.attempt(() => p.selectCompany('1'));
    await w.attempt(() => p.selectProject('1'));
    await w.attempt(() => p.selectProjectWork('1'));
    await w.attempt(() => p.selectStatus('pending'));
    await w.attempt(() => p.resetFilters());
    await w.attempt(() => p.handleSearch('a'));
    await w.attempt(() async => p.clearSearch());
    await w.attempt(() => p.fetchBoqHeaders());
    await w.attempt(() => p.list.loadMore());
    await w.attempt(() => p.fetchBoqHeaderById(1));
    await w.attempt(() => p.previewBoqHeaderCode(data: const {}));
    await w.attempt(() => p.createBoqHeader(data: const {}));
    await w.attempt(() => p.updateBoqHeader(id: 1, data: const {}));
    await w.attempt(() => p.deleteBoqHeader(1));
    await w.attempt(() => p.fetchHistoryById(id: '1', force: true));
  });
}
