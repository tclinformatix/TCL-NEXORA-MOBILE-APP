import 'package:nexora/utils/api_endpoints.dart';

import 'asset_setup_fixtures.dart';

Map<String, dynamic> assetAssignmentRowJson({
  int id = 61,
  String asset = 'Delivery Truck',
  String status = 'Assigned',
  bool forRequest = true,
}) => {
  'pk': id,
  'asset_name': asset,
  'asset_code': 'VEH-00$id',
  'assigned_from': '2026-12-01',
  'assigned_to': status == 'Removed' ? '2026-12-05' : null,
  'asset_assignment_status': status,
  'requester_information': forRequest
      ? {
          'employee_id': '101',
          'employee_full_name': 'Rahim Uddin',
          'asset_request_type': 'Project',
        }
      : <String, dynamic>{},
  'operator_information': {
    'employee_id': '101',
    'employee_full_name': 'Rahim Uddin',
    'asset_request_type': '',
  },
  'can_remove_assignment': status == 'Assigned',
};

/// An assignment as the details endpoint sends it.
Map<String, dynamic> assetAssignmentJson({
  String status = 'Assigned',
  bool forRequest = true,
}) => {
  'pk': 61,
  'assigned_from': '2026-12-01',
  'assigned_to': null,
  'asset_assignment_status': status,
  'requester_information': forRequest
      ? {
          'employee_id': '101',
          'employee_full_name': 'Rahim Uddin',
          'asset_request_type': 'Project',
        }
      : <String, dynamic>{},
  'project_information': {
    'project_code': 'PRJ-1',
    'project_name': 'Bridge Works',
  },
  'operator_information': {
    'employee_id': '101',
    'employee_full_name': 'Rahim Uddin',
  },
  'notes': 'Keys are at the gate',
  'condition': 'Good',
  'location_information': {'location_name': 'Head Office'},
  'asset_information': {
    'asset_pk': 41,
    'asset_name': 'Delivery Truck',
    'asset_code': 'VEH-0001',
  },
  'can_edit': status == 'Assigned',
  'can_remove_assignment': status == 'Assigned',
};

/// The ERP's asset assignment endpoints.
class FakeAssetAssignmentApi extends FakeAssetApi {
  FakeAssetAssignmentApi({super.legacy});

  List<Map<String, dynamic>> rows = [
    assetAssignmentRowJson(),
    assetAssignmentRowJson(
      id: 62,
      asset: 'Excavator',
      status: 'Removed',
      forRequest: false,
    ),
  ];

  Map<String, dynamic> assignment = assetAssignmentJson();

  static const Map<String, List<Map<String, dynamic>>> _lists = {
    'assets': [
      {
        'asset_pk': 41,
        'asset_code': 'VEH-0001',
        'asset_name': 'Delivery Truck',
      },
    ],
    'employees': [
      {'employee_id': '102', 'employee_full_name': 'Karim Mia'},
    ],
    'locations': [
      {'id': 'loc-2', 'reference_id': 2, 'location_name': 'Warehouse'},
    ],
    'projects': [
      {'project_code': 'PRJ-1', 'project_name': 'Bridge Works'},
      {'project_code': 'PRJ-2', 'project_name': 'Road Works'},
    ],
  };

  Map<String, dynamic> _assignmentUtils(Map<String, dynamic> query) => {
    if (legacy || query['static'] == 'true') ...{
      'companies': [
        {'id': otherCompanyId, 'reference_id': 3, 'company_name': 'Other Ltd'},
        {'id': ownCompanyId, 'reference_id': 7, 'company_name': 'Tanvir Ltd'},
      ],
      'status': {
        'WAITING_FOR_STOCK': 'Waiting for Stock',
        'ASSIGNED': 'Assigned',
        'REMOVED': 'Removed',
      },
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
    if (endpoint == ApiEndpoints.assetAssignmentUtils) {
      return _assignmentUtils(query);
    }
    if (endpoint == ApiEndpoints.assetAssignmentList) {
      return {
        'count': rows.length,
        'total_pages': 1,
        'current_page': 1,
        'next': null,
        'results': rows,
      };
    }
    if (endpoint == ApiEndpoints.assetAssignmentDetails('61')) {
      return assignment;
    }
    // Asked only for the company the asset belongs to.
    if (endpoint == ApiEndpoints.assetFetchById('41')) {
      return {'id': 41, 'company': ownCompanyId};
    }
    return super.answer(endpoint, query);
  }

  @override
  dynamic written(String method, String endpoint) =>
      endpoint == ApiEndpoints.assetAssignmentCreate
      ? <String, dynamic>{'pk': 77}
      : super.written(method, endpoint);
}
