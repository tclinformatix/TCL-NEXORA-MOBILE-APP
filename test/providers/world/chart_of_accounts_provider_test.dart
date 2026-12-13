// ChartOfAccountsProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:nexora/providers/accounting/chart_of_accounts_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('ChartOfAccountsProvider answers every call', (
    w,
    backend,
  ) async {
    final p = w.read<ChartOfAccountsProvider>();
    await w.attempt(
      () => p.checkPermissions(context: w.context, forceRefresh: true),
    );
    await w.attempt(() => p.load(force: true));
    if (p.roots.motherCoa.isNotEmpty) {
      await w.attempt(() => p.toggle(p.roots.motherCoa.first));
    }
    await w.attempt(() => p.search('cash'));
    await w.attempt(() => p.search(''));
    await w.attempt(() => p.selectCompany('c-2'));
  });
}
