import 'package:nexora/utils/api_endpoints.dart';

import 'asset_assignment_fixtures.dart';
import 'asset_request_fixtures.dart';
import 'asset_setup_fixtures.dart';

const _mine = ApiEndpoints.myAssetReturnBaseUrl;
const _all = ApiEndpoints.allAssetReturnBaseUrl;

Map<String, dynamic> assetReturnRowJson({
  int id = 91,
  String asset = 'Delivery Truck',
  String status = 'Pending',
}) => {
  'pk': id,
  'assignment': assetAssignmentRowJson(asset: asset),
  'reason': 'The job is done',
  'condition': 'Good',
  'status': status,
};

/// A return request as the details endpoints send it. Only the requester's
/// says whether it can be edited.
Map<String, dynamic> assetReturnJson({
  String status = 'Pending',
  bool signatories = false,
}) => {
  'pk': 91,
  'assignment': assetAssignmentJson(),
  'asset_information': {
    'asset_name': 'Delivery Truck',
    'asset_code': 'VEH-0001',
  },
  'reason': 'The job is done',
  'condition': 'One tyre is worn',
  'status': status,
  'signatory_details': {
    if (signatories) '1': [assetRequestSignatoryJson()],
  },
  'signatory_history': {'count': 0, 'results': <dynamic>[]},
  'created_at': '2026-12-08T10:00:00Z',
  'updated_at': '2026-12-08T10:00:00Z',
  'can_edit': status == 'Pending',
};

/// The ERP's return request endpoints, and the asset request ones, which can
/// start a return.
class FakeAssetReturnApi extends FakeAssetRequestApi {
  FakeAssetReturnApi({super.legacy});

  List<Map<String, dynamic>> returns = [
    assetReturnRowJson(),
    assetReturnRowJson(id: 92, asset: 'Excavator', status: 'Approved'),
  ];

  Map<String, dynamic> returnRequest = assetReturnJson();

  static const Map<String, List<Map<String, dynamic>>> _lists = {
    'categories': [
      {'id': 1, 'name': 'Vehicles'},
    ],
    'sub_categories': [
      {'id': 11, 'name': 'Trucks', 'category_name': 'Vehicles'},
    ],
    'assignments': [
      {'pk': 61, 'asset_name': 'Delivery Truck', 'asset_code': 'VEH-0001'},
    ],
  };

  Map<String, dynamic> _returnUtils(Map<String, dynamic> query) => {
    if (legacy || query['static'] == 'true') ...{
      'companies': [
        {'id': otherCompanyId, 'reference_id': 3, 'company_name': 'Other Ltd'},
        {'id': ownCompanyId, 'reference_id': 7, 'company_name': 'Tanvir Ltd'},
      ],
      'status': {
        'PENDING': 'Pending',
        'APPROVED': 'Approved',
        'REJECTED': 'Rejected',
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
    if (endpoint == ApiEndpoints.myAssetReturnUtils ||
        endpoint == ApiEndpoints.allAssetReturnUtils) {
      return _returnUtils(query);
    }
    for (final base in const [_mine, _all]) {
      if (endpoint == ApiEndpoints.assetReturnList(base)) {
        return {
          'count': returns.length,
          'total_pages': 1,
          'current_page': 1,
          'next': null,
          'results': returns,
        };
      }
      if (endpoint == ApiEndpoints.assetReturnDetails(base, '91')) {
        return returnRequest;
      }
    }
    return super.answer(endpoint, query);
  }

  @override
  dynamic written(String method, String endpoint) =>
      endpoint == ApiEndpoints.assetReturnCreate
      ? <String, dynamic>{'pk': 99}
      : super.written(method, endpoint);
}
