// The unit conversion pages' providers, through the app's own repository, on
// sample data and on a failing server: every public call, in the order the
// pages make them.
import 'package:nexora/models/inventoryManagement/uom_conversion_models.dart';
import 'package:nexora/providers/inventoryManagementProviders/uom_conversion_details_provider.dart';
import 'package:nexora/providers/inventoryManagementProviders/uom_conversion_list_provider.dart';
import 'package:nexora/providers/inventoryManagementProviders/uom_conversion_options.dart';
import 'package:nexora/repositories/inventoryManagementRepositories/uom_conversion_repository.dart';

import '../../helpers/provider_world.dart';

const _draft = UomConversionDraft(type: UomConversionType.factor, factor: 2);

void main() {
  providerTest('UOM conversion list answers every call', (w, backend) async {
    final p = UomConversionListProvider(w.read<UomConversionRepository>());
    await w.attempt(() => p.checkPermissions(w.context));
    await w.attempt(p.loadUtils);
    await w.attempt(p.loadCompanyOptions);
    await w.attempt(p.loadOptions);
    await w.attempt(() => p.selectCompany('c-1'));
    await w.attempt(
      () => p.setFilter(UomConversionListProvider.fromFilter, 'a'),
    );
    await w.attempt(() => p.setFilter(UomConversionListProvider.toFilter, 'b'));
    await w.attempt(p.resetFilters);
    await w.attempt(p.fetch);
    await w.attempt(p.list.loadMore);
    await w.attempt(p.list.retryMore);
    await w.attempt(() => p.create(fromId: 'a', toId: 'b', draft: _draft));
    await w.attempt(() => p.delete('1'));
    p.canView;
    p.canCreate;
    p.canDelete;
    p.canViewHistory;
    p.canViewAllHistory;
    p.conversionChoices;
    p.restoreNavigationState(p.captureNavigationState() ?? const {});
    p.dispose();
  });

  providerTest('UOM conversion pickers answer every call', (w, backend) async {
    final options = UomConversionOptions(
      w.read<UomConversionRepository>(),
      companyId: 'c-1',
    );
    await w.attempt(options.load);
    await w.attempt(() => options.from.search('kilo'));
    await w.attempt(options.from.loadMore);
    await w.attempt(() => options.to.search('gram'));
    await w.attempt(options.to.loadMore);
    options.dispose();
  });

  providerTest('UOM conversion record answers every call', (w, backend) async {
    final p = UomConversionDetailsProvider(
      repository: w.read<UomConversionRepository>(),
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
    p.choices;
    p.dispose();
  });
}
