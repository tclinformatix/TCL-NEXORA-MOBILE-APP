// The purchase order pages' providers, through the app's own repository, on
// sample data and on a failing server: every public call, in the order the
// pages make them. The exports are asked for without a download manager, so
// nothing is downloaded; the widget tests cover the files.
import 'package:nexora/providers/procurementManagementProviders/purchase_order_details_provider.dart';
import 'package:nexora/providers/procurementManagementProviders/purchase_order_list_provider.dart';
import 'package:nexora/repositories/procurementManagementRepositories/purchase_order_repository.dart';

import '../../helpers/provider_world.dart';

const _line = PoLineInput(
  itemId: '1',
  unitId: '2',
  quantity: 3,
  unitPrice: 40,
  vatPercentage: 5,
);

const _header = PurchaseOrderHeaderInput(
  termsId: '5',
  termsText: '<p>Net 30</p>',
  expectedDeliveryDate: '2099-12-30',
  exchangeRate: 1,
  purchaseCurrencyId: '1',
  exchangeCurrencyId: '1',
  defaultVatPercentage: 7,
  defaultAitPercentage: 2,
);

void main() {
  providerTest('Purchase order list answers every call', (w, backend) async {
    final p = PurchaseOrderListProvider(w.read<PurchaseOrderRepository>());
    await w.attempt(() => p.checkPermissions(w.context));
    await w.attempt(p.loadUtils);
    await w.attempt(p.loadCompanyOptions);
    await w.attempt(p.loadOptions);
    await w.attempt(() => p.selectCompany('c-1'));
    for (final (filter, value) in [
      (PurchaseOrderListProvider.statusFilter, 'DRAFT'),
      (PurchaseOrderListProvider.supplierFilter, 's-1'),
      (PurchaseOrderListProvider.rfqFilter, 'q-1'),
      (PurchaseOrderListProvider.raisedFilter, '7'),
      (PurchaseOrderListProvider.modeFilter, 'direct'),
      (PurchaseOrderListProvider.fromFilter, '2026-01-01'),
      (PurchaseOrderListProvider.toFilter, '2026-12-31'),
    ]) {
      await w.attempt(() => p.setFilter(filter, value));
    }
    await w.attempt(() => p.search('a'));
    await w.attempt(p.resetFilters);
    await w.attempt(p.fetch);
    await w.attempt(p.list.loadMore);
    await w.attempt(p.list.retryMore);
    await w.attempt(() => p.options.suppliers.search('Acme'));
    await w.attempt(p.options.suppliers.loadMore);
    await w.attempt(() => p.options.items.search('Cement'));
    p.modes;
    p.restoreNavigationState(p.captureNavigationState() ?? const {});
    p.dispose();
  });

  providerTest('Purchase order record answers every call', (w, backend) async {
    final p = PurchaseOrderDetailsProvider(
      repository: w.read<PurchaseOrderRepository>(),
      id: '1',
    );
    await w.attempt(() => p.checkPermissions(w.context));
    await w.attempt(p.load);
    await w.attempt(p.resolveCompany);
    await w.attempt(p.submit);
    await w.attempt(p.cancel);
    await w.attempt(() => p.assignSupplier('s-1'));
    await w.attempt(() => p.saveHeader(_header));
    await w.attempt(
      () => p.saveHeader(_header, applyVat: true, applyAit: true),
    );
    await w.attempt(() => p.addLine(_line));
    await w.attempt(() => p.updateLine('1', _line));
    await w.attempt(() => p.deleteLine('1'));
    await w.attempt(() => p.includeLines(const [_line]));
    await w.attempt(p.loadStatusLog);
    await w.attempt(p.openAnalytics);
    await w.attempt(p.openAnalytics);
    await w.attempt(p.loadAnalytics);
    await w.attempt(() => p.loadPriceHistory('item-1'));
    await w.attempt(p.refreshAfterDecision);
    await w.attempt(p.exportPdf);
    await w.attempt(p.exportExcel);
    p.dispose();
  });
}
