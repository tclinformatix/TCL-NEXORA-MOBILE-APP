// The vendor bill pages' providers, through the app's own repository, on
// sample data and on a failing server: every public call, in the order the
// pages make them.
import 'package:nexora/models/procurementManagement/vendor_bill_models.dart';
import 'package:nexora/providers/procurementManagementProviders/vendor_bill_details_provider.dart';
import 'package:nexora/providers/procurementManagementProviders/vendor_bill_list_provider.dart';
import 'package:nexora/repositories/procurementManagementRepositories/vendor_bill_repository.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('Vendor bill list answers every call', (w, backend) async {
    final p = VendorBillListProvider(w.read<VendorBillRepository>());
    await w.attempt(() => p.checkPermissions(w.context));
    await w.attempt(p.loadUtils);
    await w.attempt(p.loadCompanyOptions);
    await w.attempt(p.loadOptions);
    await w.attempt(() => p.selectCompany('c-1'));
    for (final (filter, value) in [
      (VendorBillListProvider.statusFilter, 'POSTED'),
      (VendorBillListProvider.matchFilter, 'MATCHED'),
      (VendorBillListProvider.supplierFilter, '31'),
      (VendorBillListProvider.fromFilter, '2026-12-01'),
      (VendorBillListProvider.toFilter, '2026-12-31'),
    ]) {
      await w.attempt(() => p.setFilter(filter, value));
    }
    await w.attempt(() => p.search('INV'));
    await w.attempt(p.resetFilters);
    await w.attempt(p.fetch);
    await w.attempt(p.list.loadMore);
    await w.attempt(p.list.retryMore);
    await w.attempt(() => p.options.suppliers.search('Delta'));
    await w.attempt(p.options.suppliers.loadMore);
    p.canView;
    p.canCreate;
    p.canEdit;
    p.canSubmit;
    p.canViewHistory;
    p.canViewAllHistory;
    p.restoreNavigationState(p.captureNavigationState() ?? const {});
    p.dispose();
  });

  providerTest('Vendor bill record answers every call', (w, backend) async {
    final p = VendorBillDetailsProvider(
      repository: w.read<VendorBillRepository>(),
      id: '1',
    );
    await w.attempt(() => p.checkPermissions(w.context));
    await w.attempt(p.load);
    await w.attempt(p.runMatch);
    await w.attempt(() => p.update({'remarks': 'New'}));
    await w.attempt(p.submit);
    await w.attempt(() => p.reject('Wrong supplier'));
    await w.attempt(() => p.reverse(date: '2026-12-20', reason: 'Duplicate'));
    await w.attempt(() => p.setPaymentHold(hold: true, reason: 'Dispute'));
    await w.attempt(() => p.setPaymentHold(hold: false));
    await w.attempt(p.refreshAfterDecision);
    p.canView;
    p.canEdit;
    p.canSubmit;
    p.canReject;
    p.canReverse;
    p.canHold;
    p.canViewHistory;
    p.canViewAllHistory;
    p.canOpenPurchaseOrder;
    p.isMatching;
    p.dispose();
  });

  providerTest('The vendor bill repository answers every call', (
    w,
    backend,
  ) async {
    final repository = w.read<VendorBillRepository>();
    await w.attempt(() => repository.fetchSuppliers(companyId: 'c-1'));
    await w.attempt(() => repository.fetchBillableLines(supplierId: '31'));
    await w.attempt(
      () => repository.create(
        const VendorBillDraft(
          supplierId: '31',
          purchaseOrderId: 'po41',
          billType: 'GOODS',
          invoiceNo: 'INV-1',
          invoiceDate: '2026-12-10',
        ),
      ),
    );
  });
}
