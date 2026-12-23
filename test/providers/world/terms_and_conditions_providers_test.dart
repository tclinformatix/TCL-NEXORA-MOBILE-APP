// The terms and conditions pages' providers, through the app's own repository,
// on sample data and on a failing server: every public call, in the order the
// pages make them.
import 'package:nexora/models/procurementManagement/terms_and_conditions_models.dart';
import 'package:nexora/providers/procurementManagementProviders/terms_and_conditions_details_provider.dart';
import 'package:nexora/providers/procurementManagementProviders/terms_and_conditions_list_provider.dart';
import 'package:nexora/repositories/procurementManagementRepositories/terms_and_conditions_repository.dart';

import '../../helpers/provider_world.dart';

const _draft = TermsDraft(
  title: 'Standard Terms',
  termsText: '<p>Net 30</p>',
  supplierIds: ['1'],
);

void main() {
  providerTest('Terms list answers every call', (w, backend) async {
    final p = TermsAndConditionsListProvider(
      w.read<TermsAndConditionsRepository>(),
    );
    await w.attempt(() => p.checkPermissions(w.context));
    await w.attempt(p.loadUtils);
    await w.attempt(p.loadCompanyOptions);
    await w.attempt(p.loadOptions);
    await w.attempt(() => p.selectCompany('c-1'));
    await w.attempt(
      () => p.setFilter(TermsAndConditionsListProvider.activeFilter, 'true'),
    );
    await w.attempt(() => p.search('payment'));
    await w.attempt(p.resetFilters);
    await w.attempt(p.fetch);
    await w.attempt(p.list.loadMore);
    await w.attempt(p.list.retryMore);
    await w.attempt(() => p.create(_draft));
    await w.attempt(() => p.delete('1'));
    await w.attempt(() => p.options.suppliers.search('Acme'));
    await w.attempt(p.options.suppliers.loadMore);
    p.canView;
    p.canCreate;
    p.canDelete;
    p.canViewHistory;
    p.canViewAllHistory;
    p.restoreNavigationState(p.captureNavigationState() ?? const {});
    p.dispose();
  });

  providerTest('Terms record answers every call', (w, backend) async {
    final p = TermsAndConditionsDetailsProvider(
      repository: w.read<TermsAndConditionsRepository>(),
      id: '1',
    );
    await w.attempt(() => p.checkPermissions(w.context));
    await w.attempt(p.load);
    await w.attempt(() => p.update(_draft));
    await w.attempt(p.delete);
    p.canView;
    p.canEdit;
    p.canDelete;
    p.canViewHistory;
    p.dispose();
  });
}
