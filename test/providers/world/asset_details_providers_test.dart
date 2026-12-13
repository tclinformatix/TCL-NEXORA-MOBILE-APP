// The asset record pages' providers, through the app's own repositories, on
// sample data and on a failing server: every public call the page makes.
import 'package:nexora/providers/assetManagementProviders/asset_assignment_details_provider.dart';
import 'package:nexora/providers/assetManagementProviders/asset_class_details_provider.dart';
import 'package:nexora/providers/assetManagementProviders/asset_details_provider.dart';
import 'package:nexora/providers/assetManagementProviders/asset_fuel_log_provider.dart';
import 'package:nexora/providers/assetManagementProviders/asset_log_providers.dart';
import 'package:nexora/providers/assetManagementProviders/asset_maintenance_plan_provider.dart';
import 'package:nexora/providers/assetManagementProviders/asset_meter_reading_provider.dart';
import 'package:nexora/providers/assetManagementProviders/asset_request_details_provider.dart';
import 'package:nexora/providers/assetManagementProviders/asset_return_details_provider.dart';
import 'package:nexora/providers/assetManagementProviders/asset_work_log_provider.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_assignment_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_fuel_log_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_maintenance_plan_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_meter_reading_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_request_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_return_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_setup_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_work_log_repository.dart';

import '../../helpers/provider_world.dart';

Future<void> _log<T>(ProviderWorld w, AssetLogDetailsProvider<T> p) async {
  await w.attempt(() => p.checkPermissions(w.context));
  await w.attempt(p.load);
  await w.attempt(() => p.update(const {}));
  await w.attempt(p.delete);
  p.dispose();
}

void main() {
  providerTest('asset record answers every call', (w, backend) async {
    final p = AssetDetailsProvider(
      repository: w.read<AssetRepository>(),
      id: '1',
    );
    await w.attempt(() => p.checkPermissions(w.context));
    await w.attempt(p.load);
    await w.attempt(() => p.update(const {}));
    await w.attempt(() => p.changeStatus('IDLE'));
    await w.attempt(p.delete);
    p.dispose();
  });

  for (final kind in AssetClassKind.values) {
    providerTest('asset ${kind.name} record answers every call', (
      w,
      backend,
    ) async {
      final p = AssetClassDetailsProvider(
        repository: w.read<AssetSetupRepository>(),
        kind: kind,
        id: '1',
        companyId: 'c-1',
      );
      await w.attempt(() => p.checkPermissions(w.context));
      await w.attempt(p.load);
      await w.attempt(p.loadSubCategories);
      await w.attempt(p.loadMoreSubCategories);
      await w.attempt(p.loadAssets);
      await w.attempt(p.loadMoreAssets);
      await w.attempt(() => p.update(const {}));
      await w.attempt(() => p.createSubCategory(const {}));
      await w.attempt(() => p.addRule('brand', 'REQUIRED'));
      await w.attempt(() => p.updateRule('1', 'OPTIONAL'));
      await w.attempt(() => p.deleteRule('1'));
      await w.attempt(p.delete);
      p.dispose();
    });
  }

  providerTest('assignment record answers every call', (w, backend) async {
    final p = AssetAssignmentDetailsProvider(
      repository: w.read<AssetAssignmentRepository>(),
      id: '1',
    );
    await w.attempt(() => p.checkPermissions(w.context));
    await w.attempt(p.load);
    await w.attempt(p.findCompany);
    await w.attempt(() => p.update(const {}));
    await w.attempt(p.remove);
    p.dispose();
  });

  for (final scope in AssetRequestScope.values) {
    providerTest('${scope.name} asset request answers every call', (
      w,
      backend,
    ) async {
      final p = AssetRequestDetailsProvider(
        repository: w.read<AssetRequestRepository>(),
        scope: scope,
        id: '1',
      );
      await w.attempt(() => p.checkPermissions(w.context));
      await w.attempt(p.load);
      await w.attempt(() => p.update(const {}));
      await w.attempt(p.submit);
      await w.attempt(p.resubmit);
      await w.attempt(() => p.assign(const {}));
      await w.attempt(p.removeAssignment);
      await w.attempt(p.delete);
      p.dispose();
    });
  }

  for (final scope in AssetReturnScope.values) {
    providerTest('${scope.name} return request answers every call', (
      w,
      backend,
    ) async {
      final p = AssetReturnDetailsProvider(
        repository: w.read<AssetReturnRepository>(),
        scope: scope,
        id: '1',
      );
      await w.attempt(() => p.checkPermissions(w.context));
      await w.attempt(p.load);
      await w.attempt(() => p.update(const {}));
      await w.attempt(p.delete);
      p.dispose();
    });
  }

  providerTest('meter reading record answers every call', (w, backend) async {
    await _log(
      w,
      AssetMeterReadingDetailsProvider(
        repository: w.read<AssetMeterReadingRepository>(),
        id: '1',
      ),
    );
  });

  providerTest('fuel log record answers every call', (w, backend) async {
    await _log(
      w,
      AssetFuelLogDetailsProvider(
        repository: w.read<AssetFuelLogRepository>(),
        id: '1',
      ),
    );
  });

  providerTest('work log record answers every call', (w, backend) async {
    await _log(
      w,
      AssetWorkLogDetailsProvider(
        repository: w.read<AssetWorkLogRepository>(),
        id: '1',
      ),
    );
  });

  providerTest('maintenance plan record answers every call', (
    w,
    backend,
  ) async {
    await _log(
      w,
      AssetMaintenancePlanDetailsProvider(
        repository: w.read<AssetMaintenancePlanRepository>(),
        id: '1',
      ),
    );
  });
}
