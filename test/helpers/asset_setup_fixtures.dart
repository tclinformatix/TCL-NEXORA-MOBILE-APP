import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/providers/signatory_details_provider.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_assignment_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_return_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_meter_reading_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_fuel_log_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_work_log_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_maintenance_plan_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_request_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_setup_repository.dart';
import 'package:nexora/repositories/erpSignatoryRepositories/erp_signatory_approvals_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import 'requisition_fixtures.dart' show ApiCall;
import 'requisition_report_fixtures.dart'
    show ReportAuthProvider, otherCompanyId, ownCompanyId;
import 'requisition_test_app.dart' show RequisitionPermissions;

export 'requisition_report_fixtures.dart' show otherCompanyId, ownCompanyId;

Map<String, dynamic> assetCategoryRowJson({
  int id = 1,
  String name = 'Vehicles',
  String code = 'VEH',
}) => {
  'id': id,
  'name': name,
  'code_prefix': code,
  'default_is_depreciable': true,
  'default_depreciation_method': 'STRAIGHT_LINE',
  'sub_category_counts': 2,
  'asset_count': 1,
};

Map<String, dynamic> assetSubCategoryRowJson() => {
  'id': 11,
  'category': 1,
  'category_name': 'Vehicles',
  'name': 'Trucks',
  'code_prefix': 'TRK',
  'asset_count': 3,
};

Map<String, dynamic> assetCategoryDetailJson() => {
  'id': 1,
  'company': ownCompanyId,
  'name': 'Vehicles',
  'description': 'Road vehicles',
  'code_prefix': 'VEH',
  'default_is_depreciable': true,
  'default_depreciation_method': 'STRAIGHT_LINE',
  'default_useful_life_months': 60,
  'default_residual_percent': '10.00',
  'default_depreciation_rate': null,
  'default_convention': 'FULL_MONTH',
  // The server sends labels here, not keys.
  'asset_field_requirements': [
    {'id': 21, 'field_name': 'Brand', 'requirement': 'Required'},
  ],
};

Map<String, dynamic> assetSubCategoryDetailJson() => {
  'id': 11,
  'name': 'Trucks',
  'category_id': '1',
  'category_name': 'Vehicles',
  'code_prefix': 'TRK',
  'description': '',
  'inherited_field_requirements': [
    {'id': 21, 'field_name': 'Brand', 'requirement': 'Required'},
  ],
  'asset_sub_category_field_requirements': [
    {'id': 22, 'field_name': 'Serial Number', 'requirement': 'Optional'},
  ],
};

Map<String, dynamic> assetApprovalLevelJson({
  int id = 31,
  int number = 1,
  String name = 'Department Head',
  String employeeId = '101',
  String employee = 'Rahim Uddin',
}) => {
  'id': id,
  'level_number': number,
  'name': name,
  'signatories': [
    {
      'employee_id': employeeId,
      'employee_full_name': employee,
      'employee_designation_title': 'Manager',
    },
  ],
};

/// The ERP's asset setup endpoints, answering with its response shapes.
///
/// With [legacy] the utils answer as an ERP without the utils refactor: bare
/// arrays, and the search ignored.
class FakeAssetApi extends Fake implements ApiService {
  bool legacy;
  List<Map<String, dynamic>> categories = [assetCategoryRowJson()];
  List<Map<String, dynamic>> subCategories = [assetSubCategoryRowJson()];
  List<Map<String, dynamic>> levels = [
    assetApprovalLevelJson(),
    assetApprovalLevelJson(
      id: 32,
      number: 2,
      name: 'Finance',
      employeeId: '102',
      employee: 'Karim Mia',
    ),
  ];

  /// Set to give the assets list a second page.
  bool moreAssets = false;

  /// Empty these for a category with nothing in its tabs. Null leaves the
  /// usual rules and asset.
  List<Map<String, dynamic>>? categoryRules;
  List<Map<String, dynamic>>? subCategoriesOfCategory;
  List<Map<String, dynamic>>? assets;

  /// Endpoints that answer 400 with this message.
  final Map<String, String> failures = {};

  FakeAssetApi({this.legacy = false});

  final List<ApiCall> calls = [];

  Iterable<ApiCall> callsTo(String endpoint) =>
      calls.where((c) => c.endpoint == endpoint);

  Iterable<ApiCall> get writes => calls.where((c) => c.method != 'GET');

  static const Map<String, List<Map<String, dynamic>>> _utilsLists = {
    'categories': [
      {'id': 1, 'pk': 1, 'name': 'Vehicles'},
      {'id': 2, 'pk': 2, 'name': 'Computers'},
    ],
    'sub_categories': [
      {'pk': 11, 'name': 'Trucks'},
    ],
    'employees': [
      {'employee_id': '101', 'employee_full_name': 'Rahim Uddin'},
      {'employee_id': '103', 'employee_full_name': 'Salma Akter'},
    ],
  };

  Map<String, dynamic> _utils(Map<String, dynamic> query) => {
    if (legacy || query['static'] == 'true') ...{
      'companies': [
        {'id': otherCompanyId, 'reference_id': 3, 'company_name': 'Other Ltd'},
        {'id': ownCompanyId, 'reference_id': 7, 'company_name': 'Tanvir Ltd'},
      ],
      'asset_field_choices': {
        'brand': 'Brand',
        'serial_no': 'Serial Number',
        'chassis_no': 'Chassis Number',
      },
      'asset_field_requirement_level': {
        'REQUIRED': 'Required',
        'OPTIONAL': 'Optional',
        'HIDDEN': 'Hidden',
      },
      'asset_depreciation_method': {
        'STRAIGHT_LINE': 'Straight Line',
        'REDUCING_BALANCE': 'Reducing Balance',
      },
      'asset_depreciation_convention': {'FULL_MONTH': 'Full Month'},
    },
    for (final entry in _utilsLists.entries)
      if (query[entry.key] == 'true')
        entry.key: legacy
            ? entry.value
            : {
                'count': entry.value.length,
                'next': null,
                'results': entry.value,
              },
  };

  Map<String, dynamic> _page(List<Map<String, dynamic>> results) => {
    'count': results.length,
    'total_pages': 1,
    'current_page': 1,
    'next': null,
    'results': results,
  };

  Map<String, dynamic> _assets(Map<String, dynamic> query) {
    final second = query['page'] == '2';
    return {
      'count': moreAssets ? 2 : 1,
      'next': moreAssets && !second
          ? 'https://erp.test/assets/?company_id=$ownCompanyId&page=2'
          : null,
      'results': [
        {
          'id': second ? 42 : 41,
          'asset_code': second ? 'VEH-0002' : 'VEH-0001',
          'name': second ? 'Tipper Truck' : 'Delivery Truck',
          'sub_category_name': 'Trucks',
          'status': 'IN_USE',
          'current_location': 'Head Office',
          'custodian': 'Rahim Uddin',
        },
      ],
    };
  }

  /// What a GET of [endpoint] sends back. Other asset fakes add to it.
  dynamic answer(String endpoint, Map<String, dynamic> query) {
    if (endpoint == ApiEndpoints.assetCategoryUtils ||
        endpoint == ApiEndpoints.assetSubCategoryUtils ||
        endpoint == ApiEndpoints.assetApprovalLevelUtils) {
      return _utils(query);
    }
    if (endpoint == ApiEndpoints.assetCategoryFetch) return _page(categories);
    if (endpoint == ApiEndpoints.assetSubCategoryFetch) {
      return _page(subCategories);
    }
    if (endpoint == ApiEndpoints.assetCategorySubCategoryFetch('1')) {
      return _page(subCategoriesOfCategory ?? subCategories);
    }
    if (endpoint == ApiEndpoints.assetCategoryFetchById('1')) {
      return {
        ...assetCategoryDetailJson(),
        'asset_field_requirements': ?categoryRules,
      };
    }
    if (endpoint == ApiEndpoints.assetSubCategoryFetchById('11')) {
      return assetSubCategoryDetailJson();
    }
    if (endpoint == ApiEndpoints.assetCategoryAssetFetch('1') ||
        endpoint == ApiEndpoints.assetSubCategoryAssetFetch('11')) {
      return assets == null ? _assets(query) : _page(assets!);
    }
    if (endpoint == ApiEndpoints.assetApprovalLevels) return _page(levels);
    return <String, dynamic>{'history': <dynamic>[], 'total_changes': 0};
  }

  /// What a write to [endpoint] sends back.
  dynamic written(String method, String endpoint) => <String, dynamic>{};

  Response<dynamic> _record(
    String method,
    String endpoint, [
    Map<String, dynamic>? data,
    Map<String, dynamic>? query,
  ]) {
    calls.add((
      method: method,
      endpoint: endpoint,
      data: data,
      query: query ?? const {},
    ));
    final failure = failures[endpoint];
    return Response<dynamic>(
      requestOptions: RequestOptions(path: endpoint),
      statusCode: failure != null ? 400 : 200,
      data: failure != null
          ? {'error': failure}
          : method == 'GET'
          ? answer(endpoint, query ?? const {})
          : written(method, endpoint),
    );
  }

  @override
  Future<Response<dynamic>> get(
    String endpoint, {
    Map<String, dynamic>? queryParams,
    bool requiresAuth = true,
    BackendSource? backend,
    CancelToken? cancelToken,
  }) async => _record('GET', endpoint, null, queryParams);

  @override
  Future<Response<dynamic>> post(
    String endpoint, {
    Map<String, dynamic>? data,
    Map<String, dynamic>? queryParams,
    bool requiresAuth = false,
    BackendSource? backend,
    CancelToken? cancelToken,
  }) async => _record('POST', endpoint, data);

  @override
  Future<Response<dynamic>> put(
    String endpoint,
    Map<String, dynamic> data, {
    Map<String, dynamic>? queryParams,
    bool requiresAuth = true,
    BackendSource? backend,
    CancelToken? cancelToken,
  }) async => _record('PUT', endpoint, data);

  @override
  Future<Response<dynamic>> patch(
    String endpoint, {
    Map<String, dynamic>? data,
    Map<String, dynamic>? queryParams,
    bool requiresAuth = true,
    BackendSource? backend,
    CancelToken? cancelToken,
  }) async => _record('PATCH', endpoint, data);

  @override
  Future<Response<dynamic>> delete(
    String endpoint, {
    Map<String, dynamic>? queryParams,
    bool requiresAuth = true,
    BackendSource? backend,
    CancelToken? cancelToken,
  }) async => _record('DELETE', endpoint);

  @override
  dynamic safeDecode(dynamic data) => data;

  @override
  String? extractMessage(dynamic decoded) =>
      decoded is Map ? decoded['error'] as String? : null;
}

/// Pumps [home] on a phone-wide, very tall screen, signed in to the company
/// with reference 7. Pushed named routes show their name and argument.
Future<void> openAssetPage(
  WidgetTester tester,
  FakeAssetApi api,
  Widget home, {
  Set<String> denied = const {},
}) async {
  tester.view.physicalSize = const Size(420, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: ReportAuthProvider()),
        ChangeNotifierProvider<PermissionsProvider>.value(
          value: RequisitionPermissions(denied),
        ),
        Provider<ApiService>.value(value: api),
        Provider(create: (_) => AssetSetupRepository(apiService: api)),
        Provider(create: (_) => AssetRepository(apiService: api)),
        Provider(create: (_) => AssetRequestRepository(apiService: api)),
        Provider(create: (_) => AssetAssignmentRepository(apiService: api)),
        Provider(create: (_) => AssetReturnRepository(apiService: api)),
        Provider(create: (_) => AssetMeterReadingRepository(apiService: api)),
        Provider(create: (_) => AssetFuelLogRepository(apiService: api)),
        Provider(create: (_) => AssetWorkLogRepository(apiService: api)),
        Provider(
          create: (_) => AssetMaintenancePlanRepository(apiService: api),
        ),
        ChangeNotifierProvider(
          create: (_) => SignatoryDetailsProvider(
            repository: ErpSignatoryApprovalsRepository(apiService: api),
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
