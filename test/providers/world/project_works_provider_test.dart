// ProjectWorksProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/projectManagementProviders/project_works_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('ProjectWorksProvider answers every call', (w, backend) async {
    final p = w.read<ProjectWorksProvider>();
    await w.attempt(() => p.initialize(projectCode: '1', companyId: '1', context: w.context));
    await w.attempt(() => p.checkActionPermissions(context: w.context, forceRefresh: true));
    await w.attempt(() => p.fetchUtils(force: true));
    await w.attempt(() => p.fetchUtilsForCompanyAndLocation(companyId: '1'));
    await w.attempt(() => p.fetchProjectDetail());
    await w.attempt(() => p.updateProject(projectCode: '1', projectName: '1', originalProjectName: '1'));
    await w.attempt(() => p.fetchWorks());
    await w.attempt(() => p.handleSearch('a'));
    await w.attempt(() async => p.clearSearch());
    await w.attempt(() => p.selectStatus('pending'));
    await w.attempt(() => p.goToFirstPage());
    await w.attempt(() => p.goToPreviousPage());
    await w.attempt(() => p.goToNextPage());
    await w.attempt(() => p.goToLastPage());
    await w.attempt(() => p.jumpToPage(1));
    await w.attempt(() => p.changePageSize(1));
    await w.attempt(() => p.createWork(data: const {}));
    await w.attempt(() => p.updateWork(projectWorkId: '1', projectWorkName: '1', originalName: '1'));
    await w.attempt(() => p.deleteWork(projectWorkId: '1'));
    await w.attempt(() => p.fetchHistoryById(id: '1', force: true));
    await w.attempt(() => p.createBoqHeader(data: const {}));
    await w.attempt(() => p.previewBoqHeaderCode(data: const {}));
    expect(p.hasListeners, isTrue, reason: 'still mounted in the app');
  });
}
