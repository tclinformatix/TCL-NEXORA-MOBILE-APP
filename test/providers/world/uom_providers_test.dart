// The unit of measurement pages' providers, through the app's own repository,
// on sample data and on a failing server: every public call, in the order the
// pages make them. The export needs the device's download manager, so the
// widget tests cover the files.
import 'package:nexora/models/inventoryManagement/uom_models.dart';
import 'package:nexora/providers/inventoryManagementProviders/uom_details_provider.dart';
import 'package:nexora/providers/inventoryManagementProviders/uom_list_provider.dart';
import 'package:nexora/repositories/common/report_file_repository.dart';
import 'package:nexora/repositories/inventoryManagementRepositories/uom_repository.dart';

import '../../helpers/provider_world.dart';

const _draft = UomDraft(name: 'Litre', symbol: 'L');

void main() {
  providerTest('UOM list answers every call', (w, backend) async {
    final p = UomListProvider(
      w.read<UomRepository>(),
      reports: w.read<ReportFileRepository>(),
    );
    await w.attempt(() => p.checkPermissions(w.context));
    await w.attempt(p.loadUtils);
    await w.attempt(p.loadCompanyOptions);
    await w.attempt(p.loadOptions);
    await w.attempt(() => p.selectCompany('c-1'));
    await w.attempt(() => p.search('kilo'));
    await w.attempt(p.resetFilters);
    await w.attempt(p.fetch);
    await w.attempt(p.list.loadMore);
    await w.attempt(p.list.retryMore);
    await w.attempt(() => p.create(_draft));
    await w.attempt(() => p.delete('1'));
    p.canView;
    p.canCreate;
    p.canDelete;
    p.canViewHistory;
    p.canViewAllHistory;
    p.canExport;
    p.isExporting;
    p.bulkFormats;
    p.restoreNavigationState(p.captureNavigationState() ?? const {});
    p.dispose();
  });

  providerTest('UOM record answers every call', (w, backend) async {
    final p = UomDetailsProvider(repository: w.read<UomRepository>(), id: '1');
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
