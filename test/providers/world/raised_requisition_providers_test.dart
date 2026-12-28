// The raised requisition pages' providers, through the app's own repository,
// on sample data and on a failing server: every public call, in the order the
// pages make them.
import 'package:nexora/providers/procurementManagementProviders/raised_requisition_details_provider.dart';
import 'package:nexora/providers/procurementManagementProviders/raised_requisition_list_provider.dart';
import 'package:nexora/repositories/procurementManagementRepositories/raised_requisition_repository.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('raised requisition list answers every call', (
    w,
    backend,
  ) async {
    final p = RaisedRequisitionListProvider(
      w.read<RaisedRequisitionRepository>(),
    );
    await w.attempt(() => p.checkPermissions(w.context));
    await w.attempt(p.loadUtils);
    await w.attempt(p.loadCompanyOptions);
    await w.attempt(p.loadOptions);
    await w.attempt(() => p.selectCompany('c-1'));
    await w.attempt(
      () => p.setFilter(RaisedRequisitionListProvider.statusFilter, 'PENDING'),
    );
    await w.attempt(
      () => p.setFilter(RaisedRequisitionListProvider.requisitionFilter, 'r-1'),
    );
    await w.attempt(
      () => p.setFilter(RaisedRequisitionListProvider.fromFilter, '2026-01-01'),
    );
    await w.attempt(() => p.search('a'));
    await w.attempt(p.resetFilters);
    await w.attempt(p.fetch);
    await w.attempt(p.list.loadMore);
    await w.attempt(p.list.retryMore);
    await w.attempt(() => p.options.requisitions.search('REQ'));
    await w.attempt(p.options.requisitions.loadMore);
    await w.attempt(() => p.delete('1'));
    p.restoreNavigationState(p.captureNavigationState() ?? const {});
    p.dispose();
  });

  providerTest('raised requisition record answers every call', (
    w,
    backend,
  ) async {
    final p = RaisedRequisitionDetailsProvider(
      repository: w.read<RaisedRequisitionRepository>(),
      id: '1',
    );
    await w.attempt(() => p.checkPermissions(w.context));
    await w.attempt(p.load);
    await w.attempt(() => p.updateRemarks('Deliver north'));
    await w.attempt(p.delete);
    p.dispose();
  });
}
