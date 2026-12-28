import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/utils/api_endpoints.dart';

import 'requisition_report_fixtures.dart';

const _period = [
  {
    'key': 'date_from',
    'label': 'From Date',
    'type': 'date',
    'default': '2026-11-10',
  },
  {
    'key': 'date_to',
    'label': 'To Date',
    'type': 'date',
    'default': '2026-12-10',
  },
];

/// The catalogue in the ERP's shape: two groups, a report with every kind of
/// filter the procurement reports use (including the ones that take several
/// values) and one that can't run without a vendor.
Map<String, dynamic> procurementCatalogueJson() => {
  'report_count': 3,
  'groups': [
    {
      'key': 'vendor',
      'label': 'Vendors & Payables',
      'description': 'What is owed, to whom.',
      'icon': 'solar:wallet-bold',
      'reports': [
        {
          'slug': 'vendor-statement',
          'group': 'vendor',
          'title': 'Vendor Statement',
          'subtitle': 'Bills, payments and balance by vendor',
          'description': 'A vendor account over a period.',
          'filters': [
            ..._period,
            {
              'key': 'vendors',
              'label': 'Vendors',
              'type': 'multiselect',
              'source': 'vendor_options',
              'placeholder': 'All Vendors',
            },
            {
              'key': 'projects',
              'label': 'Projects',
              'type': 'multiselect',
              'source': 'project_options',
              'placeholder': 'All Projects',
            },
            {
              'key': 'bill_status',
              'label': 'Bill Status',
              'type': 'select',
              'source': 'bill_statuses',
              'placeholder': 'All Statuses',
            },
            {
              'key': 'search',
              'label': 'Search',
              'type': 'text',
              'placeholder': 'Bill / invoice / PO no',
            },
            {
              'key': 'include_in_flight',
              'label': 'Include bills in flight',
              'type': 'boolean',
              'default': false,
            },
          ],
        },
        {
          'slug': 'delivery-bill-statement',
          'group': 'vendor',
          'title': 'Delivery & Bill Statement',
          'subtitle': 'One vendor, delivery against bill',
          'description': 'Challans and the bills they became.',
          'filters': [
            {
              'key': 'vendor',
              'label': 'Vendor',
              'type': 'select',
              'remote': true,
              'lookupPath': 'vendors',
              'placeholder': 'Search vendors',
              'required': true,
            },
          ],
        },
      ],
    },
    {
      'key': 'analysis',
      'label': 'Spend & Analysis',
      'description': 'Where the money goes.',
      'icon': 'solar:chart-bold',
      'reports': [
        {
          'slug': 'spend-analysis',
          'group': 'analysis',
          'title': 'Spend Analysis',
          'subtitle': 'By vendor, category or month',
          'description': 'Spend broken down.',
          'filters': [
            ..._period,
            {
              'key': 'group_by',
              'label': 'Group By',
              'type': 'select',
              'source': 'group_by_options',
              'placeholder': 'Vendor',
            },
          ],
        },
      ],
    },
  ],
};

Map<String, dynamic> procurementPreviewJson() => {
  'report': 'Vendor Statement',
  'company_name': 'Tanvir Ltd',
  'sub_title': '10 Nov 2026 to 10 Dec 2026',
  'file_name': 'Tanvir_Vendor_Statement',
  'sections': [
    {
      'kind': 'cards',
      'header': 'Summary',
      'items': [
        {'label': 'Billed', 'value': 125000, 'fmt': 'money'},
        {'label': 'Paid', 'value': 80000, 'fmt': 'money'},
      ],
    },
    {
      'kind': 'table',
      'header': 'Statement',
      'columns': [
        {'key': 'bill_no', 'label': 'Bill No', 'fmt': 'text'},
      ],
      'rows': [
        {'bill_no': 'VB-0001'},
      ],
      'serial': true,
    },
  ],
  'page': 1,
  'page_size': 20,
  'total_count': 1,
  'total_pages': 1,
  'has_next': false,
};

/// The ERP's procurement report endpoints.
class FakeProcurementReportApi extends Fake implements ApiService {
  final List<ReportCall> calls = [];

  /// Endpoints that answer 400 with this message.
  final Map<String, String> failures = {};

  Iterable<Map<String, dynamic>> queriesTo(String endpoint) =>
      calls.where((c) => c.endpoint == endpoint).map((c) => c.query);

  Map<String, dynamic> get lastPreview =>
      queriesTo(ApiEndpoints.procurementReportPreview('vendor-statement')).last;

  dynamic _answer(String endpoint, Map<String, dynamic> query) {
    if (endpoint == ApiEndpoints.procurementReportsCatalogue) {
      return procurementCatalogueJson();
    }
    if (endpoint == ApiEndpoints.procurementReportsUtils) {
      return {
        'companies': [
          {
            'id': otherCompanyId,
            'reference_id': '6',
            'company_name': 'Other Ltd',
          },
          {
            'id': ownCompanyId,
            'reference_id': '7',
            'company_name': 'Tanvir Ltd',
          },
        ],
        'vendor_options': [
          {'id': 'v-1', 'name': 'Shah Cement Supply'},
          {'id': 'v-2', 'name': 'Acme Traders'},
          {'id': 'v-3', 'name': 'Rahman Hardware'},
        ],
        'project_options': [
          {'id': 'p-1', 'name': 'Rampura Tower'},
          {'id': 'p-2', 'name': 'Gulshan Heights'},
        ],
        'bill_statuses': [
          {'id': 'POSTED', 'name': 'Posted'},
          {'id': 'DRAFT', 'name': 'Draft'},
        ],
        'group_by_options': [
          {'id': 'vendor', 'name': 'Vendor'},
          {'id': 'month', 'name': 'Month'},
        ],
      };
    }
    final lookups = ApiEndpoints.procurementReportLookup('');
    if (endpoint.startsWith(lookups.substring(0, lookups.length - 1))) {
      return {
        'results': [
          {'id': 'v-1', 'label': 'Shah Cement Supply'},
        ],
        'next': false,
      };
    }
    return procurementPreviewJson();
  }

  @override
  Future<Response<dynamic>> get(
    String endpoint, {
    Map<String, dynamic>? queryParams,
    bool requiresAuth = true,
    BackendSource? backend,
    CancelToken? cancelToken,
  }) async {
    expect(backend, BackendSource.erp);
    final query = queryParams ?? const <String, dynamic>{};
    calls.add((endpoint: endpoint, query: query));
    final failure = failures[endpoint];
    return Response<dynamic>(
      requestOptions: RequestOptions(path: endpoint),
      statusCode: failure == null ? 200 : 400,
      data: failure == null ? _answer(endpoint, query) : {'error': failure},
    );
  }

  @override
  dynamic safeDecode(dynamic data) => data;

  @override
  String? extractMessage(dynamic decoded) =>
      decoded is Map ? decoded['error'] as String? : null;

  @override
  String absoluteUrl({
    required BackendSource backend,
    required String endpoint,
  }) => 'https://erp.test$endpoint';
}
