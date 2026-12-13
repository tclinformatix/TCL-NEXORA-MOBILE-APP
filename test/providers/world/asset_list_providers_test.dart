// The asset list pages' providers, through the app's own repositories, on
// sample data and on a failing server: every public call, in the order the
// page makes them.
import 'package:nexora/providers/assetManagementProviders/asset_assignment_list_provider.dart';
import 'package:nexora/providers/assetManagementProviders/asset_class_list_provider.dart';
import 'package:nexora/providers/assetManagementProviders/asset_fuel_log_provider.dart';
import 'package:nexora/providers/assetManagementProviders/asset_list_provider.dart';
import 'package:nexora/providers/assetManagementProviders/asset_maintenance_plan_provider.dart';
import 'package:nexora/providers/assetManagementProviders/asset_meter_reading_provider.dart';
import 'package:nexora/providers/assetManagementProviders/asset_paged_list_provider.dart';
import 'package:nexora/providers/assetManagementProviders/asset_request_list_provider.dart';
import 'package:nexora/providers/assetManagementProviders/asset_return_list_provider.dart';
import 'package:nexora/providers/assetManagementProviders/asset_signatory_provider.dart';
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

/// What every paged asset list answers.
Future<void> _paged<T>(ProviderWorld w, AssetPagedListProvider<T> p) async {
  await w.attempt(() => p.checkPermissions(w.context));
  await w.attempt(p.loadUtils);
  await w.attempt(p.loadCompanyOptions);
  await w.attempt(p.loadOptions);
  await w.attempt(() => p.selectCompany('c-1'));
  await w.attempt(() => p.setFilter('asset_id', '1'));
  await w.attempt(() => p.search('a'));
  await w.attempt(p.resetFilters);
  await w.attempt(p.fetch);
  await w.attempt(() => p.jumpToPage(2));
  await w.attempt(() => p.changePageSize(50));
  p.restoreNavigationState(p.captureNavigationState() ?? const {});
  p.dispose();
}

void main() {
  providerTest('asset list answers every call', (w, backend) async {
    final p = AssetListProvider(w.read<AssetRepository>());
    await w.attempt(() => p.checkPermissions(w.context));
    await w.attempt(p.loadUtils);
    await w.attempt(p.loadCompanyOptions);
    await w.attempt(() => p.selectCompany('c-1'));
    await w.attempt(() => p.setFilter('status', 'ACTIVE'));
    await w.attempt(() => p.search('a'));
    await w.attempt(p.resetFilters);
    await w.attempt(p.fetch);
    await w.attempt(() => p.jumpToPage(2));
    await w.attempt(() => p.changePageSize(50));
    await w.attempt(() => p.delete('1'));
    p.restoreNavigationState(p.captureNavigationState() ?? const {});
    p.dispose();
  });

  for (final kind in AssetClassKind.values) {
    providerTest('asset ${kind.name} list answers every call', (
      w,
      backend,
    ) async {
      final p = AssetClassListProvider(
        repository: w.read<AssetSetupRepository>(),
        kind: kind,
      );
      await w.attempt(() => p.checkPermissions(w.context));
      await w.attempt(p.loadUtils);
      await w.attempt(p.loadCompanyOptions);
      await w.attempt(() => p.selectCompany('c-1'));
      await w.attempt(() => p.selectCategory('1'));
      await w.attempt(() => p.searchCategories('a'));
      await w.attempt(p.loadMoreCategories);
      await w.attempt(() => p.search('a'));
      await w.attempt(p.resetFilters);
      await w.attempt(p.fetch);
      await w.attempt(() => p.jumpToPage(2));
      await w.attempt(() => p.changePageSize(50));
      await w.attempt(() => p.create(const {}));
      await w.attempt(() => p.update('1', const {}));
      await w.attempt(() => p.delete('1'));
      p.restoreNavigationState(p.captureNavigationState() ?? const {});
      p.dispose();
    });
  }

  providerTest('assignment list answers every call', (w, backend) async {
    final p = AssetAssignmentListProvider(
      w.read<AssetAssignmentRepository>(),
    );
    await w.attempt(() => p.remove('1'));
    await _paged(w, p);
  });

  for (final scope in AssetRequestScope.values) {
    providerTest('${scope.name} asset requests answer every call', (
      w,
      backend,
    ) async {
      final p = AssetRequestListProvider(
        w.read<AssetRequestRepository>(),
        scope,
      );
      await w.attempt(() => p.delete('1'));
      await _paged(w, p);
    });
  }

  for (final scope in AssetReturnScope.values) {
    providerTest('${scope.name} return requests answer every call', (
      w,
      backend,
    ) async {
      final p = AssetReturnListProvider(w.read<AssetReturnRepository>(), scope);
      await w.attempt(() => p.delete('1'));
      await _paged(w, p);
    });
  }

  providerTest('meter reading list answers every call', (w, backend) async {
    final p = AssetMeterReadingListProvider(
      w.read<AssetMeterReadingRepository>(),
    );
    await w.attempt(() => p.delete('1'));
    await _paged(w, p);
  });

  providerTest('fuel log list answers every call', (w, backend) async {
    final p = AssetFuelLogListProvider(w.read<AssetFuelLogRepository>());
    await w.attempt(() => p.delete('1'));
    await _paged(w, p);
  });

  providerTest('work log list answers every call', (w, backend) async {
    final p = AssetWorkLogListProvider(w.read<AssetWorkLogRepository>());
    await w.attempt(() => p.delete('1'));
    await _paged(w, p);
  });

  providerTest('maintenance plan list answers every call', (w, backend) async {
    final p = AssetMaintenancePlanListProvider(
      w.read<AssetMaintenancePlanRepository>(),
    );
    await w.attempt(() => p.delete('1'));
    await _paged(w, p);
  });

  providerTest('asset signatory answers every call', (w, backend) async {
    final p = AssetSignatoryProvider(w.read<AssetSetupRepository>());
    await w.attempt(() => p.checkPermissions(w.context));
    await w.attempt(p.loadUtils);
    await w.attempt(p.loadCompanyOptions);
    await w.attempt(() => p.selectCompany('c-1'));
    await w.attempt(() => p.selectCategory('1'));
    await w.attempt(() => p.selectSubCategory('1'));
    await w.attempt(() => p.searchCategories('a'));
    await w.attempt(p.loadMoreCategories);
    await w.attempt(() => p.searchSubCategories('a'));
    await w.attempt(p.loadMoreSubCategories);
    await w.attempt(() => p.searchEmployees('a'));
    await w.attempt(p.loadMoreEmployees);
    await w.attempt(p.fetchLevels);
    await w.attempt(() => p.createLevel('First', const ['e-1']));
    await w.attempt(() => p.updateLevel('1', 'First', const ['e-1']));
    await w.attempt(() => p.deleteLevel('1'));
    p.restoreNavigationState(p.captureNavigationState() ?? const {});
    p.dispose();
  });
}
