// The asset lists as the user scrolls them: the search stays on for later pages
// and refreshes, and a save keeps the rows on screen.
import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/assetManagement/asset_category_models.dart';
import 'package:nexora/models/assetManagement/asset_fuel_log_models.dart';
import 'package:nexora/models/assetManagement/asset_models.dart';
import 'package:nexora/models/assetManagement/asset_subcategory_models.dart';
import 'package:nexora/providers/assetManagementProviders/asset_category_details_provider.dart';
import 'package:nexora/providers/assetManagementProviders/asset_details_provider.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_category_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_fuel_log_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_maintenance_plan_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_meter_reading_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_work_log_repository.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:toastification/toastification.dart';

import '../helpers/asset_fixtures.dart';

/// The providers say how a save went in a toast, which needs this above it.
const _toasts = ToastificationWrapper(child: MaterialApp(home: SizedBox()));

typedef _Call = ({String list, int page, int pageSize, String? search});

/// [total] rows cut into pages, as the server does it.
Map<String, dynamic> _page(
  Map<String, dynamic> body,
  Map<String, dynamic> row,
  int page,
  int pageSize, {
  int total = 75,
}) => {
  ...body,
  'count': total,
  'total_pages': (total / pageSize).ceil(),
  'current_page': page,
  'results': [
    for (var i = (page - 1) * pageSize; i < page * pageSize && i < total; i++)
      {...row, 'id': i + 1},
  ],
};

class _FuelLogs extends Fake implements AssetFuelLogRepository {
  final calls = <_Call>[];
  Object? createError;

  @override
  Future<AssetFuelLogUtils> fetchUtils({String? companyId}) async =>
      AssetFuelLogUtils.fromJson(assetFuelLogUtils);

  @override
  Future<AssetFuelLogListResponse> fetchList({
    String? companyId,
    int? assetId,
    String? fuelType,
    String? dateFrom,
    String? dateTo,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) async {
    calls.add((list: 'fuel', page: page!, pageSize: pageSize, search: search));
    return AssetFuelLogListResponse.fromJson(
      _page(assetFuelLogListResponse, assetFuelLogListItem, page, pageSize),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #create) {
      final error = createError;
      return error == null
          ? Future.value(AssetFuelLogDetail.fromJson(assetFuelLogDetail))
          : Future<AssetFuelLogDetail>.error(error);
    }
    return super.noSuchMethod(invocation);
  }
}

class _Categories extends Fake implements AssetCategoryRepository {
  final calls = <_Call>[];

  @override
  Future<AssetCategoryDetail> fetchAssetCategoryById(String pk) async =>
      AssetCategoryDetail.fromJson(const {
        ...assetCategoryDetail,
        'id': 1,
        'company_id': 'c-1',
        'company_uuid': 'c-1',
      });

  @override
  Future<AssetSubCategoryListFetchResponse> fetchAssetSubCategoryList({
    required String categoryId,
    required String companyUuid,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) async {
    calls.add((list: 'sub', page: page!, pageSize: pageSize, search: search));
    return AssetSubCategoryListFetchResponse.fromJson(
      _page(
        assetSubCategoryListFetchResponse,
        assetSubCategoryListItem,
        page,
        pageSize,
      ),
    );
  }

  @override
  Future<AssetListFetchResponse> fetchAssetList({
    required String companyUuid,
    required String categoryId,
    String? status,
    String? subCategoryId,
    String? currentLocationId,
    String? projectCode,
    String? custodianEmployeeId,
    String? purchaseStartDate,
    String? purchaseEndDate,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) async {
    calls.add((list: 'asset', page: page!, pageSize: pageSize, search: search));
    return AssetListFetchResponse.fromJson(
      _page(assetListFetchResponse, assetListItem, page, pageSize),
    );
  }
}

class _Assets extends Fake implements AssetRepository {}

class _Meters extends Fake implements AssetMeterReadingRepository {}

class _Work extends Fake implements AssetWorkLogRepository {}

class _Plans extends Fake implements AssetMaintenancePlanRepository {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('fuel logs of one asset', () {
    late _FuelLogs repository;
    late AssetDetailsProvider provider;

    setUp(() {
      repository = _FuelLogs();
      provider = AssetDetailsProvider(
        repository: _Assets(),
        meterReadingRepository: _Meters(),
        fuelLogRepository: repository,
        workLogRepository: _Work(),
        maintenancePlanRepository: _Plans(),
      )..resetDataAndState(companyId: 'c-1', assetId: '7');
    });

    test('the search stays on for the next page and a refresh', () async {
      await provider.searchFuelLogs(' diesel ');
      await provider.fuelList.loadMore();
      expect(provider.fuelList.items, hasLength(60));
      await provider.fetchFuelLogs();
      await provider.searchFuelLogs('');
      expect(repository.calls, [
        (list: 'fuel', page: 1, pageSize: 30, search: 'diesel'),
        (list: 'fuel', page: 2, pageSize: 30, search: 'diesel'),
        (list: 'fuel', page: 1, pageSize: 30, search: 'diesel'),
        (list: 'fuel', page: 1, pageSize: 30, search: null),
      ]);
    });

    testWidgets('a save keeps the loaded rows on screen throughout', (
      tester,
    ) async {
      await tester.pumpWidget(_toasts);
      await provider.fetchFuelLogs();
      await provider.fuelList.loadMore();
      final seen = <(int, bool)>{};
      provider.addListener(
        () => seen.add((
          provider.fuelList.items.length,
          provider.fuelList.isSaving,
        )),
      );
      await provider.createFuelLog(const {});
      expect(seen, {(60, true), (60, false)});
      expect(repository.calls.last.pageSize, 60);
      expect(provider.fuelList.status, DataUiStatus.loaded);
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
    });

    testWidgets('a refused save leaves the list as it was', (tester) async {
      await tester.pumpWidget(_toasts);
      await provider.fetchFuelLogs();
      repository.createError = ApiException(message: 'No');
      await provider.createFuelLog(const {});
      expect(provider.fuelList.isSaving, isFalse);
      expect(provider.fuelList.items, hasLength(30));
      expect(repository.calls, hasLength(1));
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
    });

    test('nothing is read before the page knows its asset', () async {
      provider.resetDataAndState();
      await provider.fetchFuelLogs();
      expect(repository.calls, isEmpty);
    });
  });

  test(
    'searching the assets of a category leaves its sub-categories',
    () async {
      final repository = _Categories();
      final provider = AssetCategoryDetailsProvider(repository: repository);
      await provider.fetchAssetCategoryDetails(id: '1');
      await provider.fetchAssetCategorySubCategories();
      await provider.handleAssetCategoryAssetsSearch('x');
      await provider.assetList.loadMore();
      expect(repository.calls, [
        (list: 'sub', page: 1, pageSize: 30, search: null),
        (list: 'asset', page: 1, pageSize: 30, search: 'x'),
        (list: 'asset', page: 2, pageSize: 30, search: 'x'),
      ]);
      expect(provider.assetCategorySubCategories, hasLength(30));
      expect(provider.assetCategoryAssets, hasLength(60));
    },
  );
}
