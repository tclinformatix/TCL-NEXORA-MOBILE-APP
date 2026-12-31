import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/common/report_file_repository.dart';
import 'package:nexora/repositories/inventoryManagementRepositories/item_bulk_repository.dart';
import 'package:nexora/repositories/inventoryManagementRepositories/item_category_bulk_repository.dart';
import 'package:nexora/repositories/inventoryManagementRepositories/item_category_repository.dart';
import 'package:nexora/repositories/inventoryManagementRepositories/item_repository.dart';
import 'package:nexora/repositories/inventoryManagementRepositories/item_sub_category_bulk_repository.dart';
import 'package:nexora/repositories/inventoryManagementRepositories/item_sub_category_repository.dart';
import 'package:nexora/repositories/inventoryManagementRepositories/uom_bulk_repository.dart';
import 'package:nexora/repositories/inventoryManagementRepositories/uom_conversion_repository.dart';
import 'package:nexora/repositories/inventoryManagementRepositories/uom_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import 'asset_setup_fixtures.dart';
import 'requisition_fixtures.dart' show FakeDownloadManager;
import 'requisition_report_fixtures.dart' show ReportAuthProvider;
import 'requisition_test_app.dart' show RequisitionPermissions;

export 'asset_setup_fixtures.dart' show otherCompanyId, ownCompanyId;

const uomId = '5c0a9e31-7b24-4f6a-9d8c-1a2b3c4d5e6f';

Map<String, dynamic> uomRowJson({
  String id = uomId,
  String name = 'Kilogram',
  String symbol = 'KG',
}) => {
  'id': id,
  'company': ownCompanyId,
  'company_name': 'Tanvir Ltd',
  'name': name,
  'symbol': symbol,
};

Map<String, dynamic> uomRecordJson({
  String id = uomId,
  String name = 'Kilogram',
  String symbol = 'KG',
  int from = 2,
  int to = 1,
}) => {
  ...uomRowJson(id: id, name: name, symbol: symbol),
  'conversions_as_from_count': from,
  'conversions_as_to_count': to,
};

/// The ERP's unit of measurement endpoints, in memory.
class FakeUomApi extends FakeAssetApi {
  List<Map<String, dynamic>> rows = [
    uomRowJson(),
    uomRowJson(id: 'uom-2', name: 'Metre', symbol: 'M'),
  ];
  Map<String, dynamic> record = uomRecordJson();

  /// Past uploads, as `uom/bulk/history/` lists them.
  List<Map<String, dynamic>> uploads = [];

  @override
  dynamic answer(String endpoint, Map<String, dynamic> query) {
    if (endpoint == ApiEndpoints.uomUtils) {
      return {
        'companies': [
          {'id': otherCompanyId, 'reference_id': '6', 'company_name': 'Other'},
          {'id': ownCompanyId, 'reference_id': '7', 'company_name': 'Tanvir'},
        ],
      };
    }
    if (endpoint == ApiEndpoints.uomList) {
      final search = '${query['search'] ?? ''}'.toLowerCase();
      final found = [
        for (final row in rows)
          if (query['company_id'] == ownCompanyId &&
              '${row['name']} ${row['symbol']}'.toLowerCase().contains(search))
            row,
      ];
      return {'count': found.length, 'next': null, 'results': found};
    }
    if (endpoint.endsWith('/details/')) return record;
    if (endpoint == '${ApiEndpoints.uomBulkBaseUrl}/options/') {
      return {
        'data': [
          {
            'key': 'uom_create',
            'label': 'Units of Measurement',
            'instructions': ['One unit per row.'],
          },
        ],
      };
    }
    if (endpoint == '${ApiEndpoints.uomBulkBaseUrl}/history/') {
      return {
        'data': uploads,
        'pagination': {
          'current_page': 1,
          'total_pages': 1,
          'total_count': uploads.length,
        },
      };
    }
    return <String, dynamic>{'history': <dynamic>[], 'total_changes': 0};
  }

  @override
  dynamic written(String method, String endpoint) {
    if (endpoint == ApiEndpoints.uomCreate) {
      return uomRowJson(id: 'uom-9', name: 'Litre', symbol: 'L');
    }
    return {'message': 'ok'};
  }

  @override
  String absoluteUrl({
    required BackendSource backend,
    required String endpoint,
  }) => '${backend.name}:$endpoint';
}

/// Pumps an inventory page [home] on a phone-wide, very tall screen, signed in to the company
/// with reference 7. Pushed named routes show their name and argument.
Future<void> openUomPage(
  WidgetTester tester,
  FakeAssetApi api,
  Widget home, {
  Set<String> denied = const {},
  FakeDownloadManager? downloads,
}) async {
  tester.view.physicalSize = const Size(420, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final downloader = downloads ?? FakeDownloadManager();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: ReportAuthProvider()),
        ChangeNotifierProvider<PermissionsProvider>.value(
          value: RequisitionPermissions(denied),
        ),
        Provider<ApiService>.value(value: api),
        Provider(create: (_) => UomRepository(apiService: api)),
        Provider(create: (_) => UomConversionRepository(apiService: api)),
        Provider(create: (_) => ItemCategoryRepository(apiService: api)),
        Provider(
          create: (_) => ItemCategoryBulkRepository(
            apiService: api,
            downloadManager: downloader,
          ),
        ),
        Provider(create: (_) => ItemRepository(apiService: api)),
        Provider(
          create: (_) =>
              ItemBulkRepository(apiService: api, downloadManager: downloader),
        ),
        Provider(create: (_) => ItemSubCategoryRepository(apiService: api)),
        Provider(
          create: (_) => ItemSubCategoryBulkRepository(
            apiService: api,
            downloadManager: downloader,
          ),
        ),
        Provider(
          create: (_) =>
              UomBulkRepository(apiService: api, downloadManager: downloader),
        ),
        Provider(
          create: (_) => ReportFileRepository(
            apiService: api,
            downloadManager: downloader,
          ),
        ),
      ],
      child: ToastificationWrapper(
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          navigatorKey: AppRoutes.navigatorKey,
          home: home,
          onGenerateRoute: (settings) => MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => Scaffold(
              body: Text('opened ${settings.name} ${settings.arguments}'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}
