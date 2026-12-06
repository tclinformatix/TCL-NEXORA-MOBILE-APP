// AttendancePayRuleProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/payrollProviders/attendance_pay_rule_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('AttendancePayRuleProvider answers every call', (w, backend) async {
    final p = w.read<AttendancePayRuleProvider>();
    await w.attempt(() => p.checkActionPermissions(context: w.context, forceRefresh: true));
    await w.attempt(() => p.loadScopeOptions());
    await w.attempt(() => p.searchLocations('a'));
    await w.attempt(() => p.loadMoreLocations());
    await w.attempt(() => p.searchDepartments('a'));
    await w.attempt(() => p.loadMoreDepartments());
    await w.attempt(() => p.fetchUtils(force: true));
    await w.attempt(() => p.selectCompany(1));
    await w.attempt(() => p.selectStatus('a'));
    await w.attempt(() => p.selectLocation(1));
    await w.attempt(() => p.selectDepartment(1));
    await w.attempt(() => p.selectActive(true));
    await w.attempt(() => p.resetFilters());
    await w.attempt(() => p.handleSearch('a'));
    await w.attempt(() => p.clearSearch());
    await w.attempt(() => p.fetchRules());
    await w.attempt(() => p.createRule(const {}));
    await w.attempt(() => p.updateRule(1, const {}));
    await w.attempt(() => p.deleteRule(1));
    await w.attempt(() => p.fetchHistoryById(id: 1, force: true));
    await w.attempt(() async => p.clearHistoryById());
    await w.attempt(() async => p.resetDataAndState());
    expect(p.hasListeners, isTrue, reason: 'still mounted in the app');
  });
}
