import 'package:nexora/repositories/assetManagementRepositories/asset_assignment_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_fuel_log_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_maintenance_plan_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_meter_reading_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_request_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_return_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_setup_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_work_log_repository.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/repository_harness.dart';

const _erp = BackendSource.erp;

/// A request to the ERP: the answer defaults to an empty one, which every
/// asset model reads.
ApiCase<R> _case<R>(
  String name,
  Future<Object?> Function(R repo) call,
  String method,
  String path, {
  Map<String, Object?>? query,
  Object? body,
  Object? ok = const <String, dynamic>{},
}) => ApiCase<R>(
  name,
  call,
  method: method,
  path: path,
  query: query,
  body: body,
  backend: _erp,
  ok: ok,
);

const _history = {...historyOk};

void main() {
  group('AssetRepository', () {
    testRepository<AssetRepository>((api) => AssetRepository(apiService: api), [
      _case(
        'fetchAssets',
        (r) => r.fetchAssets(
          companyId: 'C1',
          filters: {'status': 'ACTIVE'},
          search: 'veh',
          page: 2,
        ),
        'GET',
        ApiEndpoints.assetFetch('C1'),
        query: {'status': 'ACTIVE', 'search': 'veh', 'page': 2},
      ),
      _case(
        'fetchAsset',
        (r) => r.fetchAsset('A1'),
        'GET',
        ApiEndpoints.assetFetchById('A1'),
      ),
      _case(
        'createAsset',
        (r) => r.createAsset({'name': 'Excavator'}),
        'POST',
        ApiEndpoints.assetCreate,
        body: {'name': 'Excavator'},
      ),
      _case(
        'updateAsset',
        (r) => r.updateAsset('A1', {'name': 'Excavator'}),
        'PUT',
        ApiEndpoints.assetUpdate('A1'),
      ),
      _case(
        'changeStatus',
        (r) => r.changeStatus('A1', 'IDLE'),
        'PATCH',
        ApiEndpoints.assetChangeStatus('A1'),
        body: {'status': 'IDLE'},
      ),
      _case(
        'deleteAsset',
        (r) => r.deleteAsset('A1'),
        'DELETE',
        ApiEndpoints.assetDelete('A1'),
      ),
      _case(
        'fetchStatic',
        (r) => r.fetchStatic(ApiEndpoints.assetUtils),
        'GET',
        ApiEndpoints.assetUtils,
        query: {'static': 'true'},
      ),
      _case(
        'fetchHistory',
        (r) => r.fetchHistory(ApiEndpoints.assetHistoryById('A1')),
        'GET',
        ApiEndpoints.assetHistoryById('A1'),
        ok: _history,
      ),
    ]);
  });

  group('AssetSetupRepository', () {
    testRepository<AssetSetupRepository>(
      (api) => AssetSetupRepository(apiService: api),
      [
        for (final kind in AssetClassKind.values) ...[
          _case(
            'fetchClasses ${kind.name}',
            (r) => r.fetchClasses(kind, companyId: 'C1', search: 'veh'),
            'GET',
            kind.isCategory
                ? ApiEndpoints.assetCategoryFetch
                : ApiEndpoints.assetSubCategoryFetch,
            query: {'company_id': 'C1', 'search': 'veh'},
          ),
          _case(
            'fetchClass ${kind.name}',
            (r) => r.fetchClass(kind, 'K1'),
            'GET',
            kind.isCategory
                ? ApiEndpoints.assetCategoryFetchById('K1')
                : ApiEndpoints.assetSubCategoryFetchById('K1'),
          ),
          _case(
            'createClass ${kind.name}',
            (r) => r.createClass(kind, {'name': 'Vehicles'}),
            'POST',
            kind.isCategory
                ? ApiEndpoints.assetCategoryCreate
                : ApiEndpoints.assetSubCategoryCreate,
            body: {'name': 'Vehicles'},
          ),
          _case(
            'updateClass ${kind.name}',
            (r) => r.updateClass(kind, 'K1', {'name': 'Vehicles'}),
            'PUT',
            kind.isCategory
                ? ApiEndpoints.assetCategoryUpdate('K1')
                : ApiEndpoints.assetSubCategoryUpdate('K1'),
          ),
          _case(
            'deleteClass ${kind.name}',
            (r) => r.deleteClass(kind, 'K1'),
            'DELETE',
            kind.isCategory
                ? ApiEndpoints.assetCategoryDelete('K1')
                : ApiEndpoints.assetSubCategoryDelete('K1'),
          ),
          _case(
            'fetchAssetsOf ${kind.name}',
            (r) => r.fetchAssetsOf(kind, 'K1', companyId: 'C1'),
            'GET',
            kind.isCategory
                ? ApiEndpoints.assetCategoryAssetFetch('K1')
                : ApiEndpoints.assetSubCategoryAssetFetch('K1'),
          ),
          _case(
            'createRule ${kind.name}',
            (r) => r.createRule(kind, 'K1', {'field_name': 'brand'}),
            'POST',
            kind.isCategory
                ? ApiEndpoints.setAssetCategoryFieldRequirement('K1')
                : ApiEndpoints.setAssetSubCategoryFieldRequirement('K1'),
          ),
          _case(
            'updateRule ${kind.name}',
            (r) => r.updateRule(kind, 'K1', 'F1', 'REQUIRED'),
            'PATCH',
            kind.isCategory
                ? ApiEndpoints.updateAssetCategoryFieldRequirement('K1', 'F1')
                : ApiEndpoints.updateAssetSubCategoryFieldRequirement(
                    'K1',
                    'F1',
                  ),
            body: {'requirement': 'REQUIRED'},
          ),
          _case(
            'deleteRule ${kind.name}',
            (r) => r.deleteRule(kind, 'K1', 'F1'),
            'DELETE',
            kind.isCategory
                ? ApiEndpoints.deleteAssetCategoryFieldRequirement('K1', 'F1')
                : ApiEndpoints.deleteAssetSubCategoryFieldRequirement(
                    'K1',
                    'F1',
                  ),
          ),
        ],
        _case(
          'fetchSubCategoriesOf',
          (r) => r.fetchSubCategoriesOf('K1', companyId: 'C1'),
          'GET',
          ApiEndpoints.assetCategorySubCategoryFetch('K1'),
        ),
        _case(
          'fetchApprovalLevels',
          (r) => r.fetchApprovalLevels(
            companyId: 'C1',
            categoryId: 'K1',
            subCategoryId: 'S1',
          ),
          'GET',
          ApiEndpoints.assetApprovalLevels,
          query: {'sub_category_id': 'S1'},
        ),
        _case(
          'createApprovalLevel',
          (r) => r.createApprovalLevel({'level': 1}),
          'POST',
          ApiEndpoints.assetApprovalLevelCreate,
        ),
        _case(
          'updateApprovalLevel',
          (r) => r.updateApprovalLevel('L1', {'level': 2}),
          'PATCH',
          ApiEndpoints.assetApprovalLevelUpdate('L1'),
        ),
        _case(
          'deleteApprovalLevel',
          (r) => r.deleteApprovalLevel('L1'),
          'DELETE',
          ApiEndpoints.assetApprovalLevelDelete('L1'),
        ),
      ],
    );
  });

  group('AssetRequestRepository', () {
    testRepository<AssetRequestRepository>(
      (api) => AssetRequestRepository(apiService: api),
      [
        for (final scope in AssetRequestScope.values) ...[
          _case(
            'fetchRequests ${scope.name}',
            (r) => r.fetchRequests(scope, companyId: 'C1'),
            'GET',
            ApiEndpoints.assetRequestList(scope.baseUrl),
            query: {'company_id': 'C1'},
          ),
          _case(
            'fetchRequest ${scope.name}',
            (r) => r.fetchRequest(scope, 'R1'),
            'GET',
            ApiEndpoints.assetRequestDetails(scope.baseUrl, 'R1'),
          ),
        ],
        _case(
          'createRequest',
          (r) => r.createRequest({'quantity': 1}),
          'POST',
          ApiEndpoints.assetRequestCreate,
        ),
        _case(
          'updateRequest',
          (r) => r.updateRequest('R1', {'quantity': 2}),
          'PATCH',
          ApiEndpoints.assetRequestUpdate('R1'),
        ),
        _case(
          'deleteRequest',
          (r) => r.deleteRequest('R1'),
          'DELETE',
          ApiEndpoints.assetRequestDelete('R1'),
        ),
        _case(
          'submitRequest',
          (r) => r.submitRequest('R1'),
          'POST',
          ApiEndpoints.assetRequestSubmit('R1'),
        ),
        _case(
          'resubmitRequest',
          (r) => r.resubmitRequest('R1'),
          'POST',
          ApiEndpoints.assetRequestResubmit('R1'),
        ),
        _case(
          'assignAsset',
          (r) => r.assignAsset('R1', {'asset': 'A1'}),
          'POST',
          ApiEndpoints.assetRequestAssign('R1'),
        ),
        _case(
          'removeAssignment',
          (r) => r.removeAssignment('G1'),
          'POST',
          ApiEndpoints.assetRequestRemoveAssignment('G1'),
        ),
      ],
    );
  });

  group('AssetAssignmentRepository', () {
    testRepository<AssetAssignmentRepository>(
      (api) => AssetAssignmentRepository(apiService: api),
      [
        _case(
          'fetchAssignments',
          (r) => r.fetchAssignments(companyId: 'C1'),
          'GET',
          ApiEndpoints.assetAssignmentList,
          query: {'company_id': 'C1'},
        ),
        _case(
          'fetchAssignment',
          (r) => r.fetchAssignment('G1'),
          'GET',
          ApiEndpoints.assetAssignmentDetails('G1'),
        ),
        _case(
          'createAssignment',
          (r) => r.createAssignment({'asset': 'A1'}),
          'POST',
          ApiEndpoints.assetAssignmentCreate,
        ),
        _case(
          'updateAssignment',
          (r) => r.updateAssignment('G1', {'note': 'x'}),
          'PATCH',
          ApiEndpoints.assetAssignmentUpdate('G1'),
        ),
        _case(
          'removeAssignment',
          (r) => r.removeAssignment('G1'),
          'PATCH',
          ApiEndpoints.assetAssignmentRemove('G1'),
        ),
        _case(
          'fetchAssetCompany',
          (r) => r.fetchAssetCompany('A1'),
          'GET',
          ApiEndpoints.assetFetchById('A1'),
          ok: {'company': 'C1'},
        ),
      ],
    );
  });

  group('AssetReturnRepository', () {
    testRepository<AssetReturnRepository>(
      (api) => AssetReturnRepository(apiService: api),
      [
        for (final scope in AssetReturnScope.values) ...[
          _case(
            'fetchReturns ${scope.name}',
            (r) => r.fetchReturns(scope, companyId: 'C1'),
            'GET',
            ApiEndpoints.assetReturnList(scope.baseUrl),
            query: {'company_id': 'C1'},
          ),
          _case(
            'fetchReturn ${scope.name}',
            (r) => r.fetchReturn(scope, 'R1'),
            'GET',
            ApiEndpoints.assetReturnDetails(scope.baseUrl, 'R1'),
          ),
        ],
        _case(
          'createReturn',
          (r) => r.createReturn({'asset': 'A1'}),
          'POST',
          ApiEndpoints.assetReturnCreate,
        ),
        _case(
          'updateReturn',
          (r) => r.updateReturn('R1', {'note': 'x'}),
          'PATCH',
          ApiEndpoints.assetReturnUpdate('R1'),
        ),
        _case(
          'deleteReturn',
          (r) => r.deleteReturn('R1'),
          'DELETE',
          ApiEndpoints.assetReturnDelete('R1'),
        ),
      ],
    );
  });

  group('AssetMeterReadingRepository', () {
    testRepository<AssetMeterReadingRepository>(
      (api) => AssetMeterReadingRepository(apiService: api),
      [
        _case(
          'fetchMeterReadings',
          (r) => r.fetchMeterReadings(companyId: 'C1'),
          'GET',
          ApiEndpoints.assetMeterReadingFetch,
          query: {'company_id': 'C1'},
        ),
        _case(
          'fetchMeterReading',
          (r) => r.fetchMeterReading('M1'),
          'GET',
          ApiEndpoints.assetMeterReadingFetchById('M1'),
        ),
        _case(
          'createMeterReading',
          (r) => r.createMeterReading({'reading_value': 1}),
          'POST',
          ApiEndpoints.assetMeterReadingCreate,
        ),
        _case(
          'updateMeterReading',
          (r) => r.updateMeterReading('M1', {'reading_value': 2}),
          'PATCH',
          ApiEndpoints.assetMeterReadingUpdate('M1'),
        ),
        _case(
          'deleteMeterReading',
          (r) => r.deleteMeterReading('M1'),
          'DELETE',
          ApiEndpoints.assetMeterReadingDelete('M1'),
        ),
      ],
    );
  });

  group('AssetMaintenancePlanRepository', () {
    testRepository<AssetMaintenancePlanRepository>(
      (api) => AssetMaintenancePlanRepository(apiService: api),
      [
        _case(
          'fetchMaintenancePlans',
          (r) => r.fetchMaintenancePlans(companyId: 'C1'),
          'GET',
          ApiEndpoints.assetMaintenancePlanFetch,
          query: {'company_id': 'C1'},
        ),
        _case(
          'fetchMaintenancePlan',
          (r) => r.fetchMaintenancePlan('P1'),
          'GET',
          ApiEndpoints.assetMaintenancePlanFetchById('P1'),
        ),
        _case(
          'createMaintenancePlan',
          (r) => r.createMaintenancePlan({'name': 'Oil change'}),
          'POST',
          ApiEndpoints.assetMaintenancePlanCreate,
        ),
        _case(
          'updateMaintenancePlan',
          (r) => r.updateMaintenancePlan('P1', {'name': 'Oil change'}),
          'PATCH',
          ApiEndpoints.assetMaintenancePlanUpdate('P1'),
        ),
        _case(
          'deleteMaintenancePlan',
          (r) => r.deleteMaintenancePlan('P1'),
          'DELETE',
          ApiEndpoints.assetMaintenancePlanDelete('P1'),
        ),
      ],
    );
  });

  group('AssetFuelLogRepository', () {
    testRepository<AssetFuelLogRepository>(
      (api) => AssetFuelLogRepository(apiService: api),
      [
        _case(
          'fetchFuelLogs',
          (r) => r.fetchFuelLogs(companyId: 'C1'),
          'GET',
          ApiEndpoints.assetFuelLogFetch,
          query: {'company_id': 'C1'},
        ),
        _case(
          'fetchFuelLog',
          (r) => r.fetchFuelLog('F1'),
          'GET',
          ApiEndpoints.assetFuelLogFetchById('F1'),
        ),
        _case(
          'createFuelLog',
          (r) => r.createFuelLog({'quantity': 1}),
          'POST',
          ApiEndpoints.assetFuelLogCreate,
        ),
        _case(
          'updateFuelLog',
          (r) => r.updateFuelLog('F1', {'quantity': 2}),
          'PATCH',
          ApiEndpoints.assetFuelLogUpdate('F1'),
        ),
        _case(
          'deleteFuelLog',
          (r) => r.deleteFuelLog('F1'),
          'DELETE',
          ApiEndpoints.assetFuelLogDelete('F1'),
        ),
      ],
    );
  });

  group('AssetWorkLogRepository', () {
    testRepository<AssetWorkLogRepository>(
      (api) => AssetWorkLogRepository(apiService: api),
      [
        _case(
          'fetchWorkLogs',
          (r) => r.fetchWorkLogs(companyId: 'C1'),
          'GET',
          ApiEndpoints.assetWorkLogFetch,
          query: {'company_id': 'C1'},
        ),
        _case(
          'fetchWorkLog',
          (r) => r.fetchWorkLog('W1'),
          'GET',
          ApiEndpoints.assetWorkLogFetchById('W1'),
        ),
        _case(
          'createWorkLog',
          (r) => r.createWorkLog({'total_hours': 4}),
          'POST',
          ApiEndpoints.assetWorkLogCreate,
        ),
        _case(
          'updateWorkLog',
          (r) => r.updateWorkLog('W1', {'total_hours': 5}),
          'PATCH',
          ApiEndpoints.assetWorkLogUpdate('W1'),
        ),
        _case(
          'deleteWorkLog',
          (r) => r.deleteWorkLog('W1'),
          'DELETE',
          ApiEndpoints.assetWorkLogDelete('W1'),
        ),
        _case(
          'fetchReadings',
          (r) => r.fetchReadings(companyId: 'C1', assetId: 'A1'),
          'GET',
          ApiEndpoints.assetWorkLogUtils,
          query: {'asset_id': 'A1'},
        ),
      ],
    );
  });
}
