import 'package:dio/dio.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/utils/api_endpoints.dart';

import 'requisition_fixtures.dart';

Map<String, dynamic> dailyLineJson({
  required int id,
  String headerType = 'FUEL',
  String requisitionPk = 'r-1',
  String requisitionNo = 'REQ-2026-001',
  String? item = 'Diesel',
  String? description,
  String? unit = 'ltr',
  String requested = '100.000',
  String? staged,
  String unitPrice = '110.000',
  String lineTotal = '11000.000',
  String amount = '11000.000',
  String paid = '0.000',
  String? due,
  String approved = '0.000',
  String? remarks,
}) {
  final onSheet = staged ?? requested;
  return {
    'id': id,
    'summary_header': 1,
    'header_type': headerType,
    'requisition_line': id + 100,
    'requisition_pk': requisitionPk,
    'requistion_no': requisitionNo,
    'description': description,
    'item_name': item,
    'unit_name': unit,
    'requisition_quantity': requested,
    'staged_quantity': onSheet,
    'effective_staged_quantity': onSheet,
    'unit_price': unitPrice,
    'line_total': lineTotal,
    'is_partial': double.parse(onSheet) < double.parse(requested),
    'amount': amount,
    'paid': paid,
    'due': due ?? '${double.parse(amount) - double.parse(paid)}',
    'approved_amount': approved,
    'remarks': remarks,
  };
}

/// Two projects: diesel and a partly staged cement line in Rampura, and an
/// unpriced overhead line in Gulshan. 14,800 in all, 1,000 of it paid.
List<Map<String, dynamic>> dailySheetJson() => [
  {
    'project_id': 'p-1',
    'project_name': 'Rampura Tower',
    'header_types': [
      {
        'header_type': 'FUEL',
        'header_type_display': 'Fuel',
        'line_items': [
          dailyLineJson(
            id: 1,
            paid: '1000.000',
            approved: '9000.000',
            description: 'Generator diesel',
            remarks: 'Urgent delivery',
          ),
        ],
      },
      {
        'header_type': 'BOQ_ITEM',
        'header_type_display': 'BOQ Item',
        'line_items': [
          dailyLineJson(
            id: 2,
            headerType: 'BOQ_ITEM',
            requisitionPk: 'r-2',
            requisitionNo: 'REQ-2026-002',
            item: 'Portland Cement',
            unit: 'bag',
            requested: '10.000',
            staged: '6.000',
            unitPrice: '500.000',
            lineTotal: '5000.000',
            amount: '3000.000',
          ),
        ],
      },
    ],
  },
  {
    'project_id': 'p-2',
    'project_name': 'Gulshan Heights',
    'header_types': [
      {
        'header_type': 'OVERHEAD',
        'header_type_display': 'Overhead',
        'line_items': [
          dailyLineJson(
            id: 3,
            headerType: 'OVERHEAD',
            requisitionPk: 'r-3',
            requisitionNo: 'REQ-2026-003',
            item: null,
            unit: null,
            requested: '1.000',
            unitPrice: '0.000',
            lineTotal: '800.000',
            amount: '800.000',
          ),
        ],
      },
    ],
  },
];

/// The ERP's daily site endpoints over a sheet that deletes and edits change,
/// plus everything [FakeRequisitionApi] answers.
class FakeDailySiteApi extends FakeRequisitionApi {
  List<Map<String, dynamic>> sheet;

  /// Utils flags (`projects`, `requisitions`, `requisition_lines`, `static`)
  /// that answer 500.
  final Set<String> failingUtils = {};

  /// Utils lists come one row to a page.
  bool paged = false;

  /// Answers the static utils with no company.
  bool noCompanies = false;

  FakeDailySiteApi({super.legacy, List<Map<String, dynamic>>? sheet})
    : sheet = sheet ?? dailySheetJson();

  Iterable<Map<String, dynamic>> get _lines => [
    for (final project in sheet)
      for (final section in project['header_types'] as List)
        ...((section as Map)['line_items'] as List)
            .cast<Map<String, dynamic>>(),
  ];

  void _remove(Set<String> ids) {
    for (final project in sheet) {
      final sections = project['header_types'] as List;
      for (final section in sections) {
        ((section as Map)['line_items'] as List).removeWhere(
          (l) => ids.contains('${(l as Map)['id']}'),
        );
      }
      sections.removeWhere((s) => ((s as Map)['line_items'] as List).isEmpty);
    }
    sheet.removeWhere((p) => (p['header_types'] as List).isEmpty);
  }

  dynamic _block(
    String key,
    List<Map<String, dynamic>> rows,
    Map<String, dynamic> query,
  ) {
    if (legacy) return rows;
    final page = int.parse('${query['${key}_page'] ?? 1}');
    final more = paged && page < rows.length;
    return {
      'count': rows.length,
      'next': more
          ? 'https://erp.test/utils/?$key=true&${key}_page=${page + 1}'
          : null,
      'results': paged ? [rows[page - 1]] : rows,
    };
  }

  dynamic _dailyUtils(Map<String, dynamic> query) {
    if (query['static'] == 'true') {
      return {
        'companies': [
          if (!noCompanies)
            {'id': 'co-1', 'reference_id': 1, 'company_name': 'Tanvir Ltd'},
        ],
        'header_type': {
          'FUEL': 'Fuel',
          'BOQ_ITEM': 'BOQ Item',
          'OVERHEAD': 'Overhead',
        },
      };
    }
    return {
      if (query['projects'] == 'true')
        'projects': _block(
          'projects',
          FakeRequisitionApi.utilsLists['projects']!,
          query,
        ),
      if (query['requisitions'] == 'true')
        'requisitions': _block('requisitions', [
          {'id': 'r-1', 'requisition_no': 'REQ-2026-001'},
          {'id': 'r-2', 'requisition_no': 'REQ-2026-002'},
        ], query),
      if (query['requisition_lines'] == 'true')
        'requisition_lines': [
          {
            'id': 11,
            'line_no': 1,
            'requisition_item': 'Portland Cement',
            'amount': '5000.000',
          },
        ],
    };
  }

  dynamic _daily(
    String method,
    String endpoint,
    Map<String, dynamic>? data,
    Map<String, dynamic> query,
  ) {
    if (endpoint == ApiEndpoints.dailySiteUtils) return _dailyUtils(query);
    if (endpoint == ApiEndpoints.dailySiteLines) {
      return {'data': sheet, 'grand_total': <String, dynamic>{}};
    }
    if (endpoint == ApiEndpoints.dailySiteBulkDelete) {
      final ids = (data!['ids'] as List).map((id) => '$id').toSet();
      _remove(ids);
      return {'deleted': ids.length, 'deleted_ids': data['ids']};
    }
    for (final line in _lines.toList()) {
      final id = '${line['id']}';
      if (endpoint == ApiEndpoints.dailySiteLineDelete(id)) {
        _remove({id});
        return {'success': 'deleted'};
      }
      if (endpoint == ApiEndpoints.dailySiteLineUpdate(id)) {
        line['paid'] = '${data!['paid']}';
        line['remarks'] = data['remarks'];
        return line;
      }
      if (endpoint == ApiEndpoints.dailySiteLineHistory(id)) {
        return {
          'total_changes': 1,
          'history': [
            {
              'id': 'h-1',
              'timestamp': '2026-12-10T09:30:00+06:00',
              'action': 'CREATE',
              'action_type': 'Create',
              'performed_by': 'Karim Ahmed',
              'summary': 'Summary line item created',
              'changes_made': <dynamic>[],
              'changes_count': 0,
            },
          ],
        };
      }
    }
    return <String, dynamic>{};
  }

  /// Null for endpoints that are not the daily site's.
  Response<dynamic>? _handle(
    String method,
    String endpoint,
    Map<String, dynamic>? data,
    Map<String, dynamic> query,
  ) {
    if (endpoint != ApiEndpoints.dailySiteUtils &&
        !endpoint.startsWith(ApiEndpoints.dailySiteBaseUrl)) {
      return null;
    }
    calls.add((method: method, endpoint: endpoint, data: data, query: query));
    var failure = failures[endpoint];
    if (endpoint == ApiEndpoints.dailySiteUtils &&
        failingUtils.any((flag) => query[flag] == 'true')) {
      failure = 'Utils unavailable';
    }
    return Response<dynamic>(
      requestOptions: RequestOptions(path: endpoint),
      statusCode: failure != null ? 400 : 200,
      data: failure != null
          ? {'error': failure}
          : _daily(method, endpoint, data, query),
    );
  }

  @override
  Future<Response<dynamic>> get(
    String endpoint, {
    Map<String, dynamic>? queryParams,
    bool requiresAuth = true,
    BackendSource? backend,
    CancelToken? cancelToken,
  }) async =>
      _handle('GET', endpoint, null, queryParams ?? const {}) ??
      await super.get(endpoint, queryParams: queryParams);

  @override
  Future<Response<dynamic>> post(
    String endpoint, {
    Map<String, dynamic>? data,
    Map<String, dynamic>? queryParams,
    bool requiresAuth = false,
    BackendSource? backend,
    CancelToken? cancelToken,
  }) async =>
      _handle('POST', endpoint, data, queryParams ?? const {}) ??
      await super.post(endpoint, data: data, queryParams: queryParams);

  @override
  Future<Response<dynamic>> patch(
    String endpoint, {
    Map<String, dynamic>? data,
    Map<String, dynamic>? queryParams,
    bool requiresAuth = true,
    BackendSource? backend,
    CancelToken? cancelToken,
  }) async =>
      _handle('PATCH', endpoint, data, queryParams ?? const {}) ??
      await super.patch(endpoint, data: data, queryParams: queryParams);

  @override
  Future<Response<dynamic>> delete(
    String endpoint, {
    Map<String, dynamic>? queryParams,
    bool requiresAuth = true,
    BackendSource? backend,
    CancelToken? cancelToken,
  }) async =>
      _handle('DELETE', endpoint, null, queryParams ?? const {}) ??
      await super.delete(endpoint, queryParams: queryParams);
}
