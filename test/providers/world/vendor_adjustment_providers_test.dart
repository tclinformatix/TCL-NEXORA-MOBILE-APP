// The vendor adjustment pages' providers, through the app's own repository, on
// sample data and on a failing server: every public call, in the order the
// pages make them.
import 'package:nexora/models/procurementManagement/vendor_adjustment_models.dart';
import 'package:nexora/providers/procurementManagementProviders/vendor_adjustment_details_provider.dart';
import 'package:nexora/providers/procurementManagementProviders/vendor_adjustment_list_provider.dart';
import 'package:nexora/repositories/procurementManagementRepositories/vendor_adjustment_repository.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('Vendor adjustment list answers every call', (w, backend) async {
    final p = VendorAdjustmentListProvider(
      w.read<VendorAdjustmentRepository>(),
    );
    await w.attempt(() => p.checkPermissions(w.context));
    await w.attempt(p.loadUtils);
    await w.attempt(p.loadCompanyOptions);
    await w.attempt(p.loadOptions);
    await w.attempt(() => p.selectCompany('c-1'));
    for (final (filter, value) in [
      (VendorAdjustmentListProvider.statusFilter, 'POSTED'),
      (VendorAdjustmentListProvider.supplierFilter, '31'),
      (VendorAdjustmentListProvider.fromFilter, '2026-12-01'),
      (VendorAdjustmentListProvider.toFilter, '2026-12-31'),
    ]) {
      await w.attempt(() => p.setFilter(filter, value));
    }
    await w.attempt(() => p.search('Delta'));
    await w.attempt(p.resetFilters);
    await w.attempt(p.fetch);
    await w.attempt(p.list.loadMore);
    await w.attempt(p.list.retryMore);
    await w.attempt(() => p.options.suppliers.search('Delta'));
    await w.attempt(p.options.suppliers.loadMore);
    p.canView;
    p.canCreate;
    p.canViewHistory;
    p.restoreNavigationState(p.captureNavigationState() ?? const {});
    p.dispose();
  });

  providerTest('Vendor adjustment record answers every call', (
    w,
    backend,
  ) async {
    final p = VendorAdjustmentDetailsProvider(
      repository: w.read<VendorAdjustmentRepository>(),
      id: '1',
    );
    const draft = VendorAdjustmentDraft(
      supplierId: '31',
      date: '2026-12-15',
      lines: [AdjustmentLineEntry(advanceId: '71', billId: '7', amount: 10)],
    );
    await w.attempt(() => p.checkPermissions(w.context));
    await w.attempt(p.load);
    await w.attempt(() => p.update(draft));
    await w.attempt(p.submit);
    await w.attempt(p.approve);
    await w.attempt(() => p.reject('Wrong bill'));
    await w.attempt(() => p.cancel('Not needed'));
    await w.attempt(p.post);
    await w.attempt(() => p.reverse(date: '2026-12-20', reason: 'Duplicate'));
    await w.attempt(p.refreshAfterDecision);
    p.canView;
    p.canEdit;
    p.canSubmit;
    p.canApprove;
    p.canReject;
    p.canPost;
    p.canCancel;
    p.canReverse;
    p.canViewHistory;
    p.dispose();
  });

  providerTest('The vendor adjustment repository answers every call', (
    w,
    backend,
  ) async {
    final repository = w.read<VendorAdjustmentRepository>();
    await w.attempt(() => repository.fetchSuppliers(companyId: 'c-1'));
    await w.attempt(() => repository.fetchOpenBills(supplierId: '31'));
    await w.attempt(() => repository.fetchOpenCredits(supplierId: '31'));
    await w.attempt(() => repository.suggest('7'));
    await w.attempt(
      () => repository.create(
        const VendorAdjustmentDraft(supplierId: '31', date: '2026-12-15'),
      ),
    );
  });
}
