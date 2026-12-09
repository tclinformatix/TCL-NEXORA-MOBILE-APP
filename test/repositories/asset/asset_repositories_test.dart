import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_category_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_fuel_log_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_maintenance_plan_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_meter_reading_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_subcategory_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_work_log_repository.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/utils/api_endpoints.dart';

import '../../helpers/asset_fixtures.dart';
import '../../helpers/repository_harness.dart';

const _erp = BackendSource.erp;

void main() {
  group('AssetCategoryRepository', () {
    testRepository<AssetCategoryRepository>(
      (api) => AssetCategoryRepository(apiService: api),
      [
        ApiCase(
          'fetchAssetCategoryList',
          (r) => r.fetchAssetCategoryList(companyUuid: 'C1', search: 'veh'),
          method: 'GET',
          path: ApiEndpoints.assetCategoryFetch,
          backend: _erp,
          ok: assetCategoryListFetchResponse,
        ),
        ApiCase(
          'fetchAssetCategoryById',
          (r) => r.fetchAssetCategoryById('K1'),
          method: 'GET',
          path: ApiEndpoints.assetCategoryFetchById('K1'),
          backend: _erp,
          ok: assetCategoryDetail,
        ),
        ApiCase(
          'createAssetCategory',
          (r) => r.createAssetCategory({'name': 'Vehicles'}),
          method: 'POST',
          path: ApiEndpoints.assetCategoryCreate,
          backend: _erp,
          body: {'name': 'Vehicles'},
          ok: assetCategoryDetail,
        ),
        ApiCase(
          'updateAssetCategory',
          (r) => r.updateAssetCategory('K1', {'name': 'Vehicles'}),
          method: 'PUT',
          path: ApiEndpoints.assetCategoryUpdate('K1'),
          backend: _erp,
          ok: assetCategoryDetail,
        ),
        ApiCase(
          'deleteAssetCategory',
          (r) => r.deleteAssetCategory('K1'),
          method: 'DELETE',
          path: ApiEndpoints.assetCategoryDelete('K1'),
          backend: _erp,
        ),
        ApiCase(
          'setAssetFieldRequirement',
          (r) => r.setAssetFieldRequirement('K1', {'field': 'plate'}),
          method: 'POST',
          path: ApiEndpoints.setAssetCategoryFieldRequirement('K1'),
          backend: _erp,
          ok: assetCategoryFieldRequirement,
        ),
        ApiCase(
          'updateAssetFieldRequirement',
          (r) => r.updateAssetFieldRequirement('K1', 'F1', {'required': true}),
          method: 'PATCH',
          path: ApiEndpoints.updateAssetCategoryFieldRequirement('K1', 'F1'),
          backend: _erp,
          ok: assetCategoryFieldRequirement,
        ),
        ApiCase(
          'deleteAssetFieldRequirement',
          (r) => r.deleteAssetFieldRequirement('K1', 'F1'),
          method: 'DELETE',
          path: ApiEndpoints.deleteAssetCategoryFieldRequirement('K1', 'F1'),
          backend: _erp,
        ),
        ApiCase(
          'fetchAssetCategoryUtils',
          (r) => r.fetchAssetCategoryUtils('C1'),
          method: 'GET',
          path: ApiEndpoints.assetCategoryUtils,
          backend: _erp,
          ok: assetCategoryUtilsResponse,
        ),
        ApiCase(
          'fetchAssetCategoryHistoryById',
          (r) => r.fetchAssetCategoryHistoryById('K1'),
          method: 'GET',
          path: ApiEndpoints.assetCategoryHistoryById('K1'),
          backend: _erp,
          ok: {...historyOk, ...assetCategoryHistoryByIdData},
        ),
        ApiCase(
          'fetchAssetCategoryFieldRequirementHistoryById',
          (r) => r.fetchAssetCategoryFieldRequirementHistoryById('K1', 'F1'),
          method: 'GET',
          path: ApiEndpoints.assetCategoryFieldRequirementHistory('K1', 'F1'),
          backend: _erp,
          ok: {...historyOk, ...assetCategoryFieldRequirementHistoryData},
        ),
        ApiCase(
          'fetchAssetSubCategoryList',
          (r) =>
              r.fetchAssetSubCategoryList(categoryId: 'K1', companyUuid: 'C1'),
          method: 'GET',
          path: ApiEndpoints.assetCategorySubCategoryFetch('K1'),
          backend: _erp,
          ok: assetSubCategoryListFetchResponse,
        ),
        ApiCase(
          'fetchAssetList',
          (r) => r.fetchAssetList(
            companyUuid: 'C1',
            categoryId: 'K1',
            status: 'ACTIVE',
          ),
          method: 'GET',
          path: ApiEndpoints.assetCategoryAssetFetch('K1'),
          backend: _erp,
          ok: assetListFetchResponse,
        ),
      ],
    );
  });

  group('AssetRepository', () {
    testRepository<AssetRepository>((api) => AssetRepository(apiService: api), [
      ApiCase(
        'fetchAssetList',
        (r) => r.fetchAssetList(companyId: 'C1', status: 'ACTIVE'),
        method: 'GET',
        path: ApiEndpoints.assetFetch('C1'),
        backend: _erp,
        ok: assetListFetchResponse,
      ),
      ApiCase(
        'createAsset',
        (r) => r.createAsset({'name': 'Excavator'}),
        method: 'POST',
        path: ApiEndpoints.assetCreate,
        backend: _erp,
        body: {'name': 'Excavator'},
        ok: assetDetailModel,
      ),
      ApiCase(
        'deleteAsset',
        (r) => r.deleteAsset('A1'),
        method: 'DELETE',
        path: ApiEndpoints.assetDelete('A1'),
        backend: _erp,
      ),
      ApiCase(
        'fetchAssetUtils',
        (r) => r.fetchAssetUtils(companyId: 'C1', categoryId: 'K1'),
        method: 'GET',
        path: ApiEndpoints.assetUtils,
        backend: _erp,
        ok: assetUtilsResponse,
      ),
      ApiCase(
        'fetchAssetById',
        (r) => r.fetchAssetById('A1'),
        method: 'GET',
        path: ApiEndpoints.assetFetchById('A1'),
        backend: _erp,
        ok: assetDetailModel,
      ),
      ApiCase(
        'updateAsset',
        (r) => r.updateAsset('A1', {'name': 'Excavator'}),
        method: 'PUT',
        path: ApiEndpoints.assetUpdate('A1'),
        backend: _erp,
        ok: assetDetailModel,
      ),
      ApiCase(
        'changeAssetStatus',
        (r) => r.changeAssetStatus('A1', {'status': 'IDLE'}),
        method: 'POST',
        path: ApiEndpoints.assetChangeStatus('A1'),
        backend: _erp,
        body: {'status': 'IDLE'},
      ),
      ApiCase(
        'fetchAssetHistoryById',
        (r) => r.fetchAssetHistoryById('A1'),
        method: 'GET',
        path: ApiEndpoints.assetHistoryById('A1'),
        backend: _erp,
        ok: {...historyOk, ...assetHistoryByIdData},
      ),
    ]);
  });

  group('AssetSubCategoryRepository', () {
    testRepository<AssetSubCategoryRepository>(
      (api) => AssetSubCategoryRepository(apiService: api),
      [
        ApiCase(
          'fetchAssetSubCategoryList',
          (r) =>
              r.fetchAssetSubCategoryList(companyUuid: 'C1', categoryId: 'K1'),
          method: 'GET',
          path: ApiEndpoints.assetSubCategoryFetch,
          backend: _erp,
          ok: assetSubCategoryListFetchResponse,
        ),
        ApiCase(
          'fetchAssetSubCategoryById',
          (r) => r.fetchAssetSubCategoryById('S1'),
          method: 'GET',
          path: ApiEndpoints.assetSubCategoryFetchById('S1'),
          backend: _erp,
          ok: assetSubCategoryDetailModel,
        ),
        ApiCase(
          'createAssetSubCategory',
          (r) => r.createAssetSubCategory({'name': 'Trucks'}),
          method: 'POST',
          path: ApiEndpoints.assetSubCategoryCreate,
          backend: _erp,
          body: {'name': 'Trucks'},
          ok: assetSubCategoryDetailModel,
        ),
        ApiCase(
          'updateAssetSubCategory',
          (r) => r.updateAssetSubCategory('S1', {'name': 'Trucks'}),
          method: 'PUT',
          path: ApiEndpoints.assetSubCategoryUpdate('S1'),
          backend: _erp,
          ok: assetSubCategoryDetailModel,
        ),
        ApiCase(
          'deleteAssetSubCategory',
          (r) => r.deleteAssetSubCategory('S1'),
          method: 'DELETE',
          path: ApiEndpoints.assetSubCategoryDelete('S1'),
          backend: _erp,
        ),
        ApiCase(
          'setAssetSubCategoryFieldRequirement',
          (r) => r.setAssetSubCategoryFieldRequirement('S1', {'field': 'vin'}),
          method: 'POST',
          path: ApiEndpoints.setAssetSubCategoryFieldRequirement('S1'),
          backend: _erp,
          ok: assetSubCategoryFieldRequirement,
        ),
        ApiCase(
          'updateAssetSubCategoryFieldRequirement',
          (r) => r.updateAssetSubCategoryFieldRequirement('S1', 'F1', {
            'required': true,
          }),
          method: 'PATCH',
          path: ApiEndpoints.updateAssetSubCategoryFieldRequirement('S1', 'F1'),
          backend: _erp,
          ok: assetSubCategoryFieldRequirement,
        ),
        ApiCase(
          'deleteAssetFieldRequirement',
          (r) => r.deleteAssetFieldRequirement('S1', 'F1'),
          method: 'DELETE',
          path: ApiEndpoints.deleteAssetSubCategoryFieldRequirement('S1', 'F1'),
          backend: _erp,
        ),
        ApiCase(
          'fetchAssetSubCategoryUtils',
          (r) => r.fetchAssetSubCategoryUtils('C1'),
          method: 'GET',
          path: ApiEndpoints.assetSubCategoryUtils,
          backend: _erp,
          ok: assetSubcategoryUtilsResponse,
        ),
        ApiCase(
          'fetchAssetSubCategoryHistoryById',
          (r) => r.fetchAssetSubCategoryHistoryById('S1'),
          method: 'GET',
          path: ApiEndpoints.assetSubCategoryHistoryById('S1'),
          backend: _erp,
          ok: {...historyOk, ...assetSubCategoryHistoryByIdData},
        ),
        ApiCase(
          'fetchAssetSubCategoryFieldRequirementHistoryById',
          (r) => r.fetchAssetSubCategoryFieldRequirementHistoryById('F1'),
          method: 'GET',
          path: ApiEndpoints.assetSubCategoryFieldRequirementHistory('F1'),
          backend: _erp,
          ok: {...historyOk, ...assetCategoryFieldRequirementHistoryData},
        ),
        ApiCase(
          'fetchAssetsBySubCategory',
          (r) => r.fetchAssetsBySubCategory(
            companyUuid: 'C1',
            subCategoryId: 'S1',
          ),
          method: 'GET',
          path: ApiEndpoints.assetSubCategoryAssetFetch('S1'),
          backend: _erp,
          ok: assetListFetchResponse,
        ),
      ],
    );
  });

  // Fuel logs, maintenance plans, meter readings and work logs are one shape.
  void logRegister<R>(
    String name,
    R Function(ApiService) create, {
    required Future<Object?> Function(R) utils,
    required Future<Object?> Function(R) list,
    required Future<Object?> Function(R, String) byId,
    required Future<Object?> Function(R, Map<String, dynamic>) createOne,
    required Future<Object?> Function(R, String, Map<String, dynamic>) update,
    required Future<Object?> Function(R, String) delete,
    required Future<Object?> Function(R, String) history,
    required String utilsPath,
    required String listPath,
    required String Function(String) byIdPath,
    required String createPath,
    required String Function(String) updatePath,
    required String Function(String) deletePath,
    required String Function(String) historyPath,
    required Map<String, dynamic> utilsOk,
    required Map<String, dynamic> listOk,
    required Map<String, dynamic> detailOk,
    required Map<String, dynamic> historyData,
  }) {
    group(name, () {
      testRepository<R>(create, [
        ApiCase(
          'fetchUtils',
          utils,
          method: 'GET',
          path: utilsPath,
          backend: _erp,
          ok: utilsOk,
        ),
        ApiCase(
          'fetchList',
          list,
          method: 'GET',
          path: listPath,
          backend: _erp,
          ok: listOk,
        ),
        ApiCase(
          'fetchById',
          (r) => byId(r, 'L1'),
          method: 'GET',
          path: byIdPath('L1'),
          backend: _erp,
          ok: detailOk,
        ),
        ApiCase(
          'create',
          (r) => createOne(r, {'asset': 1}),
          method: 'POST',
          path: createPath,
          backend: _erp,
          body: {'asset': 1},
          ok: detailOk,
        ),
        ApiCase(
          'update',
          (r) => update(r, 'L1', {'asset': 1}),
          method: 'PATCH',
          path: updatePath('L1'),
          backend: _erp,
          ok: detailOk,
        ),
        ApiCase(
          'delete',
          (r) => delete(r, 'L1'),
          method: 'DELETE',
          path: deletePath('L1'),
          backend: _erp,
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => history(r, 'L1'),
          method: 'GET',
          path: historyPath('L1'),
          backend: _erp,
          ok: {...historyOk, ...historyData},
        ),
      ]);
    });
  }

  logRegister<AssetFuelLogRepository>(
    'AssetFuelLogRepository',
    (api) => AssetFuelLogRepository(apiService: api),
    utils: (r) => r.fetchUtils(companyId: 'C1'),
    list: (r) => r.fetchList(companyId: 'C1', fuelType: 'DIESEL'),
    byId: (r, id) => r.fetchById(id),
    createOne: (r, d) => r.create(d),
    update: (r, id, d) => r.update(id, d),
    delete: (r, id) => r.delete(id),
    history: (r, id) => r.fetchHistoryById(id),
    utilsPath: ApiEndpoints.assetFuelLogUtils,
    listPath: ApiEndpoints.assetFuelLogFetch,
    byIdPath: ApiEndpoints.assetFuelLogFetchById,
    createPath: ApiEndpoints.assetFuelLogCreate,
    updatePath: ApiEndpoints.assetFuelLogUpdate,
    deletePath: ApiEndpoints.assetFuelLogDelete,
    historyPath: ApiEndpoints.assetFuelLogHistoryById,
    utilsOk: assetFuelLogUtils,
    listOk: assetFuelLogListResponse,
    detailOk: assetFuelLogDetail,
    historyData: assetFuelLogHistoryData,
  );
  logRegister<AssetMaintenancePlanRepository>(
    'AssetMaintenancePlanRepository',
    (api) => AssetMaintenancePlanRepository(apiService: api),
    utils: (r) => r.fetchUtils(companyId: 'C1'),
    list: (r) => r.fetchList(companyId: 'C1', active: true),
    byId: (r, id) => r.fetchById(id),
    createOne: (r, d) => r.create(d),
    update: (r, id, d) => r.update(id, d),
    delete: (r, id) => r.delete(id),
    history: (r, id) => r.fetchHistoryById(id),
    utilsPath: ApiEndpoints.assetMaintenancePlanUtils,
    listPath: ApiEndpoints.assetMaintenancePlanFetch,
    byIdPath: ApiEndpoints.assetMaintenancePlanFetchById,
    createPath: ApiEndpoints.assetMaintenancePlanCreate,
    updatePath: ApiEndpoints.assetMaintenancePlanUpdate,
    deletePath: ApiEndpoints.assetMaintenancePlanDelete,
    historyPath: ApiEndpoints.assetMaintenancePlanHistoryById,
    utilsOk: assetMaintenancePlanUtils,
    listOk: assetMaintenancePlanListResponse,
    detailOk: assetMaintenancePlanDetail,
    historyData: assetMaintenancePlanHistoryData,
  );
  logRegister<AssetMeterReadingRepository>(
    'AssetMeterReadingRepository',
    (api) => AssetMeterReadingRepository(apiService: api),
    utils: (r) => r.fetchUtils(companyId: 'C1'),
    list: (r) => r.fetchList(companyId: 'C1', meterType: 'HOURS'),
    byId: (r, id) => r.fetchById(id),
    createOne: (r, d) => r.create(d),
    update: (r, id, d) => r.update(id, d),
    delete: (r, id) => r.delete(id),
    history: (r, id) => r.fetchHistoryById(id),
    utilsPath: ApiEndpoints.assetMeterReadingUtils,
    listPath: ApiEndpoints.assetMeterReadingFetch,
    byIdPath: ApiEndpoints.assetMeterReadingFetchById,
    createPath: ApiEndpoints.assetMeterReadingCreate,
    updatePath: ApiEndpoints.assetMeterReadingUpdate,
    deletePath: ApiEndpoints.assetMeterReadingDelete,
    historyPath: ApiEndpoints.assetMeterReadingHistoryById,
    utilsOk: assetMeterReadingUtils,
    listOk: assetMeterReadingListResponse,
    detailOk: assetMeterReadingDetail,
    historyData: assetMeterReadingHistoryData,
  );
  logRegister<AssetWorkLogRepository>(
    'AssetWorkLogRepository',
    (api) => AssetWorkLogRepository(apiService: api),
    utils: (r) => r.fetchUtils(companyId: 'C1', assetId: 1),
    list: (r) => r.fetchList(companyId: 'C1', operatorId: 'E1'),
    byId: (r, id) => r.fetchById(id),
    createOne: (r, d) => r.create(d),
    update: (r, id, d) => r.update(id, d),
    delete: (r, id) => r.delete(id),
    history: (r, id) => r.fetchHistoryById(id),
    utilsPath: ApiEndpoints.assetWorkLogUtils,
    listPath: ApiEndpoints.assetWorkLogFetch,
    byIdPath: ApiEndpoints.assetWorkLogFetchById,
    createPath: ApiEndpoints.assetWorkLogCreate,
    updatePath: ApiEndpoints.assetWorkLogUpdate,
    deletePath: ApiEndpoints.assetWorkLogDelete,
    historyPath: ApiEndpoints.assetWorkLogHistoryById,
    utilsOk: assetWorkLogUtils,
    listOk: assetWorkLogListResponse,
    detailOk: assetWorkLogDetail,
    historyData: assetWorkLogHistoryData,
  );
}
