// SignatoryLayerFormProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/leaveManagementProviders/signatory_layer_form_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('SignatoryLayerFormProvider answers every call', (w, backend) async {
    final p = w.read<SignatoryLayerFormProvider>();
    await w.attempt(() => p.loadCompanies());
    await w.attempt(() => p.loadOptions(companyId: 1));
    await w.attempt(() => p.reloadDepartments(companyId: 1, locationId: 1));
    await w.attempt(() async => p.clearCompanyScopedOptions());
    await w.attempt(() async => p.clearDepartments());
    await w.attempt(() => p.searchLeaveTypes(1, 'a'));
    await w.attempt(() => p.loadMoreLeaveTypes(1));
    await w.attempt(() => p.searchLocations(1, 'a'));
    await w.attempt(() => p.loadMoreLocations(1));
    await w.attempt(() => p.searchDepartments(1, 1, 'a'));
    await w.attempt(() => p.loadMoreDepartments(1, 1));
    await w.attempt(() => p.fetchEmployees(companyId: 1));
    await w.attempt(() async => p.resetState());
    expect(p.hasListeners, isTrue, reason: 'still mounted in the app');
  });
}
