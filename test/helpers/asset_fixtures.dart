import 'package:nexora/utils/api_endpoints.dart';

import 'asset_setup_fixtures.dart';

const assetLocationId = 'a1b2c3d4-0000-0000-0000-000000000001';

Map<String, dynamic> assetRowJson({
  int id = 41,
  String code = 'VEH-0001',
  String name = 'Delivery Truck',
  String status = 'ACTIVE',
  bool canDelete = false,
}) => {
  'id': id,
  'asset_code': code,
  'name': name,
  'category': 1,
  'category_name': 'Vehicles',
  'sub_category': 11,
  'sub_category_name': 'Trucks',
  'status': status,
  'purchase_cost': '2500000.00',
  'purchase_date': '2026-03-15',
  'current_location': 'Head Office',
  'custodian': 'Rahim Uddin',
  'can_delete': canDelete,
};

Map<String, dynamic> assetDetailJson({
  String status = 'ACTIVE',
  String statusLabel = 'Active',
  bool canEdit = true,
  bool canDelete = false,
}) => {
  'id': 41,
  'company': ownCompanyId,
  'company_name': 'Tanvir Ltd',
  'asset_code': 'VEH-0001',
  'name': 'Delivery Truck',
  'category': 1,
  'category_name': 'Vehicles',
  'sub_category': 11,
  'sub_category_name': 'Trucks',
  'status': status,
  'status_display': statusLabel,
  'asset_depreciation': {
    'is_depreciable': true,
    'depreciation_method': 'Straight Line',
    'useful_life_months': 60,
    'residual_percent': '10.00',
    'depreciation_rate': null,
    'convention': 'FULL_MONTH',
  },
  'brand': 'Tata',
  'serial_no': '',
  'purchase_date': '2026-03-15',
  'purchase_cost': '2500000.00',
  'insurance_expiry': null,
  'requires_fuel_log': true,
  'requires_meter_log': false,
  'requires_work_log': false,
  'current_location': assetLocationId,
  'current_location_name': 'Head Office',
  'project': null,
  'project_name': null,
  'custodian': '101',
  'custodian_name': 'Rahim Uddin',
  'field_requirements': {
    'brand': 'REQUIRED',
    'serial_no': 'OPTIONAL',
    'chassis_no': 'HIDDEN',
    'purchase_date': 'OPTIONAL',
    'purchase_cost': 'OPTIONAL',
    'insurance_expiry': 'OPTIONAL',
    'requires_fuel_log': 'OPTIONAL',
  },
  'asset_custodian_history': [
    {
      'custodian': '101',
      'custodian_information': {
        'employee_id': '101',
        'employee_full_name': 'Rahim Uddin',
        'employee_designation_title': 'Driver',
      },
      'assigned_from': '2026-04-01',
      'assigned_to': null,
    },
  ],
  'asset_status_history': [
    {'current_status': 'ACTIVE', 'created_at': '01-04-2026 09:00:00 AM'},
  ],
  'asset_assignment_history': [
    {
      'id': 1,
      'assigned_from': '2026-04-01',
      'assigned_to': '2026-05-01',
      'status': 'Returned',
      'location': 'Site A',
      'project': 'Bridge Works',
      'operator': 'Salma Akter',
      'notes': 'Hauling gravel',
      'condition': 'Good',
    },
  ],
  'can_edit': canEdit,
  'can_delete': canDelete,
};

/// The ERP's asset endpoints, on top of its setup ones.
class FakeAssetsApi extends FakeAssetApi {
  FakeAssetsApi({super.legacy});

  List<Map<String, dynamic>> rows = [
    assetRowJson(),
    assetRowJson(
      id: 42,
      code: 'VEH-0002',
      name: 'Old Pickup',
      status: 'IDLE',
      canDelete: true,
    ),
  ];

  Map<String, dynamic> detail = assetDetailJson();

  static const Map<String, List<Map<String, dynamic>>> _lists = {
    'asset_categories': [
      {'id': 1, 'name': 'Vehicles', 'code_prefix': 'VEH'},
      {'id': 2, 'name': 'Computers', 'code_prefix': 'CMP'},
    ],
    'asset_sub_categories': [
      {
        'id': 11,
        'name': 'Trucks',
        'category_id': 1,
        // The server names the fields by label here.
        'asset_sub_category_field_requirements': [
          {'id': 22, 'field_name': 'Serial Number', 'requirement': 'OPTIONAL'},
          {'id': 23, 'field_name': 'IP Address', 'requirement': 'OPTIONAL'},
          {'id': 24, 'field_name': 'Chassis Number', 'requirement': 'HIDDEN'},
          {
            'id': 25,
            'field_name': 'Requires Fuel Log',
            'requirement': 'OPTIONAL',
          },
          {
            'id': 26,
            'field_name': 'Requires Meter Log',
            'requirement': 'OPTIONAL',
          },
          {
            'id': 27,
            'field_name': 'Requires Work Log',
            'requirement': 'OPTIONAL',
          },
        ],
        'inherited_field_requirements': [
          {'id': 21, 'field_name': 'Brand', 'requirement': 'REQUIRED'},
        ],
      },
    ],
    'locations': [
      {
        'id': assetLocationId,
        'reference_id': 1,
        'location_name': 'Head Office',
      },
      {'id': 'loc-2', 'reference_id': 2, 'location_name': 'Warehouse'},
    ],
    'projects': [
      {'code': 'PRJ-1', 'name': 'Bridge Works'},
    ],
    'employees': [
      {'employee_id': '101', 'employee_full_name': 'Rahim Uddin'},
      {'employee_id': '103', 'employee_full_name': 'Salma Akter'},
    ],
  };

  Map<String, dynamic> _assetUtils(Map<String, dynamic> query) => {
    if (legacy || query['static'] == 'true') ...{
      'companies': [
        {'id': otherCompanyId, 'reference_id': 3, 'company_name': 'Other Ltd'},
        {'id': ownCompanyId, 'reference_id': 7, 'company_name': 'Tanvir Ltd'},
      ],
      'asset_status': {
        'DRAFT': 'Draft',
        'ACTIVE': 'Active',
        'ASSIGNED': 'Assigned',
        'IDLE': 'Idle',
        'UNDER_MAINTENANCE': 'Under Maintenance',
        'BREAKDOWN': 'Breakdown',
        'DISPOSED': 'Disposed',
        'SOLD': 'Sold',
        'LOST': 'Lost',
      },
      'land_area_units': {'sqft': 'Square Feet', 'katha': 'Katha'},
    },
    for (final entry in _lists.entries)
      if (query[entry.key] == 'true')
        entry.key: legacy
            ? entry.value
            : {
                'count': entry.value.length,
                'next': null,
                'results': entry.value,
              },
  };

  @override
  dynamic answer(String endpoint, Map<String, dynamic> query) {
    if (endpoint == ApiEndpoints.assetUtils) return _assetUtils(query);
    if (endpoint == ApiEndpoints.assetFetch(ownCompanyId) ||
        endpoint == ApiEndpoints.assetFetch(otherCompanyId)) {
      return {
        'count': rows.length,
        'total_pages': 1,
        'current_page': 1,
        'next': null,
        'results': rows,
      };
    }
    if (endpoint == ApiEndpoints.assetFetchById('41')) return detail;
    return super.answer(endpoint, query);
  }

  @override
  dynamic written(String method, String endpoint) =>
      endpoint == ApiEndpoints.assetCreate
      ? <String, dynamic>{'id': 99}
      : super.written(method, endpoint);
}
