// The procurement accounting config page's provider, through the app's own
// repository, on sample data and on a failing server: every public call, in the
// order the page makes them.
import 'package:nexora/models/procurementManagement/procurement_accounting_config_models.dart';
import 'package:nexora/providers/procurementManagementProviders/procurement_accounting_config_provider.dart';
import 'package:nexora/repositories/procurementManagementRepositories/procurement_accounting_config_repository.dart';

import '../../helpers/provider_world.dart';

const _draft = AccountingConfigDraft(
  picks: {'default_ap_account': '1', 'grni_ap_account': '2'},
  tolerance: 5,
);

void main() {
  providerTest('Procurement accounting config answers every call', (
    w,
    backend,
  ) async {
    final p = ProcurementAccountingConfigProvider(
      w.read<ProcurementAccountingConfigRepository>(),
    );
    await w.attempt(() => p.checkPermissions(w.context));
    await w.attempt(p.loadUtils);
    await w.attempt(p.loadCompanyOptions);
    await w.attempt(p.loadConfig);
    await w.attempt(() => p.selectCompany('c-1'));
    await w.attempt(() => p.saveConfig(_draft));
    await w.attempt(() => p.options.newAccountPicker().load());
    await w.attempt(() => p.options.newJournalPicker().load());
    await w.attempt(() => p.options.newAccountPicker().search('Payable'));
    p.canView;
    p.canSave;
    p.canViewHistory;
    p.canViewAllHistory;
    p.noAccountingConfig;
    p.dispose();
  });
}
