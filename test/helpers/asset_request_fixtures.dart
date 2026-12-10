import 'package:nexora/utils/api_endpoints.dart';

import 'asset_setup_fixtures.dart';

const _mine = ApiEndpoints.myAssetRequestBaseUrl;
const _all = ApiEndpoints.allAssetRequestBaseUrl;

Map<String, dynamic> assetRequestRowJson({
  int id = 51,
  String subCategory = 'Trucks',
  String status = 'Draft',
  String allocation = 'Pending',
}) => {
  'id': id,
  'description': 'A truck for the bridge',
  'justification': 'Hauling',
  'request_type': 'Project',
  'requester': {'employee_name': 'Rahim Uddin', 'employee_id': '101'},
  'project': 'Bridge Works',
  'category': {'category_id': 1, 'category_name': 'Vehicles'},
  'sub_category': subCategory,
  'quantity': 2,
  'required_date': '2099-03-15',
  'status': status,
  'asset_assignment_status': allocation,
};

Map<String, dynamic> assetRequestSignatoryJson({bool canDecide = true}) => {
  'pk': 5,
  'layer_final_status': 'Pending',
  'sequence_no': 1,
  'status': 'Pending',
  'role': 'Department Head',
  'can_approve': canDecide,
  'can_reject': canDecide,
  'can_override_approve': false,
  'can_override_reject': false,
  'sequence_approver_informtion': {
    'id': '102',
    'full_name': 'Karim Mia',
    'department_name': 'Operations',
    'designation_title': 'Head',
    'comments': '',
    'layer_status': 'Pending',
  },
  'action_by_information': <String, dynamic>{},
  'action_at': null,
  'extra_informations': <String, dynamic>{},
};

/// A request as the details endpoints send it, in [status].
Map<String, dynamic> assetRequestJson({
  String status = 'DRAFT',
  String allocation = 'Pending',
  bool signatories = false,
}) => {
  'id': 51,
  'request_type': 'PROJECT',
  'request_type_display': 'Project',
  'requester': {
    'id': 'e-1',
    'employee_name': 'Rahim Uddin',
    'employee_id': '101',
  },
  'project': {'id': 'PRJ-1', 'project_name': 'Bridge Works'},
  'sub_category': {
    'id': 11,
    'name': 'Trucks',
    'category': {'id': 1, 'name': 'Vehicles'},
  },
  'quantity': 2,
  'description': 'A truck for the bridge',
  'justification': 'Hauling gravel to the site',
  'required_date': '2099-03-15',
  'duration_type': 'TEMPORARY',
  'duration_type_display': 'Temporary',
  'duration_months': 3,
  'status': status,
  'status_display': '${status[0]}${status.substring(1).toLowerCase()}',
  'signatory_details': {
    if (signatories) '1': [assetRequestSignatoryJson()],
  },
  'signatory_history': {'count': 0, 'results': <dynamic>[]},
  'created_at': '2026-12-01T10:00:00Z',
  'company_information': {
    'company_pk': ownCompanyId,
    'company_name': 'Tanvir Ltd',
  },
  'asset_assignment': {
    'status': allocation,
    'assignment_id': allocation == 'Pending' ? null : 61,
    'asset_id': allocation == 'Assigned' ? 41 : null,
    'asset_name': allocation == 'Assigned' ? 'Delivery Truck' : null,
    'asset_category': allocation == 'Assigned' ? 'Vehicles' : null,
    'asset_sub_category': allocation == 'Assigned' ? 'Trucks' : null,
  },
  'can_edit': status == 'DRAFT' || status == 'REJECTED',
  'can_submit': status == 'DRAFT',
  'can_resubmit': status == 'REJECTED',
  'can_remove_assignment': allocation == 'Assigned',
};

/// The ERP's asset request endpoints.
class FakeAssetRequestApi extends FakeAssetApi {
  FakeAssetRequestApi({super.legacy});

  List<Map<String, dynamic>> rows = [
    assetRequestRowJson(),
    assetRequestRowJson(
      id: 52,
      subCategory: 'Excavators',
      status: 'Approved',
      allocation: 'Waiting for Stock',
    ),
  ];

  Map<String, dynamic> request = assetRequestJson();

  static const Map<String, List<Map<String, dynamic>>> _lists = {
    'categories': [
      {'id': 1, 'name': 'Vehicles'},
    ],
    'sub_categories': [
      {'id': 11, 'sub_category_name': 'Trucks', 'category_name': 'Vehicles'},
    ],
    'projects': [
      {'project_code': 'PRJ-1', 'project_name': 'Bridge Works'},
      {'project_code': 'PRJ-2', 'project_name': 'Road Works'},
    ],
    'assets': [
      {
        'asset_pk': 41,
        'asset_code': 'VEH-0001',
        'asset_name': 'Delivery Truck',
      },
    ],
    'locations': [
      {'id': 'loc-2', 'reference_id': 2, 'location_name': 'Warehouse'},
    ],
  };

  Map<String, dynamic> _requestUtils(
    Map<String, dynamic> query, {
    required bool mine,
  }) => {
    if (legacy || query['static'] == 'true') ...{
      'companies': [
        {'id': otherCompanyId, 'reference_id': 3, 'company_name': 'Other Ltd'},
        {'id': ownCompanyId, 'reference_id': 7, 'company_name': 'Tanvir Ltd'},
      ],
      'status': {
        'DRAFT': 'Draft',
        'SUBMITTED': 'Submitted',
        'APPROVED': 'Approved',
        'REJECTED': 'Rejected',
      },
      if (mine) ...{
        'request_type': {'PERSONAL': 'Personal', 'PROJECT': 'Project'},
        'duration_type': {'TEMPORARY': 'Temporary', 'PERMANENT': 'Permanent'},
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
    if (endpoint == ApiEndpoints.myAssetRequestUtils) {
      return _requestUtils(query, mine: true);
    }
    if (endpoint == ApiEndpoints.allAssetRequestUtils) {
      return _requestUtils(query, mine: false);
    }
    for (final base in const [_mine, _all]) {
      if (endpoint == ApiEndpoints.assetRequestList(base)) {
        return {
          'count': rows.length,
          'total_pages': 1,
          'current_page': 1,
          'next': null,
          'results': rows,
        };
      }
      if (endpoint == ApiEndpoints.assetRequestDetails(base, '51')) {
        return request;
      }
    }
    return super.answer(endpoint, query);
  }

  @override
  dynamic written(String method, String endpoint) =>
      endpoint == ApiEndpoints.assetRequestCreate
      ? <String, dynamic>{'id': 77}
      : super.written(method, endpoint);
}
