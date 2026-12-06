// MyRegularizationRequestProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/attendanceProviders/my_regularization_request_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('MyRegularizationRequestProvider answers every call', (w, backend) async {
    final p = w.read<MyRegularizationRequestProvider>();
    await w.attempt(() => p.checkActionPermissions(context: w.context, forceRefresh: true));
    await w.attempt(() => p.fetchUtils(force: true));
    await w.attempt(() => p.fetchRequests());
    await w.attempt(() => p.selectCompany(1));
    await w.attempt(() => p.selectRequestedStatus('a'));
    await w.attempt(() => p.selectStatus('a'));
    await w.attempt(() => p.selectStartDate(DateTime(2026, 12, 1)));
    await w.attempt(() => p.selectEndDate(DateTime(2026, 12, 1)));
    await w.attempt(() => p.resetFilters());
    await w.attempt(() => p.goToFirstPage());
    await w.attempt(() => p.goToPreviousPage());
    await w.attempt(() => p.goToNextPage());
    await w.attempt(() => p.goToLastPage());
    await w.attempt(() => p.jumpToPage(1));
    await w.attempt(() => p.changePageSize(1));
    await w.attempt(() => p.fetchHistoryById(id: 1, force: true));
    await w.attempt(() => p.fetchCreateAttendance(companyId: 1, date: DateTime(2026, 12, 1)));
    await w.attempt(() async => p.resetCreateAttendance());
    await w.attempt(() => p.loadCreateLeaveOptions(companyId: 1));
    await w.attempt(() => p.loadMoreCreateLeaveOptions(companyId: 1));
    await w.attempt(() => p.createRequest(const {}));
    await w.attempt(() async => p.restoreNavigationState(const {}));
    await w.attempt(() async => p.resetDataAndState());
    expect(p.hasListeners, isTrue, reason: 'still mounted in the app');
  });
}
