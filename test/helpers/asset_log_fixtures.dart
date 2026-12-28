import 'package:nexora/utils/api_endpoints.dart';

import 'asset_setup_fixtures.dart';

Map<String, dynamic> meterReadingRowJson({
  int id = 71,
  String asset = 'Excavator',
  String code = 'EXC-0001',
  String type = 'HOUR_METER',
  String value = '1250.500',
  bool canDelete = true,
}) => {
  'id': id,
  'asset': 5,
  'asset_code': code,
  'asset_name': asset,
  'meter_type': type,
  'reading_value': value,
  'reading_at': '2026-12-01T08:30:00Z',
  'can_delete': canDelete,
};

Map<String, dynamic> meterReadingJson({bool canDelete = true}) => {
  ...meterReadingRowJson(canDelete: canDelete),
  'source_note': 'Read at the start of the shift',
};

Map<String, dynamic> fuelLogRowJson({
  int id = 81,
  String asset = 'Excavator',
  String code = 'EXC-0001',
  bool canDelete = true,
}) => {
  'id': id,
  'asset': 5,
  'asset_code': code,
  'asset_name': asset,
  'fuel_date': '2026-12-02',
  'fuel_type': 'DIESEL',
  'quantity': '40.000',
  'unit': 'LTR',
  'rate_per_unit': '110.000',
  'total_cost': '4400.000',
  'supplier': 3,
  'supplier_name': 'Padma Oil',
  'slip_no': 'SL-77',
  'can_delete': canDelete,
};

Map<String, dynamic> fuelLogJson({bool canDelete = true}) => {
  ...fuelLogRowJson(canDelete: canDelete),
  'notes': 'Filled at the site tank',
};

Map<String, dynamic> workLogRowJson({int id = 91}) => {
  'id': id,
  'asset': 5,
  'asset_code': 'EXC-0001',
  'asset_name': 'Excavator',
  'work_date': '2026-12-03',
  'start_time': '08:00:00',
  'end_time': '16:30:00',
  'run_hours': '8.500',
  'project': 'PRJ-2',
  'project_name': 'Road Works',
  'cost_center': 'cc-1',
  'cost_center_name': 'Site A',
  'operator': '101',
  'operator_name': 'Rahim Uddin',
};

Map<String, dynamic> workLogJson() => {
  ...workLogRowJson(),
  'asset_meter_reading': 71,
  'asset_fuel_reading': 81,
  'start_meter': '1250.000',
  'end_meter': '1258.500',
  'work_description': 'Levelled the access road',
  'remarks': 'Light rain after noon',
};

Map<String, dynamic> maintenancePlanRowJson({
  int id = 101,
  String name = 'Engine oil change',
  bool active = true,
}) => {
  'id': id,
  'asset': 5,
  'asset_code': 'EXC-0001',
  'asset_name': 'Excavator',
  'name': name,
  'interval_days': 90,
  'interval_hours': null,
  'last_service_date': '2026-09-01',
  'last_service_hour_meter': '1100.000',
  'active': active,
  'next_due_date': '2026-11-30',
  'next_due_hours': null,
};

Map<String, dynamic> maintenancePlanJson({String status = 'Overdue'}) => {
  ...maintenancePlanRowJson(),
  'status': status,
  'created_at': '2026-09-01T09:00:00Z',
  'updated_at': '2026-12-01T09:00:00Z',
};

/// The ERP's meter reading, fuel log, work log and maintenance plan
/// endpoints.
class FakeAssetLogApi extends FakeAssetApi {
  FakeAssetLogApi({super.legacy});

  List<Map<String, dynamic>> meters = [
    meterReadingRowJson(),
    meterReadingRowJson(id: 72, type: 'ODOMETER', canDelete: false),
  ];
  List<Map<String, dynamic>> fuels = [fuelLogRowJson()];
  List<Map<String, dynamic>> works = [workLogRowJson()];
  List<Map<String, dynamic>> plans = [
    maintenancePlanRowJson(),
    maintenancePlanRowJson(id: 102, name: 'Track check', active: false),
  ];

  Map<String, dynamic> meter = meterReadingJson();
  Map<String, dynamic> fuel = fuelLogJson();
  Map<String, dynamic> work = workLogJson();
  Map<String, dynamic> plan = maintenancePlanJson();

  static const _lists = <String, List<Map<String, dynamic>>>{
    'assets': [
      {'id': 5, 'asset_code': 'EXC-0001', 'name': 'Excavator'},
    ],
    'suppliers': [
      {'id': 3, 'supplier_name': 'Padma Oil'},
    ],
    'projects': [
      {'project_code': 'PRJ-2', 'project_name': 'Road Works'},
    ],
    'cost_centers': [
      {'id': 'cc-1', 'cost_center_name': 'Site A'},
    ],
    'operators': [
      {'employee_id': '101', 'employee_full_name': 'Rahim Uddin'},
    ],
  };

  static const _utils = {
    ApiEndpoints.assetMeterReadingUtils,
    ApiEndpoints.assetFuelLogUtils,
    ApiEndpoints.assetWorkLogUtils,
    ApiEndpoints.assetMaintenancePlanUtils,
  };

  Map<String, dynamic> _utilsAnswer(Map<String, dynamic> query) => {
    if (query['static'] == 'true') ...{
      'companies': [
        {'id': otherCompanyId, 'reference_id': 3, 'company_name': 'Other Ltd'},
        {'id': ownCompanyId, 'reference_id': 7, 'company_name': 'Tanvir Ltd'},
      ],
      'meter_type': {'HOUR_METER': 'Hour Meter', 'ODOMETER': 'Odometer'},
      'fuel_type': {'DIESEL': 'Diesel', 'GASOLINE_PETROL': 'Gasoline / Petrol'},
      'fuel_unit': {'LTR': 'Ltr', 'GAL': 'Gallons'},
      'asset_maintainance_plan_status': {
        'ON_TRACK': 'On Track',
        'DUE': 'Due',
        'OVERDUE': 'Overdue',
        'INACTIVE': 'Inactive',
      },
    },
    for (final entry in _lists.entries)
      if (query[entry.key] == 'true')
        entry.key: {
          'count': entry.value.length,
          'next': null,
          'results': entry.value,
        },
    // What an asset already has, which comes whole and not in pages.
    if (query['asset_meter_reading'] == 'true') 'asset_meter_reading': meters,
    if (query['asset_fuel_log'] == 'true') 'asset_fuel_log': fuels,
  };

  Map<String, dynamic> _list(
    List<Map<String, dynamic>> rows, [
    Map<String, dynamic> extra = const {},
  ]) => {
    'count': rows.length,
    'total_pages': 1,
    'current_page': 1,
    'next': null,
    'results': rows,
    ...extra,
  };

  @override
  dynamic answer(String endpoint, Map<String, dynamic> query) {
    if (_utils.contains(endpoint)) return _utilsAnswer(query);
    if (endpoint == ApiEndpoints.assetMeterReadingFetch) return _list(meters);
    if (endpoint == ApiEndpoints.assetMeterReadingFetchById('71')) return meter;
    if (endpoint == ApiEndpoints.assetFuelLogFetch) {
      return _list(fuels, {
        'grand_total_cost': '9000.000',
        'filtered_total_cost': '4400.000',
      });
    }
    if (endpoint == ApiEndpoints.assetFuelLogFetchById('81')) return fuel;
    if (endpoint == ApiEndpoints.assetWorkLogFetch) {
      return _list(works, {
        'grand_total_run_hours': '120.500',
        'filtered_total_run_hours': '8.500',
      });
    }
    if (endpoint == ApiEndpoints.assetWorkLogFetchById('91')) return work;
    if (endpoint == ApiEndpoints.assetMaintenancePlanFetch) return _list(plans);
    if (endpoint == ApiEndpoints.assetMaintenancePlanFetchById('101')) {
      return plan;
    }
    return super.answer(endpoint, query);
  }

  @override
  dynamic written(String method, String endpoint) => method == 'POST'
      ? <String, dynamic>{'id': 99}
      : super.written(method, endpoint);
}
