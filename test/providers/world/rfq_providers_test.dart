// The RFQ pages' providers, through the app's own repository, on sample data
// and on a failing server: every public call, in the order the pages make them.
import 'package:nexora/providers/procurementManagementProviders/rfq_details_provider.dart';
import 'package:nexora/providers/procurementManagementProviders/rfq_list_provider.dart';
import 'package:nexora/repositories/procurementManagementRepositories/rfq_repository.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('RFQ list answers every call', (w, backend) async {
    final p = RfqListProvider(w.read<RfqRepository>());
    await w.attempt(() => p.checkPermissions(w.context));
    await w.attempt(p.loadUtils);
    await w.attempt(p.loadCompanyOptions);
    await w.attempt(p.loadOptions);
    await w.attempt(() => p.selectCompany('c-1'));
    await w.attempt(() => p.setFilter(RfqListProvider.statusFilter, 'DRAFT'));
    await w.attempt(() => p.setFilter(RfqListProvider.supplierFilter, 's-1'));
    await w.attempt(() => p.setFilter(RfqListProvider.raisedFilter, '1'));
    await w.attempt(() => p.setFilter(RfqListProvider.poFilter, 'o-1'));
    await w.attempt(
      () => p.setFilter(RfqListProvider.fromFilter, '2026-01-01'),
    );
    await w.attempt(() => p.search('a'));
    await w.attempt(p.resetFilters);
    await w.attempt(p.fetch);
    await w.attempt(p.list.loadMore);
    await w.attempt(p.list.retryMore);
    await w.attempt(() => p.options.suppliers.search('Acme'));
    await w.attempt(p.options.suppliers.loadMore);
    await w.attempt(() => p.options.raisedRequisitions.search('RFP'));
    await w.attempt(p.options.raisedRequisitions.loadMore);
    await w.attempt(() => p.options.purchaseOrders.search('PO'));
    await w.attempt(p.options.purchaseOrders.loadMore);
    await w.attempt(p.options.terms.load);
    await w.attempt(() => p.options.terms.search('Supply'));
    await w.attempt(p.options.terms.loadMore);
    p.restoreNavigationState(p.captureNavigationState() ?? const {});
    p.dispose();
  });

  providerTest('RFQ record answers every call', (w, backend) async {
    final p = RfqDetailsProvider(repository: w.read<RfqRepository>(), id: '1');
    await w.attempt(() => p.checkPermissions(w.context));
    await w.attempt(p.load);
    await w.attempt(p.resolveCompany);
    await w.attempt(p.publish);
    await w.attempt(p.cancel);
    await w.attempt(
      () => p.update(
        supplierIds: ['s-1'],
        deadline: '2099-12-30',
        deliveryLocation: 'Depot',
        notes: '',
      ),
    );
    await w.attempt(() => p.updateLine('1', quantity: 2, description: 'Bags'));
    p.dispose();
  });
}
