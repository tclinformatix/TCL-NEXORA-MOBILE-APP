import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/requisitionManagement/requisition_list_models.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/utils/api_exception.dart';

class RequisitionListRepository {
  final ApiService _apiService;
  final BackendSource backend;

  RequisitionListRepository({
    required ApiService apiService,
    this.backend = BackendSource.erp,
  }) : _apiService = apiService;

  Future<RequisitionInfoUtils> fetchInformationUtils({String? companyId, String? projectCode}) async {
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
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return RequisitionInfoUtils.fromJson(decoded);
    } else {
      throw ApiException(statusCode: response.statusCode, message: _apiService.extractMessage(decoded), details: decoded);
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
  }) async {
    final params = <String, dynamic>{
      'page_size': 20,
    };
    if (company != null) params['company'] = company;
    if (project != null) params['project'] = project;
    if (status != null) params['status'] = status;
    if (priority != null) params['priority'] = priority;
    if (createdBy != null) params['created_by'] = createdBy;
    if (dateFrom != null) params['date_from'] = dateFrom;
    if (dateTo != null) params['date_to'] = dateTo;
    if (raisedForPo != null) params['raised_for_po'] = raisedForPo.toString();
    if (approvalDateFrom != null) params['approval_date_from'] = approvalDateFrom;
    if (approvalDateTo != null) params['approval_date_to'] = approvalDateTo;
    if (search != null) params['search'] = search;
    if (page != null) params['page'] = page;

    final response = await _apiService.get(
      ApiEndpoints.requisitionsFetch,
      queryParams: params,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return RequisitionListResponseModel.fromJson(decoded);
    } else {
      throw ApiException(statusCode: response.statusCode, message: _apiService.extractMessage(decoded), details: decoded);
    }
  }

  Future<RequisitionLinesByRequisitionResponse> fetchRequisitionLinesByRequisition(String pk) async {
    final response = await _apiService.get(
      ApiEndpoints.requisitionLinesFetchByRequisition(pk),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return RequisitionLinesByRequisitionResponse.fromJson(decoded);
    } else {
      throw ApiException(statusCode: response.statusCode, message: _apiService.extractMessage(decoded), details: decoded);
    }
  }

  Future<RaisedForPoResponse> raiseRequisitionForPo({required String requisitionId, required List<String> lineItemIds, required bool raiseEntire, required String remarks}) async {
    final data = {
      'requisition_id': requisitionId,
      'line_item_ids': lineItemIds,
      'raise_entire': raiseEntire,
      'remarks': remarks,
    };
    final response = await _apiService.post(
      ApiEndpoints.requisitionRaiseForPo,
      data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return RaisedForPoResponse.fromJson(decoded);
    } else {
      throw ApiException(statusCode: response.statusCode, message: _apiService.extractMessage(decoded), details: decoded);
    }
  }

  Future<RequisitionDetailModel> fetchRequisitionById(String pk) async {
    final response = await _apiService.get(
      ApiEndpoints.requisitionFetchById(pk),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return RequisitionDetailModel.fromJson(decoded);
    } else {
      throw ApiException(statusCode: response.statusCode, message: _apiService.extractMessage(decoded), details: decoded);
    }
  }

  Future<RequisitionDetailModel> createRequisition(Map<String, dynamic> data) async {
    final response = await _apiService.post(
      ApiEndpoints.requisitionsCreate,
      data,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return RequisitionDetailModel.fromJson(decoded);
    } else {
      throw ApiException(statusCode: response.statusCode, message: _apiService.extractMessage(decoded), details: decoded);
    }
  }

  Future<String> deleteRequisition(String pk) async {
    final response = await _apiService.delete(
      ApiEndpoints.requisitionDelete(pk),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return _apiService.extractMessage(decoded) ?? 'Requisition deleted successfully';
    } else {
      throw ApiException(statusCode: response.statusCode, message: _apiService.extractMessage(decoded), details: decoded);
    }
  }

  Future<AuditHistoryByIdResponse<RequisitionHistoryByIdData>> fetchRequisitionHistoryById(String pk) async {
    final response = await _apiService.get(
      ApiEndpoints.requisitionHistoryById(pk),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AuditHistoryByIdResponse.fromJson(
        json: decoded,
        moduleDataParser: RequisitionHistoryByIdData.fromJson,
      );
    } else {
      throw ApiException(statusCode: response.statusCode, message: _apiService.extractMessage(decoded), details: decoded);
    }
  }

  Future<AuditHistoryResponse> fetchRequisitionModelHistory() async {
    final response = await _apiService.get(
      ApiEndpoints.requisitionModelHistory,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AuditHistoryResponse.fromJson(decoded);
    } else {
      throw ApiException(statusCode: response.statusCode, message: _apiService.extractMessage(decoded), details: decoded);
    }
  }
}
