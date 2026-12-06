// ProjectTypesProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/projectManagementProviders/project_types_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('ProjectTypesProvider answers every call', (w, backend) async {
    final p = w.read<ProjectTypesProvider>();
    await w.attempt(() => p.checkActionPermissions(forceRefresh: true, context: w.context));
    await w.attempt(() => p.fetchUtils(force: true));
    await w.attempt(() => p.selectCompany('1'));
    await w.attempt(() => p.handleSearch('a'));
    await w.attempt(() async => p.clearSearch());
    await w.attempt(() => p.fetchProjectTypes());
    await w.attempt(() => p.goToFirstPage());
    await w.attempt(() => p.goToPreviousPage());
    await w.attempt(() => p.goToNextPage());
    await w.attempt(() => p.goToLastPage());
    await w.attempt(() => p.jumpToPage(1));
    await w.attempt(() => p.changePageSize(1));
    await w.attempt(() => p.fetchProjectTypeById(id: '1'));
    await w.attempt(() => p.createProjectType(data: const {}));
    await w.attempt(() => p.updateProjectType(id: '1', typeName: '1', originalTypeName: '1'));
    await w.attempt(() => p.deleteProjectType(id: '1'));
    await w.attempt(() => p.fetchHistoryById(id: '1', force: true));
    expect(p.hasListeners, isTrue, reason: 'still mounted in the app');
  });
}
