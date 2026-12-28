import 'package:dio/dio.dart' show CancelToken;
import '../../models/audit_history_models.dart';
import '../../models/requisitionManagement/daily_site_models.dart';
import '../../models/requisitionManagement/requisition_models.dart';
import '../../models/requisitionManagement/requisition_utils_models.dart';
import '../../models/requisitionManagement/summarizer_models.dart';
import '../../models/utils_company_model.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';

class RequisitionRepository {
  final ApiService _apiService;
  final BackendSource backend;

  RequisitionRepository({
    required ApiService apiService,
    this.backend = BackendSource.erp,
  }) : _apiService = apiService;

  /// The decoded body of a 2xx response; anything else throws.
  dynamic _decode(dynamic response) {
    final decoded = _apiService.safeDecode(response.data);
    final status = response.statusCode as int?;
    if (status != null && status >= 200 && status < 300) return decoded;
    throw ApiException(
      statusCode: status,
      message: _apiService.extractMessage(decoded),
      details: decoded,
    );
  }

  Future<dynamic> _get(
    String endpoint, [
    Map<String, dynamic>? params,
    CancelToken? cancelToken,
  ]) async => _decode(
    await _apiService.get(
      endpoint,
      queryParams: params,
      requiresAuth: true,
      backend: backend,
      cancelToken: cancelToken,
    ),
  );

  Future<dynamic> _post(String endpoint, [Map<String, dynamic>? data]) async =>
      _decode(
        await _apiService.post(
          endpoint,
          data: data,
          requiresAuth: true,
          backend: backend,
        ),
      );

  static Map<String, dynamic> _map(dynamic value) =>
      value is Map ? Map<String, dynamic>.from(value) : const {};

  /// The messages of a response's `warnings`, which never block the action.
  static List<String> _warnings(dynamic decoded) =>
      (_map(decoded)['warnings'] as List? ?? const [])
          .map((w) => _map(w)['message']?.toString())
          .nonNulls
          .toList(growable: false);

  // ── Utils ─────────────────────────────────────────────────────────────────

  /// Choices and the user's companies.
  Future<RequisitionStaticUtils> fetchStaticUtils() async =>
      RequisitionStaticUtils.fromJson(
        _map(await _get(ApiEndpoints.requisitionInfoUtils, {'static': 'true'})),
      );

  /// Several utils lists in one call: the first page of each of [keys]
  /// (`unit`, `projects`, `employees`, `company_warehouse`, `warehouse`,
  /// `cost_center`, `project_works`). The last two need [projectCode].
  Future<Map<String, dynamic>> fetchUtilsBlocks({
    required String companyId,
    required List<String> keys,
    String? projectCode,
  }) async => _map(
    await _get(ApiEndpoints.requisitionInfoUtils, {
      'company_id': companyId,
      'project_code': ?projectCode,
      for (final key in keys) key: 'true',
    }),
  );

  /// One page of one utils list, for its search box and "Load More".
  Future<UtilsPaginatedList<T>> fetchUtilsPage<T extends RequisitionOption>({
    required String companyId,
    required String key,
    required T Function(Map<String, dynamic>) parse,
    String? projectCode,
    String? search,
    Map<String, dynamic>? pageParams,
    String endpoint = ApiEndpoints.requisitionInfoUtils,
  }) async {
    final decoded = _map(
      await _get(endpoint, {
        'company_id': companyId,
        'project_code': ?projectCode,
        key: 'true',
        '${key}_search': ?search,
        ...?pageParams,
      }),
    );
    final page = requisitionUtilsPage(decoded[key], parse);
    if (decoded[key] is! List || search == null) return page;

    // An ERP without the utils refactor ignores the search and sends the
    // whole list, so it is narrowed here.
    final needle = search.toLowerCase();
    final matches = page.results
        .where((o) => o.label.toLowerCase().contains(needle))
        .toList(growable: false);
    return UtilsPaginatedList<T>(
      count: matches.length,
      next: null,
      results: matches,
    );
  }

  // ── Line item pickers (plain arrays, not utils blocks) ────────────────────

  Future<List<T>> _options<T>(
    String endpoint,
    Map<String, dynamic> params,
    T Function(Map<String, dynamic>) parse,
  ) async {
    final decoded = await _get(endpoint, params);
    if (decoded is! List) return const [];
    return decoded
        .whereType<Map>()
        .map((e) => parse(Map<String, dynamic>.from(e)))
        .toList(growable: false);
  }

  Future<List<RequisitionOption>> fetchBoqHeaders(String projectWorkId) =>
      _options(ApiEndpoints.requisitionBoqHeaders, {
        'project_work_id': projectWorkId,
      }, RequisitionOption.boqHeader);

  Future<List<RequisitionOption>> fetchBoqLines(String boqHeaderId) => _options(
    ApiEndpoints.requisitionBoqHeaderLineItems,
    {'boq_header_id': boqHeaderId},
    RequisitionOption.boqLine,
  );

  /// Budgeted items need the BOQ line they are budgeted under; general items
  /// are the company's whole inventory.
  Future<List<RequisitionItemOption>> fetchItems({
    required String itemType,
    String? boqLineId,
  }) => _options(ApiEndpoints.requisitionItemsByType, {
    'item_type': itemType,
    'boq_header_line_item': ?boqLineId,
  }, RequisitionItemOption.fromJson);

  /// Null when the project work has no approved budget line for the item.
  Future<RequisitionBudgetStats?> fetchBudgetStats({
    required String projectWorkId,
    required String itemId,
  }) async {
    final stats = _map(
      await _get(ApiEndpoints.requisitionBudgetStatsForItem, {
        'project_work_id': projectWorkId,
        'item_id': itemId,
      }),
    )['budget_stats'];
    return stats is Map ? RequisitionBudgetStats.fromJson(_map(stats)) : null;
  }

  // ── Requisitions ──────────────────────────────────────────────────────────

  Future<RequisitionListResponse> fetchRequisitions({
    String? project,
    String? status,
    String? priority,
    String? createdBy,
    String? dateFrom,
    String? dateTo,
    bool? raisedForPo,
    String? approvalDateFrom,
    String? approvalDateTo,
    String? search,
    int? page,
    required int pageSize,
    CancelToken? cancelToken,
  }) async => RequisitionListResponse.fromJson(
    _map(
      await _get(ApiEndpoints.requisitionsFetch, {
        'page_size': pageSize,
        'project': ?project,
        'status': ?status,
        'priority': ?priority,
        'created_by': ?createdBy,
        'date_from': ?dateFrom,
        'date_to': ?dateTo,
        'raised_for_po': ?raisedForPo?.toString(),
        'approval_date_from': ?approvalDateFrom,
        'approval_date_to': ?approvalDateTo,
        'search': ?search,
        'page': ?page,
      }, cancelToken),
    ),
  );

  Future<RequisitionDetail> fetchRequisition(String id) async =>
      RequisitionDetail.fromJson(
        _map(await _get(ApiEndpoints.requisitionFetchById(id))),
      );

  /// Returns the new requisition's id.
  Future<String> createRequisition(Map<String, dynamic> data) async =>
      _map(await _post(ApiEndpoints.requisitionsCreate, data))['id'].toString();

  Future<void> updateRequisition(String id, Map<String, dynamic> data) async {
    _decode(
      await _apiService.patch(
        ApiEndpoints.requisitionUpdate(id),
        data: data,
        requiresAuth: true,
        backend: backend,
      ),
    );
  }

  Future<void> deleteRequisition(String id) async {
    _decode(
      await _apiService.delete(
        ApiEndpoints.requisitionDelete(id),
        requiresAuth: true,
        backend: backend,
      ),
    );
  }

  /// Returns the budget warnings the submission raised, if any.
  Future<List<String>> submitRequisition(String id) async =>
      _warnings(await _post(ApiEndpoints.requisitionSubmit(id)));

  /// REJECTED → DRAFT.
  Future<void> reopenRequisition(String id) async {
    await _post(ApiEndpoints.requisitionReopen(id));
  }

  /// A signatory lowering quantities. [quantities] is by line id.
  Future<List<String>> adjustQuantities({
    required String id,
    required Map<String, double> quantities,
    required String reason,
  }) async => _warnings(
    await _post(ApiEndpoints.requisitionAdjustQuantities(id), {
      'reason': reason,
      'lines': [
        for (final entry in quantities.entries)
          {'line_id': entry.key, 'quantity': entry.value},
      ],
    }),
  );

  Future<List<RequisitionQuantityAdjustment>> fetchQuantityAdjustments(
    String id,
  ) => _options(
    ApiEndpoints.requisitionQuantityAdjustments(id),
    const {},
    RequisitionQuantityAdjustment.fromJson,
  );

  /// All of the requisition's lines when [lineItemIds] is null. Answers the
  /// id of the raised requisition the server made, when it says.
  Future<String?> raiseForPo({
    required String requisitionId,
    List<String>? lineItemIds,
    required String remarks,
  }) async {
    final answer = await _post(ApiEndpoints.requisitionRaiseForPo, {
      'requisition_id': requisitionId,
      'raise_entire': lineItemIds == null,
      'line_item_ids': lineItemIds ?? const <String>[],
      'remarks': remarks,
    });
    final id = _map(answer)['id']?.toString() ?? '';
    return id.isEmpty ? null : id;
  }

  // ── Line items ────────────────────────────────────────────────────────────

  Future<RequisitionLines> fetchLines(String requisitionId) async =>
      RequisitionLines.fromJson(
        _map(
          await _get(
            ApiEndpoints.requisitionLinesFetchByRequisition(requisitionId),
          ),
        ),
      );

  Future<List<String>> createLine(Map<String, dynamic> data) async =>
      _warnings(await _post(ApiEndpoints.requisitionLineItemCreate, data));

  Future<List<String>> updateLine(String id, Map<String, dynamic> data) async =>
      _warnings(
        _decode(
          await _apiService.patch(
            ApiEndpoints.requisitionLineItemUpdate(id),
            data: data,
            requiresAuth: true,
            backend: backend,
          ),
        ),
      );

  Future<void> deleteLine(String id) async {
    _decode(
      await _apiService.delete(
        ApiEndpoints.requisitionLineItemDelete(id),
        requiresAuth: true,
        backend: backend,
      ),
    );
  }

  /// Re-reads each draft line's budget figures from the current commitments.
  Future<void> refreshBudget(String requisitionId) async {
    await _post(ApiEndpoints.requisitionRefreshBudget(requisitionId));
  }

  // ── Today's summary ───────────────────────────────────────────────────────

  /// The kinds of entry a line can join today's summary as, value → label.
  Future<Map<String, String>> fetchSummaryHeaderTypes() async {
    final types = _map(
      await _get(ApiEndpoints.requisitionLinesUtils, {'static': 'true'}),
    )['header_type'];
    return {
      for (final entry in _map(types).entries)
        entry.key: entry.value.toString(),
    };
  }

  Future<void> addToSummary({
    required List<String> lineIds,
    required String headerType,
  }) async {
    await _post(ApiEndpoints.requisitionLinesAddToToday, {
      'requisition_lines': lineIds,
      'header_type': headerType,
    });
  }

  // ── Daily site requisitions ───────────────────────────────────────────────

  /// Header types and the user's companies.
  Future<DailySiteStaticUtils> fetchDailySiteStaticUtils() async =>
      DailySiteStaticUtils.fromJson(
        _map(await _get(ApiEndpoints.dailySiteUtils, {'static': 'true'})),
      );

  /// The lines of one requisition that could go on today's sheet.
  Future<List<DailySiteLineOption>> fetchDailySiteLineOptions({
    required String companyId,
    required String projectCode,
    required String requisitionId,
  }) async {
    final decoded = _map(
      await _get(ApiEndpoints.dailySiteUtils, {
        'company_id': companyId,
        'project_code': projectCode,
        'requisition_id': requisitionId,
        'requisition_lines': 'true',
      }),
    )['requisition_lines'];
    if (decoded is! List) return const [];
    return decoded
        .whereType<Map>()
        .map((e) => DailySiteLineOption.fromJson(Map<String, dynamic>.from(e)))
        .toList(growable: false);
  }

  /// One day's sheet of a company, grouped by project and header type.
  /// [filters] holds any of `project_id` (a project code), `header_type` and
  /// `search`.
  Future<List<DailySiteProject>> fetchDailySite({
    required String companyId,
    required String date,
    Map<String, String> filters = const {},
  }) async => dailySiteProjects(
    await _get(ApiEndpoints.dailySiteLines, {
      'company_id': companyId,
      'date': date,
      ...filters,
    }),
  );

  /// Puts a requisition line on today's sheet.
  Future<void> createDailySiteLine(Map<String, dynamic> data) async {
    await _post(ApiEndpoints.dailySiteLineCreate, data);
  }

  Future<void> updateDailySiteLine(String id, Map<String, dynamic> data) async {
    _decode(
      await _apiService.patch(
        ApiEndpoints.dailySiteLineUpdate(id),
        data: data,
        requiresAuth: true,
        backend: backend,
      ),
    );
  }

  Future<void> deleteDailySiteLine(String id) async {
    _decode(
      await _apiService.delete(
        ApiEndpoints.dailySiteLineDelete(id),
        requiresAuth: true,
        backend: backend,
      ),
    );
  }

  /// All or nothing. Returns how many lines went.
  Future<int> deleteDailySiteLines(List<String> ids) async {
    final deleted = _map(
      await _post(ApiEndpoints.dailySiteBulkDelete, {
        'ids': [for (final id in ids) int.tryParse(id) ?? id],
      }),
    )['deleted'];
    return deleted is int ? deleted : ids.length;
  }

  Future<AuditHistoryByIdResponse<Object>> fetchDailySiteLineHistory(
    String id,
  ) async => AuditHistoryByIdResponse<Object>.fromJson(
    json: _map(await _get(ApiEndpoints.dailySiteLineHistory(id))),
    moduleDataParser: (json) => json,
  );

  /// [format] is `pdf`, `excel` or `image`. One project when [projectCode] is
  /// given, else every project with lines on [date].
  String dailySiteExportUrl({
    required String format,
    required String date,
    String? projectCode,
  }) => _apiService.absoluteUrl(
    backend: backend,
    endpoint: Uri(
      path: ApiEndpoints.dailySiteExport(format),
      queryParameters: {'date': date, 'project_code': ?projectCode},
    ).toString(),
  );

  // ── Requisition summarizer (top sheet) ────────────────────────────────────

  Future<List<UtilsCompanyModel>> fetchSummarizerCompanies() async {
    final companies = _map(
      await _get(ApiEndpoints.summarizerUtils, {'static': 'true'}),
    )['companies'];
    if (companies is! List) return const [];
    return companies
        .whereType<Map>()
        .map((e) => UtilsCompanyModel.fromJson(Map<String, dynamic>.from(e)))
        .toList(growable: false);
  }

  Future<TopSheet> fetchTopSheet({
    required String companyId,
    required String date,
    String? search,
  }) async => TopSheet.fromJson(
    _map(
      await _get(ApiEndpoints.topSheetList, {
        'company_id': companyId,
        'date': date,
        'search': ?search,
      }),
    ),
  );

  Future<void> updateTopSheetRow(String id, Map<String, dynamic> data) async {
    _decode(
      await _apiService.patch(
        ApiEndpoints.topSheetRowUpdate(id),
        data: data,
        requiresAuth: true,
        backend: backend,
      ),
    );
  }

  /// Queues a run for [date]. Unchanged projects are reused unless [force];
  /// [rowIds] limits it to those rows, which is also the only way to replace
  /// a summary written by hand.
  Future<void> summarize({
    required String date,
    bool force = false,
    List<String>? rowIds,
  }) async {
    await _post(ApiEndpoints.topSheetSummarize, {
      'date': date,
      'force': force,
      if (rowIds != null)
        'header_ids': [for (final id in rowIds) int.parse(id)],
    });
  }

  Future<SummarizeJob> fetchSummarizeStatus(String date) async =>
      SummarizeJob.fromJson(
        _map(await _get(ApiEndpoints.topSheetSummarizeStatus, {'date': date})),
      );

  Future<SummarizerAnalytics> fetchSummarizerAnalytics({
    required String companyId,
    required String date,
  }) async => SummarizerAnalytics.fromJson(
    _map(
      await _get(ApiEndpoints.summarizerAnalytics, {
        'company_id': companyId,
        'date': date,
      }),
    ),
  );

  Future<AuditHistoryByIdResponse<Object>> fetchTopSheetRowHistory(
    String id,
  ) async => AuditHistoryByIdResponse<Object>.fromJson(
    json: _map(await _get(ApiEndpoints.topSheetRowHistory(id))),
    moduleDataParser: (json) => json,
  );

  /// [format] is `pdf`, `excel` or `image`.
  String topSheetExportUrl({required String format, required String date}) =>
      _apiService.absoluteUrl(
        backend: backend,
        endpoint: Uri(
          path: ApiEndpoints.topSheetExport(format),
          queryParameters: {'date': date},
        ).toString(),
      );

  // ── Linked records ────────────────────────────────────────────────────────

  Future<Map<String, dynamic>> _data(String endpoint) async =>
      _map(_map(await _get(endpoint))['data']);

  Future<RequisitionPurchaseOrders> fetchPurchaseOrders(String id) async =>
      RequisitionPurchaseOrders.fromJson(
        await _data(ApiEndpoints.requisitionPurchaseOrders(id)),
      );

  Future<RequisitionMaterialIssues> fetchMaterialIssues(String id) async =>
      RequisitionMaterialIssues.fromJson(
        await _data(ApiEndpoints.requisitionMaterialIssues(id)),
      );

  Future<RequisitionStockTransfers> fetchStockTransfers(String id) async =>
      RequisitionStockTransfers.fromJson(
        await _data(ApiEndpoints.requisitionStockTransfers(id)),
      );

  // ── Item history ──────────────────────────────────────────────────────────

  /// [filters] holds `item_id` and any of the history's other query params.
  Future<RequisitionItemHistoryPage> fetchItemHistory(
    Map<String, String> filters, {
    int page = 1,
    required int pageSize,
    CancelToken? cancelToken,
  }) async => RequisitionItemHistoryPage.fromJson(
    _map(
      await _get(ApiEndpoints.requisitionItemHistory, {
        ...filters,
        'page': page,
        'page_size': pageSize,
      }, cancelToken),
    ),
  );

  Future<RequisitionItemHistorySummary> fetchItemHistorySummary(
    Map<String, String> filters,
  ) async => RequisitionItemHistorySummary.fromJson(
    _map(await _get(ApiEndpoints.requisitionItemHistorySummary, {...filters})),
  );

  String itemHistoryExportUrl(
    Map<String, String> filters, {
    required bool excel,
  }) => _apiService.absoluteUrl(
    backend: backend,
    endpoint: Uri(
      path: excel
          ? ApiEndpoints.requisitionItemHistoryExportExcel
          : ApiEndpoints.requisitionItemHistoryExportPdf,
      queryParameters: filters,
    ).toString(),
  );

  // ── History and exports ───────────────────────────────────────────────────

  Future<AuditHistoryByIdResponse<RequisitionHistoryByIdData>> fetchHistoryById(
    String id,
  ) async => AuditHistoryByIdResponse.fromJson(
    json: _map(await _get(ApiEndpoints.requisitionHistoryById(id))),
    moduleDataParser: RequisitionHistoryByIdData.fromJson,
  );

  Future<AuditHistoryByIdResponse<RequisitionLineHistoryByIdData>>
  fetchLineHistoryById(String id) async => AuditHistoryByIdResponse.fromJson(
    json: _map(await _get(ApiEndpoints.requisitionLineItemHistoryById(id))),
    moduleDataParser: RequisitionLineHistoryByIdData.fromJson,
  );

  String exportUrl({required String requisitionId, required bool excel}) =>
      _apiService.absoluteUrl(
        backend: backend,
        endpoint: Uri(
          path: excel
              ? ApiEndpoints.requisitionExportExcel
              : ApiEndpoints.requisitionExportPdf,
          queryParameters: {'requisition_id': requisitionId},
        ).toString(),
      );
}
