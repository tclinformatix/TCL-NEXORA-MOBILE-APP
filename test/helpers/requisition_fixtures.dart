import 'package:dio/dio.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/services/download_manager.dart';
import 'package:nexora/utils/api_endpoints.dart';

typedef ApiCall = ({
  String method,
  String endpoint,
  Map<String, dynamic>? data,
  Map<String, dynamic> query,
});

/// Records what would have been downloaded.
class FakeDownloadManager extends Fake implements DownloadManager {
  final List<({String url, String fileName})> downloads = [];

  /// Set to make the next downloads fail.
  bool fails = false;

  @override
  Future<DownloadResult> downloadToDownloads({
    required String url,
    required String fileName,
    required MimeType mimeType,
    Map<String, dynamic>? headers,
    int? notificationId,
    void Function(int receivedBytes, int totalBytes)? onProgress,
  }) async {
    if (fails) throw Exception('download failed');
    downloads.add((url: url, fileName: fileName));
    return DownloadResult(fileName: fileName, savedPath: null);
  }
}

/// The ERP's requisition endpoints, answering with its response shapes.
///
/// With [legacy] the utils answer as an ERP without the utils refactor: bare
/// arrays, and the search ignored.
class FakeRequisitionApi extends Fake implements ApiService {
  bool legacy;
  Map<String, dynamic> detail;
  List<Map<String, dynamic>> list;
  List<Map<String, dynamic>> lines;
  Map<String, dynamic> purchaseOrders;
  Map<String, dynamic> materialIssues;
  Map<String, dynamic> stockTransfers;
  List<Map<String, dynamic>> itemHistory;
  Map<String, dynamic> itemHistorySummary;

  /// Replaces the statistics sent with the list.
  Map<String, dynamic>? statistics;
  int totalPages = 1;

  /// Endpoints that answer 400 with this message.
  final Map<String, String> failures = {};

  FakeRequisitionApi({
    this.legacy = false,
    Map<String, dynamic>? detail,
    List<Map<String, dynamic>>? list,
    List<Map<String, dynamic>>? lines,
    Map<String, dynamic>? purchaseOrders,
    Map<String, dynamic>? materialIssues,
    Map<String, dynamic>? stockTransfers,
    List<Map<String, dynamic>>? itemHistory,
    Map<String, dynamic>? itemHistorySummary,
    this.statistics,
  }) : detail = detail ?? requisitionDetailJson(),
       list = list ?? [requisitionJson()],
       lines = lines ?? [requisitionLineJson()],
       purchaseOrders = purchaseOrders ?? purchaseOrdersJson(),
       materialIssues = materialIssues ?? materialIssuesJson(),
       stockTransfers = stockTransfers ?? stockTransfersJson(),
       itemHistory = itemHistory ?? [itemHistoryRowJson()],
       itemHistorySummary = itemHistorySummary ?? itemHistorySummaryJson();

  final List<ApiCall> calls = [];

  Iterable<ApiCall> callsTo(String endpoint) =>
      calls.where((c) => c.endpoint == endpoint);

  static const Map<String, List<Map<String, dynamic>>> utilsLists = {
    'projects': [
      {'project_id': 'p-1', 'project_code': 'RMP', 'project_name': 'Rampura'},
      {'project_id': 'p-2', 'project_code': 'GLS', 'project_name': 'Gulshan'},
    ],
    'employees': [
      {'employee_id': '101', 'employee_full_name': 'Rahim Uddin'},
    ],
    'company_warehouse': [
      {'id': 'w-1', 'code': 'CEN', 'name': 'Central Store'},
    ],
    'warehouse': [
      {'id': 'w-2', 'code': 'SITE', 'name': 'Site Store'},
    ],
    'cost_center': [
      {'id': 'c-1', 'cost_center_name': 'Civil Works'},
    ],
    'unit': [
      {'id': 'u-1', 'name': 'Bag', 'symbol': 'bag'},
    ],
    'project_works': [
      {'project_work_id': 'pw-1', 'project_work_name': 'Foundation'},
    ],
  };

  dynamic _utils(Map<String, dynamic> query) {
    if (query['static'] == 'true') {
      return {
        'requisition_status': {'DRAFT': 'Draft', 'APPROVED': 'Approved'},
        'requisition_priority': {'MEDIUM': 'Medium', 'HIGH': 'High'},
        'companies': [
          {'id': 'co-1', 'reference_id': 1, 'company_name': 'Tanvir Ltd'},
        ],
      };
    }
    return {
      for (final entry in utilsLists.entries)
        if (query[entry.key] == 'true')
          entry.key: legacy
              ? entry.value
              : {
                  'count': entry.value.length,
                  'next': null,
                  'results': entry.value,
                },
    };
  }

  dynamic _answer(String method, String endpoint, Map<String, dynamic> query) {
    final id = detail['id'] as String;
    if (endpoint == ApiEndpoints.requisitionInfoUtils) return _utils(query);
    if (endpoint == ApiEndpoints.requisitionsFetch) {
      return {
        'pagination': {
          'current_page': query['page'] ?? 1,
          'total_pages': totalPages,
        },
        'results': list,
        'statistics': statistics ?? statisticsJson(),
      };
    }
    if (endpoint == ApiEndpoints.requisitionPurchaseOrders(id)) {
      return {'data': purchaseOrders};
    }
    if (endpoint == ApiEndpoints.requisitionMaterialIssues(id)) {
      return {'data': materialIssues};
    }
    if (endpoint == ApiEndpoints.requisitionStockTransfers(id)) {
      return {'data': stockTransfers};
    }
    if (endpoint == ApiEndpoints.requisitionLinesUtils) {
      return {
        'header_type': {'REGULAR': 'Regular', 'EMERGENCY': 'Emergency'},
      };
    }
    if (endpoint == ApiEndpoints.requisitionItemHistory) {
      return {
        'pagination': {
          'current_page': query['page'] ?? 1,
          'total_pages': totalPages,
        },
        'results': itemHistory,
      };
    }
    if (endpoint == ApiEndpoints.requisitionItemHistorySummary) {
      return itemHistorySummary;
    }
    if (endpoint == ApiEndpoints.requisitionQuantityAdjustments(id)) {
      return [
        {
          'id': 'a-1',
          'line_no': 1,
          'item_name': 'Portland Cement',
          'unit_symbol': 'bag',
          'submission_round': 1,
          'requested_quantity': '10.000',
          'previous_quantity': '10.000',
          'new_quantity': '8.000',
          'reason': 'Stock already on site',
          'adjusted_by_name': 'Karim Ahmed',
        },
      ];
    }
    if (endpoint == ApiEndpoints.requisitionHistoryById(id) ||
        endpoint == ApiEndpoints.requisitionLineItemHistoryById('l-1')) {
      return {'history': <dynamic>[], 'total_changes': 0};
    }
    if (endpoint == ApiEndpoints.requisitionFetchById(id)) return detail;
    if (endpoint == ApiEndpoints.requisitionLinesFetchByRequisition(id)) {
      return {'line_items': lines, 'total_amount': '5000.00'};
    }
    if (endpoint == ApiEndpoints.requisitionItemsByType) {
      return [
        {
          'id': 'i-1',
          'name': 'Cement',
          'sku': 'CEM-01',
          'base_uom': {'id': 'u-1', 'name': 'Bag', 'symbol': 'bag'},
          if (query['item_type'] == 'BUDGETED_BOQ_ITEMS') ...{
            'boq_budgeting_line_id': 'bg-1',
            'boq_planned_rate': '480.00',
            'budget_stats': {
              'budget_quantity': '100.000',
              'total_committed_quantity': '60.000',
              'remaining_quantity_on_budget': '40.000',
              'planned_rate': '480.00',
              'unit': 'bag',
            },
          },
        },
      ];
    }
    if (endpoint == ApiEndpoints.requisitionBudgetStatsForItem) {
      return {
        'budget_stats': {
          'budget_quantity': '100.000',
          'total_committed_quantity': '60.000',
          'remaining_quantity_on_budget': '40.000',
          'unit': 'bag',
        },
      };
    }
    if (endpoint == ApiEndpoints.requisitionBoqHeaders) {
      return [
        {'id': 'bh-1', 'code': 'BOQ-1', 'title': 'Civil BOQ'},
      ];
    }
    if (endpoint == ApiEndpoints.requisitionBoqHeaderLineItems) {
      return [
        {'id': 'bl-1', 'item_name': 'Concrete Works'},
      ];
    }
    if (endpoint == ApiEndpoints.requisitionsCreate) return {'id': 'r-new'};
    if (endpoint == ApiEndpoints.requisitionRaiseForPo) {
      return {'id': 'raised-9', 'raise_no': 'RFP-0009'};
    }
    return <String, dynamic>{};
  }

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
      statusCode: failure != null
          ? 400
          : method == 'POST'
          ? 201
          : 200,
      data: failure != null
          ? {'error': failure}
          : _answer(method, endpoint, query ?? const {}),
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
  }) async => _record('POST', endpoint, data, queryParams);

  @override
  Future<Response<dynamic>> patch(
    String endpoint, {
    Map<String, dynamic>? data,
    Map<String, dynamic>? queryParams,
    bool requiresAuth = true,
    BackendSource? backend,
    CancelToken? cancelToken,
  }) async => _record('PATCH', endpoint, data, queryParams);

  @override
  Future<Response<dynamic>> delete(
    String endpoint, {
    Map<String, dynamic>? queryParams,
    bool requiresAuth = true,
    BackendSource? backend,
    CancelToken? cancelToken,
  }) async => _record('DELETE', endpoint, null, queryParams);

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

Map<String, dynamic> statisticsJson() => {
  'total_count': 2,
  'total_amount': '8000.00',
  'status_breakdown': {
    'DRAFT': {'label': 'Draft', 'count': 1, 'total_amount': '5000.00'},
    'APPROVED': {'label': 'Approved', 'count': 1, 'total_amount': '3000.00'},
  },
  'priority_breakdown': {
    'HIGH': {'label': 'High', 'count': 2, 'total_amount': '8000.00'},
  },
  'po_stats': {
    'raised_for_po': {'count': 1, 'total_amount': '3000.00'},
    'not_raised_for_po': {'count': 1, 'total_amount': '5000.00'},
  },
  'project_breakdown': [
    {
      'project_code': 'RMP',
      'project_name': 'Rampura Residential Tower',
      'count': 2,
      'total_amount': '8000.00',
    },
  ],
  'overdue_stats': {
    'count': 1,
    'total_amount': '5000.00',
    'project_breakdown': [
      {
        'project_code': 'RMP',
        'project_name': 'Rampura Residential Tower',
        'count': 1,
        'total_amount': '5000.00',
      },
    ],
  },
};

Map<String, dynamic> _progressJson(Map<String, dynamic> stages) => {
  'line_no': 1,
  'item_name': 'Portland Cement',
  'item_sku': 'CEM-01',
  'requisition_quantity': '10.000',
  ...stages,
};

Map<String, dynamic> purchaseOrdersJson() => {
  'purchase_orders': [
    {
      'purchase_order_id': 'po-1',
      'po_no': 'PO-2026-014',
      'status': 'APPROVED',
      'status_display': 'Approved',
      'expected_delivery_date': '2026-12-28',
      'supplier_name': 'Shah Cement Supply',
      'currency_code': 'BDT',
      'counts_towards_fulfilment': true,
      'ordered_value': '3000.00',
      'lines': [
        {'po_line_no': 1, 'requisition_line_no': 1},
      ],
    },
    {
      'purchase_order_id': 'po-2',
      'po_no': 'PO-2026-019',
      'status': 'DRAFT',
      'status_display': 'Draft',
      'counts_towards_fulfilment': false,
      'ordered_value': '500.00',
      'lines': <dynamic>[],
    },
  ],
  'raised_for_po': [
    {
      'id': 'raised-1',
      'status': 'PENDING',
      'status_display': 'Pending',
      'created_at': '2026-12-05T09:00:00Z',
      'line_item_count': 3,
    },
  ],
  'line_procurement': [
    _progressJson({
      'ordered_quantity': '6.000',
      'order_status': 'PARTIAL',
      'order_status_display': 'Partly Ordered',
      'received_quantity': '0.000',
      'receive_status': 'NOT_RECEIVED',
      'receive_status_display': 'Not Received',
    }),
  ],
  'totals': {'po_count': 2, 'counted_po_count': 1, 'ordered_value': '3000.00'},
};

Map<String, dynamic> materialIssuesJson() => {
  'rows': [
    {
      'material_issue_id': 'mi-1',
      'issue_no': 'MI-2026-007',
      'issue_date': '2026-12-06',
      'status': 'APPROVED',
      'status_display': 'Approved',
      'warehouse_name': 'Central Store',
      'cost_center_name': 'Civil Works',
      'purchase_order_no': 'PO-2026-014',
      'journal_doc_no': 'JV-101',
      'issue_value_base': '2000.00',
      'is_reversed': false,
      'counts_towards_fulfilment': true,
    },
    {
      'material_issue_id': 'mi-2',
      'issue_no': 'MI-2026-008',
      'status': 'APPROVED',
      'status_display': 'Approved',
      'issue_value_base': '100.00',
      'is_reversed': true,
      'counts_towards_fulfilment': false,
    },
  ],
  'line_fulfilment': [
    _progressJson({
      'issued_quantity': '4.000',
      'issue_status': 'PARTIAL',
      'issue_status_display': 'Partly Issued',
    }),
  ],
  'totals': {'total_value': '2000.00'},
};

Map<String, dynamic> stockTransfersJson() => {
  'transfers': [
    {
      'id': 'st-1',
      'transfer_no': 'ST-2026-003',
      'transfer_date': '2026-12-07',
      'status': 'PENDING_APPROVAL',
      'status_display': 'Pending Approval',
      'source_warehouse_name': 'Central Store',
      'destination_warehouse_name': 'Site Store',
      'is_reversed': false,
      'counts_towards_fulfilment': false,
      'served_lines': [
        {'requisition_line_no': 1, 'quantity': '2.000'},
        {'requisition_line_no': 2, 'quantity': '1.500'},
      ],
    },
  ],
  'line_fulfilment': [
    _progressJson({
      'transferred_quantity': '10.000',
      'transfer_status': 'FULL',
      'transfer_status_display': 'Fully Transferred',
    }),
  ],
};

const Map<String, dynamic> noPurchaseOrders = {
  'purchase_orders': <dynamic>[],
  'raised_for_po': <dynamic>[],
  'line_procurement': <dynamic>[],
  'totals': <String, dynamic>{},
};

Map<String, dynamic> itemHistoryRowJson() => {
  'id': 'l-9',
  'requisition': 'r-9',
  'requisition_no': 'REQ-2026-009',
  'project_name': 'Rampura Residential Tower',
  'project_work_name': 'Foundation',
  'boq_title': 'Civil BOQ',
  'budget_title': 'Cement Budget',
  'requisition_quantity': '25.000',
  'unit_price': '480.00',
  'unit_symbol': 'bag',
  'line_total': '12000.00',
  'requisition_status': 'Approved',
  'requisition_status_code': 'APPROVED',
  'requisition_created_at': '2026-11-02T10:00:00Z',
};

Map<String, dynamic> itemHistorySummaryJson() => {
  'summary': {
    'item_name': 'Portland Cement',
    'unit_symbol': 'bag',
    'total_quantity': '35.000',
    'total_amount': '17000.00',
    'requisition_count': 2,
    'by_status': [
      {
        'status': 'APPROVED',
        'label': 'Approved',
        'count': 1,
        'quantity': '25.000',
        'amount': '12000.00',
      },
    ],
    'by_project_work': [
      {
        'project_work_id': 'pw-1',
        'name': 'Foundation',
        'count': 1,
        'quantity': '25.000',
        'amount': '12000.00',
      },
    ],
  },
  'facets': {
    'statuses': [
      {'value': 'APPROVED', 'label': 'Approved'},
    ],
    'project_works': [
      {'value': 'pw-1', 'label': 'Foundation'},
    ],
    'boq_items': <dynamic>[],
    'budget_items': <dynamic>[],
  },
};

Map<String, dynamic> requisitionJson({
  String id = 'r-1',
  String number = 'REQ-2026-001',
  String status = 'DRAFT',
  bool canRaise = false,
}) => {
  'id': id,
  'requisition_no': number,
  'description': 'Cement for the foundation pour',
  'project_code': 'RMP',
  'project_name': 'Rampura Residential Tower',
  'priority': 'HIGH',
  'priority_display': 'High',
  'requisition_status': status,
  'status_display': status == 'DRAFT' ? 'Draft' : 'Approved',
  'required_by_date': '2026-12-20',
  'requested_by_name': 'Rahim Uddin',
  'created_at': '2026-12-01T10:00:00Z',
  'total_amount': '5000.00',
  'raised_for_purchase_order': false,
  'purchase_order_nos': <String>[],
  'line_item_count': 1,
  'can_raise_for_po': {'can': canRaise, 'reason': null},
  'fulfilment_status': 'NOT_STARTED',
};

Map<String, dynamic> requisitionDetailJson({
  String status = 'DRAFT',
  bool canRaise = false,
  bool canAdjust = false,
}) {
  final draft = status == 'DRAFT';
  return {
    ...requisitionJson(status: status, canRaise: canRaise),
    'company_id': 'co-1',
    'project': 'p-1',
    'cost_center': 'c-1',
    'cost_center_name': 'Civil Works',
    'from_store': null,
    'to_store': 'w-2',
    'to_store_name': 'Site Store',
    'to_store_code': 'SITE',
    'created_by_name': 'Karim Ahmed',
    'total_quantity': '10.000',
    'can_edit': draft,
    'can_delete': draft,
    'can_submit': draft,
    'can_reopen': false,
    'can_adjust_quantities': canAdjust,
    'quantity_adjustment_count': 0,
    'signatory_details': <String, dynamic>{},
    'budget_summary': {
      'total_line_items': 1,
      'items_with_budget': 0,
      'items_without_budget': 1,
      'over_budget_items_count': 0,
    },
  };
}

Map<String, dynamic> requisitionLineJson({
  String id = 'l-1',
  int number = 1,
  String name = 'Portland Cement',
  String sku = 'CEM-01',
  bool inSummary = false,
}) => {
  'id': id,
  'line_no': number,
  'requisition_item': 'i-$number',
  'item_name': name,
  'item_sku': sku,
  'can_add_to_summary': !inSummary,
  'item_category': 'Building Materials',
  'requisition_item_type': 'GENERAL_ITEMS',
  'item_type_display': 'General Items',
  'requisition_quantity': '10.000',
  'requested_quantity': null,
  'unit': 'u-1',
  'unit_symbol': 'bag',
  'unit_price': '500.00',
  'line_total': '5000.00',
};
