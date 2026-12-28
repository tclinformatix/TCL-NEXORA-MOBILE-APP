// The comparative statement pages' providers, through the app's own repository,
// on sample data and on a failing server: every public call, in the order the
// pages make them. The PDF export is left to the widget tests: here it would
// download for real.
import 'package:nexora/providers/procurementManagementProviders/comparative_statement_details_provider.dart';
import 'package:nexora/providers/procurementManagementProviders/comparative_statement_list_provider.dart';
import 'package:nexora/repositories/procurementManagementRepositories/comparative_statement_repository.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('Comparative statement list answers every call', (
    w,
    backend,
  ) async {
    final p = ComparativeStatementListProvider(
      w.read<ComparativeStatementRepository>(),
    );
    await w.attempt(() => p.checkPermissions(w.context));
    await w.attempt(p.loadUtils);
    await w.attempt(p.loadCompanyOptions);
    await w.attempt(p.loadOptions);
    await w.attempt(() => p.selectCompany('c-1'));
    await w.attempt(
      () => p.setFilter(ComparativeStatementListProvider.statusFilter, 'DRAFT'),
    );
    await w.attempt(
      () => p.setFilter(ComparativeStatementListProvider.rfqFilter, 'q-1'),
    );
    await w.attempt(
      () => p.setFilter(
        ComparativeStatementListProvider.fromFilter,
        '2026-01-01',
      ),
    );
    await w.attempt(
      () =>
          p.setFilter(ComparativeStatementListProvider.toFilter, '2026-12-31'),
    );
    await w.attempt(() => p.search('a'));
    await w.attempt(p.resetFilters);
    await w.attempt(p.fetch);
    await w.attempt(p.list.loadMore);
    await w.attempt(p.list.retryMore);
    await w.attempt(() => p.options.rfqs.search('RFQ'));
    await w.attempt(p.options.rfqs.loadMore);
    p.restoreNavigationState(p.captureNavigationState() ?? const {});
    p.dispose();
  });

  providerTest('Comparative statement record answers every call', (
    w,
    backend,
  ) async {
    final p = ComparativeStatementDetailsProvider(
      repository: w.read<ComparativeStatementRepository>(),
      id: '1',
    );
    await w.attempt(() => p.checkPermissions(w.context));
    await w.attempt(p.load);
    await w.attempt(p.resolveCompany);
    await w.attempt(
      () => p.awardLine(rfqLineId: '1', quotationLineId: '11', notes: 'Best'),
    );
    await w.attempt(() => p.awardLine(rfqLineId: '1', quotationLineId: null));
    await w.attempt(() => p.awardAll(quotationId: '6'));
    await w.attempt(p.submit);
    await w.attempt(p.redraft);
    await w.attempt(p.cancel);
    await w.attempt(p.refreshAfterDecision);
    p.dispose();
  });
}
