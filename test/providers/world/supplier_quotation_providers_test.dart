// The supplier quotation pages' providers, through the app's own repository, on
// sample data and on a failing server: every public call, in the order the
// pages make them.
import 'package:nexora/models/procurementManagement/supplier_quotation_models.dart';
import 'package:nexora/providers/procurementManagementProviders/supplier_quotation_details_provider.dart';
import 'package:nexora/providers/procurementManagementProviders/supplier_quotation_list_provider.dart';
import 'package:nexora/repositories/procurementManagementRepositories/supplier_quotation_repository.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('Supplier quotation list answers every call', (
    w,
    backend,
  ) async {
    final p = SupplierQuotationListProvider(
      w.read<SupplierQuotationRepository>(),
    );
    await w.attempt(() => p.checkPermissions(w.context));
    await w.attempt(p.loadUtils);
    await w.attempt(p.loadCompanyOptions);
    await w.attempt(p.loadOptions);
    await w.attempt(() => p.selectCompany('c-1'));
    await w.attempt(
      () => p.setFilter(SupplierQuotationListProvider.statusFilter, 'VIEWED'),
    );
    await w.attempt(
      () => p.setFilter(SupplierQuotationListProvider.rfqFilter, 'q-1'),
    );
    await w.attempt(
      () => p.setFilter(SupplierQuotationListProvider.supplierFilter, 's-1'),
    );
    await w.attempt(
      () => p.setFilter(SupplierQuotationListProvider.fromFilter, '2026-01-01'),
    );
    await w.attempt(
      () => p.setFilter(SupplierQuotationListProvider.toFilter, '2026-12-31'),
    );
    await w.attempt(() => p.search('a'));
    await w.attempt(p.resetFilters);
    await w.attempt(p.fetch);
    await w.attempt(p.list.loadMore);
    await w.attempt(p.list.retryMore);
    await w.attempt(() => p.options.suppliers.search('Acme'));
    await w.attempt(p.options.suppliers.loadMore);
    await w.attempt(() => p.options.rfqs.search('RFQ'));
    await w.attempt(p.options.rfqs.loadMore);
    p.restoreNavigationState(p.captureNavigationState() ?? const {});
    p.dispose();
  });

  providerTest('Supplier quotation record answers every call', (
    w,
    backend,
  ) async {
    final p = SupplierQuotationDetailsProvider(
      repository: w.read<SupplierQuotationRepository>(),
      id: '1',
    );
    const prices = QuotationPrices(unitPrice: 2);
    await w.attempt(() => p.checkPermissions(w.context));
    await w.attempt(p.load);
    await w.attempt(p.resolveCompany);
    await w.attempt(p.unquotedLines);
    await w.attempt(
      () => p.updateTaxes(vatPercentage: 5, aitPercentage: 2, discount: 1),
    );
    await w.attempt(p.submit);
    await w.attempt(p.cancel);
    await w.attempt(() => p.addLine('1', prices));
    await w.attempt(() => p.updateLine('1', prices));
    await w.attempt(() => p.deleteLine('1'));
    p.dispose();
  });
}
