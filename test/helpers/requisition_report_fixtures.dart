import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/user_model.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/utils/api_endpoints.dart';

import 'my_advance_fixtures.dart' show FakeAuthProvider;
import 'requisition_fixtures.dart';

/// The ERP's company ids are UUIDs; `reference_id` is the HRM one.
const otherCompanyId = '3f2b8c1e-5a47-4d0e-9c3b-1f6a2e7d4b04';
const ownCompanyId = '9a1d4e72-0c6f-4b8a-a5e3-7d2c9f1b6e05';

/// Signed in to HRM company 7.
class ReportAuthProvider extends FakeAuthProvider {
  @override
  User get currentUser => User(
    id: 'u-1',
    employeeId: '101',
    companyId: 7,
    username: 'tester',
    email: null,
    isStaff: false,
    isEmployee: true,
    isActive: true,
    isVerified: true,
    isSuperUser: false,
    dateJoined: DateTime(2026),
    lastLogin: null,
  );
}

class ReportDownloads extends FakeDownloadManager {
  final List<String> opened = [];

  @override
  Future<void> openRemoteFile({
    required String url,
    required String fileName,
    Map<String, dynamic>? headers,
  }) async => opened.add(url);
}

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

const _project = {
  'key': 'project',
  'label': 'Project',
  'type': 'select',
  'remote': true,
  'lookupPath': 'projects',
  'placeholder': 'All Projects',
};

/// A catalogue in the ERP's shape, with one report using every filter kind
/// and one that can't run without an item.
Map<String, dynamic> requisitionCatalogueJson() => {
  'report_count': 2,
  'groups': [
    {
      'key': 'register',
      'label': 'Registers & Documents',
      'description': 'The requisition record itself.',
      'icon': 'solar:clipboard-list-broken',
      'reports': [
        {
          'slug': 'requisition-register',
          'group': 'register',
          'title': 'Requisition Register',
          'subtitle': 'Project, date and requisition',
          'description': 'Every requisitioned line.',
          'filters': [
            ..._period,
            _project,
            {
              'key': 'cost_center',
              'label': 'Cost Center',
              'type': 'select',
              'source': 'cost_centers',
              'placeholder': 'All Cost Centers',
              'dependsOn': 'project',
            },
            {
              'key': 'item_category',
              'label': 'Item Category',
              'type': 'select',
              'remote': true,
              'lookupPath': 'item-categories',
              'placeholder': 'All Categories',
            },
            {
              'key': 'item_subcategory',
              'label': 'Item Sub-Category',
              'type': 'select',
              'remote': true,
              'lookupPath': 'item-subcategories',
              'placeholder': 'All Sub-Categories',
              'dependsOn': 'item_category',
              'dependsOnParam': 'category',
            },
          ],
        },
        {
          'slug': 'item-history',
          'group': 'register',
          'title': 'Item Requisition History',
          'subtitle': 'One item across every project',
          'description': 'Every line for a single item.',
          'filters': [
            {
              'key': 'item',
              'label': 'Item',
              'type': 'select',
              'remote': true,
              'lookupPath': 'items-hierarchical',
              'placeholder': 'Search items',
              'required': true,
            },
          ],
        },
      ],
    },
  ],
};

Map<String, dynamic> requisitionPreviewJson() => {
  'report': 'Requisition Register',
  'company_name': 'Tanvir Ltd',
  'sub_title': '10 Nov 2026 to 10 Dec 2026',
  'file_name': 'Tanvir_Requisition_Register',
  'sections': [
    {
      'kind': 'breakdown',
      'header': 'Decisions',
      'rows': [
        {'period_label': 'Nov 2026', 'approved': 3, 'rejected': 1},
        {'period_label': 'Dec 2026', 'approved': 2, 'rejected': 0},
      ],
      'columns': [
        {'key': 'period_label', 'label': 'Period', 'fmt': 'text'},
        {'key': 'approved', 'label': 'Approved Count', 'fmt': 'int'},
        {'key': 'rejected', 'label': 'Rejected Count', 'fmt': 'int'},
      ],
      'chart': {
        'kind': 'grouped_bar',
        'label_column': 'period_label',
        'value_column': null,
        'title': 'Approved vs Rejected',
        'series': [
          ['approved', 'Approved'],
          ['rejected', 'Rejected'],
        ],
      },
    },
    {
      'kind': 'table',
      'header': 'Detail',
      'columns': [
        {'key': 'no', 'label': 'Requisition No', 'fmt': 'text'},
      ],
      'rows': [
        {'no': 'REQ-001'},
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

typedef ReportCall = ({String endpoint, Map<String, dynamic> query});

/// The ERP's requisition report endpoints.
class FakeReportApi extends Fake implements ApiService {
  final List<ReportCall> calls = [];

  /// Endpoints that answer 400 with this message.
  final Map<String, String> failures = {};

  List<Map<String, dynamic>> companies = [
    {'id': otherCompanyId, 'reference_id': '6', 'company_name': 'Other Ltd'},
    {'id': ownCompanyId, 'reference_id': '7', 'company_name': 'Tanvir Ltd'},
  ];

  Iterable<Map<String, dynamic>> queriesTo(String endpoint) =>
      calls.where((c) => c.endpoint == endpoint).map((c) => c.query);

  Map<String, dynamic> get lastPreview => queriesTo(
    ApiEndpoints.requisitionReportPreview('requisition-register'),
  ).last;

  /// Two pages of projects; everything else fits on one.
  Map<String, dynamic> _lookup(String path, Map<String, dynamic> query) {
    final page = query['page'] as int;
    final options = switch (path) {
      'projects' => [
        page == 1
            ? {'id': 'RMP', 'label': 'Rampura Tower'}
            : {'id': 'GLS', 'label': 'Gulshan Heights'},
      ],
      'item-categories' => [
        {'id': 'cat-1', 'label': 'Civil'},
        {'id': 'cat-2', 'label': 'Electrical'},
      ],
      'item-subcategories' => [
        {'id': 'sub-1', 'label': 'Cement'},
      ],
      _ => [
        {'id': 'i-1', 'label': 'Civil -> Cement -> OPC', 'name': 'OPC'},
      ],
    };
    final search = (query['search'] as String?)?.toLowerCase();
    return {
      'results': [
        for (final option in options)
          if (search == null || option['label']!.toLowerCase().contains(search))
            option,
      ],
      'next': path == 'projects' && page == 1 && search == null,
    };
  }

  dynamic _answer(String endpoint, Map<String, dynamic> query) {
    if (endpoint == ApiEndpoints.requisitionReportsCatalogue) {
      return requisitionCatalogueJson();
    }
    if (endpoint == ApiEndpoints.requisitionReportsUtils) {
      return {
        'companies': companies,
        'cost_centers': [
          if (query['project'] != null)
            {'id': 'c-1', 'name': 'Civil Works ${query['project']}'},
        ],
      };
    }
    final lookups = ApiEndpoints.requisitionReportLookup('');
    if (endpoint.startsWith(lookups.substring(0, lookups.length - 1))) {
      final path = endpoint.split('/').where((part) => part.isNotEmpty).last;
      return _lookup(path, query);
    }
    return requisitionPreviewJson();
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
