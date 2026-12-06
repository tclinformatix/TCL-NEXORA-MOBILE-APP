// HierarchyLinesProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/employeeProviders/hierarchy_lines_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('HierarchyLinesProvider answers every call', (w, backend) async {
    final p = w.read<HierarchyLinesProvider>();
    await w.attempt(() => p.fetchUtils(force: true));
    await w.attempt(() => p.searchLocations('a'));
    await w.attempt(() => p.loadMoreLocations());
    await w.attempt(() => p.searchDepartments('a'));
    await w.attempt(() => p.loadMoreDepartments());
    await w.attempt(() => p.searchDesignations('a'));
    await w.attempt(() => p.loadMoreDesignations());
    await w.attempt(() => p.searchEmployees('a'));
    await w.attempt(() => p.loadMoreEmployees());
    await w.attempt(() => p.selectCompany(1));
    await w.attempt(() => p.selectLocation(1));
    await w.attempt(() => p.selectDepartment(1));
    await w.attempt(() => p.selectDesignation(1));
    await w.attempt(() => p.selectEmployee('1'));
    await w.attempt(() => p.resetFilters());
    await w.attempt(() => p.handleSearch('a'));
    await w.attempt(() => p.clearSearch());
    await w.attempt(() => p.loadPage());
    await w.attempt(() => p.fetchLines());
    await w.attempt(() => p.refreshList());
    await w.attempt(() => p.createLine(const {}));
    await w.attempt(() => p.updateLine(1, const {}));
    await w.attempt(() => p.bulkAssign(const []));
    await w.attempt(() => p.reassignManager(fromManagerId: '1'));
    await w.attempt(() => p.requestHistoryById('1'));
    await w.attempt(() async => p.resetDataAndState());
    expect(p.hasListeners, isTrue, reason: 'still mounted in the app');
  });
}
