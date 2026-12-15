import 'package:dio/dio.dart' show CancelToken;
import 'package:dio/dio.dart' show Response;
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/requisitionManagement/requisition_list_models.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/utils/pagination_utils.dart';

class RequisitionListRepository {
  final ApiService _apiService;
  final BackendSource backend;

  RequisitionListRepository({
    required ApiService apiService,
    this.backend = BackendSource.erp,
  }) : _apiService = apiService;

  Future<RequisitionInfoUtils> fetchInformationUtils({
    String? companyId,
    String? projectCode,
  }) async {
    final params = <String, dynamic>{};
    if (companyId != null) params['company_id'] = companyId;
    if (projectCode != null) params['project_code'] = projectCode;

    final response = await _apiService.get(
      ApiEndpoints.requisitionInfoUtils,
      queryParams: params,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return RequisitionInfoUtils.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded),
        details: decoded,
      );
    }
  }

  Future<RequisitionListResponseModel> fetchRequisitions({
    String? company,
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
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    final params = <String, dynamic>{'page_size': pageSize};
    if (company != null) params['company'] = company;
    if (project != null) params['project'] = project;
    if (status != null) params['status'] = status;
    if (priority != null) params['priority'] = priority;
    if (createdBy != null) params['created_by'] = createdBy;
    if (dateFrom != null) params['date_from'] = dateFrom;
    if (dateTo != null) params['date_to'] = dateTo;
    if (raisedForPo != null) params['raised_for_po'] = raisedForPo.toString();
    if (approvalDateFrom != null) {
      params['approval_date_from'] = approvalDateFrom;
    }
    if (approvalDateTo != null) params['approval_date_to'] = approvalDateTo;
    if (search != null) params['search'] = search;
    if (page != null) params['page'] = page;

    final response = await _apiService.get(
      ApiEndpoints.requisitionsFetch,
      queryParams: params,
      requiresAuth: true,
      backend: backend,
      cancelToken: cancelToken,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return RequisitionListResponseModel.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded),
        details: decoded,
      );
    }
  }

  Future<RequisitionLinesByRequisitionResponse>
  fetchRequisitionLinesByRequisition(String pk) async {
    final response = await _apiService.get(
      ApiEndpoints.requisitionLinesFetchByRequisition(pk),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return RequisitionLinesByRequisitionResponse.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded),
        details: decoded,
      );
    }
  }

  Future<RaisedForPoResponse> raiseRequisitionForPo({
    required String requisitionId,
    required List<String> lineItemIds,
    required bool raiseEntire,
    required String remarks,
  }) async {
    final data = {
      'requisition_id': requisitionId,
      'line_item_ids': lineItemIds,
      'raise_entire': raiseEntire,
      'remarks': remarks,
    };
    final response = await _apiService.post(
      ApiEndpoints.requisitionRaiseForPo,
      data: data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return RaisedForPoResponse.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded),
        details: decoded,
      );
    }
  }

  Future<RequisitionDetailModel> fetchRequisitionById(String pk) async {
    final response = await _apiService.get(
      ApiEndpoints.requisitionFetchById(pk),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return RequisitionDetailModel.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded),
        details: decoded,
      );
    }
  }

  Future<RequisitionDetailModel> createRequisition(
    Map<String, dynamic> data,
  ) async {
    final response = await _apiService.post(
      ApiEndpoints.requisitionsCreate,
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return RequisitionDetailModel.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded),
        details: decoded,
      );
    }
  }

  Future<RequisitionDetailModel> updateRequisition(
    String pk,
    Map<String, dynamic> data,
  ) async {
    final response = await _apiService.put(
      ApiEndpoints.requisitionUpdate(pk),
      data,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return RequisitionDetailModel.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded),
        details: decoded,
      );
    }
  }

  Future<String> deleteRequisition(String pk) async {
    final response = await _apiService.delete(
      ApiEndpoints.requisitionDelete(pk),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return _apiService.extractMessage(decoded) ??
          'Requisition deleted successfully';
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded),
        details: decoded,
      );
    }
  }

  Future<
    ({String message, RequisitionDetailModel data, List<dynamic> warnings})
  >
  submitRequisition(String pk) async {
    final response = await _apiService.post(
      ApiEndpoints.requisitionSubmit(pk),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      final responseMap = decoded as Map<String, dynamic>;
      return (
        message:
            _apiService.extractMessage(responseMap) ??
            'Requisition submitted successfully',
        data: RequisitionDetailModel.fromJson(
          responseMap['data'] as Map<String, dynamic>,
        ),
        warnings: responseMap['warnings'] as List<dynamic>? ?? [],
      );
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded),
        details: decoded,
      );
    }
  }

  String buildRequisitionExportPdfUrl({required String requisitionId}) {
    final endpoint = Uri(
      path: ApiEndpoints.requisitionExportPdf,
      queryParameters: {'requisition_id': requisitionId},
    ).toString();
    return _apiService.absoluteUrl(backend: backend, endpoint: endpoint);
  }

  String buildRequisitionExportExcelUrl({required String requisitionId}) {
    final endpoint = Uri(
      path: ApiEndpoints.requisitionExportExcel,
      queryParameters: {'requisition_id': requisitionId},
    ).toString();
    return _apiService.absoluteUrl(backend: backend, endpoint: endpoint);
  }

  Future<AuditHistoryByIdResponse<RequisitionHistoryByIdData>>
  fetchRequisitionHistoryById(String pk) async {
    final response = await _apiService.get(
      ApiEndpoints.requisitionHistoryById(pk),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return AuditHistoryByIdResponse.fromJson(
        json: decoded,
        moduleDataParser: RequisitionHistoryByIdData.fromJson,
      );
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded),
        details: decoded,
      );
    }
  }

  Future<AuditHistoryByIdResponse<RequisitionLineHistoryByIdData>>
  fetchRequisitionLineHistoryById(String pk) async {
    final response = await _apiService.get(
      ApiEndpoints.requisitionLineItemHistoryById(pk),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return AuditHistoryByIdResponse.fromJson(
        json: decoded,
        moduleDataParser: RequisitionLineHistoryByIdData.fromJson,
      );
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded),
        details: decoded,
      );
    }
  }

  Future<RequisitionLinesUtilsModel> fetchRequisitionLineUtils() async {
    final response = await _apiService.get(
      ApiEndpoints.requisitionLinesUtils,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return RequisitionLinesUtilsModel.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded),
        details: decoded,
      );
    }
  }

  Future<String> deleteRequisitionLineItem(String pk) async {
    final response = await _apiService.delete(
      ApiEndpoints.requisitionLineItemDelete(pk),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return _apiService.extractMessage(decoded) ??
          'Line item deleted successfully';
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded),
        details: decoded,
      );
    }
  }

  Future<List<dynamic>> fetchBoqHeaders({
    required String projectWorkId,
    required String companyId,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.requisitionBoqHeaders,
      queryParams: {'project_work_id': projectWorkId, 'company_id': companyId},
      requiresAuth: true,
      backend: backend,
    );
    return _listOrThrow(response, 'Failed to load BOQ headers');
  }

  Future<List<dynamic>> fetchBoqLineItems({
    required String boqHeaderId,
    required String companyId,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.requisitionBoqHeaderLineItems,
      queryParams: {'boq_header_id': boqHeaderId, 'company_id': companyId},
      requiresAuth: true,
      backend: backend,
    );
    return _listOrThrow(response, 'Failed to load BOQ line items');
  }

  Future<List<dynamic>> fetchItemsByType({
    required String itemType,
    required String projectCode,
    required String boqHeaderLineItem,
    required String companyId,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.requisitionItemsByType,
      queryParams: {
        'item_type': itemType,
        'project_code': projectCode,
        'boq_header_line_item': boqHeaderLineItem,
        'company_id': companyId,
      },
      requiresAuth: true,
      backend: backend,
    );
    return _listOrThrow(response, 'Failed to load items');
  }

  Future<void> addRequisitionLineItem(
    String requisitionId,
    Map<String, dynamic> data,
  ) async {
    final response = await _apiService.post(
      ApiEndpoints.requisitionLineItemCreate,
      data: {...data, 'requisition': requisitionId},
      requiresAuth: true,
      backend: backend,
    );
    _throwUnlessOk(response, 'Failed to add the line item');
  }

  Future<void> updateRequisitionLineItem(
    String pk,
    Map<String, dynamic> data,
  ) async {
    final response = await _apiService.put(
      ApiEndpoints.requisitionLineItemUpdate(pk),
      data,
      requiresAuth: true,
      backend: backend,
    );
    _throwUnlessOk(response, 'Failed to update the line item');
  }

  /// A refusal as an [ApiException] carrying the server's message, instead of
  /// being taken for success.
  void _throwUnlessOk(Response<dynamic> response, String fallback) {
    final status = response.statusCode ?? 0;
    if (status >= 200 && status < 300) return;
    final decoded = _apiService.safeDecode(response.data);
    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? fallback,
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  /// The list a lookup answers; a refusal or another shape is an
  /// [ApiException], not a cast error.
  List<dynamic> _listOrThrow(Response<dynamic> response, String fallback) {
    _throwUnlessOk(response, fallback);
    final decoded = _apiService.safeDecode(response.data);
    if (decoded is List) return decoded;
    throw ApiException(statusCode: response.statusCode, message: fallback);
  }
}
