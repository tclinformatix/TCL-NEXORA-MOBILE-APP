import 'package:nexora/utils/api_endpoints.dart';

import '../../models/audit_history_models.dart';
import '../../models/projectManagement/boq/boq_items_models.dart';
import '../../models/projectManagement/boq/boq_management_and_items_models.dart';
import '../../models/projectManagement/boq/boq_utils_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_exception.dart';

// ─── Repository ────────────────────────────────────────────────────────────────

class BoqManagementRepository {
  final ApiService _apiService;
  final BackendSource backend;

  BoqManagementRepository({
    required ApiService apiService,
    this.backend = BackendSource.erp,
  }) : _apiService = apiService;

  // ─── Utils ─────────────────────────────────────────────────────────────────

  Future<BoqHeaderUtilsModel> fetchBoqHeaderUtils({String? companyId, String? projectCode}) async {
    final params = <String, dynamic>{};
    if (companyId != null) params['company_id'] = companyId;
    if (projectCode != null) params['project_code'] = projectCode;

    final response = await _apiService.get(
      ApiEndpoints.boqHeaderUtils,
      queryParams: params.isNotEmpty ? params : null,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return BoqHeaderUtilsModel.fromJson(decoded);
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to fetch BOQ utils',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<BoqLineItemUtils> fetchBoqLineItemUtils({required String? companyId, String? projectCode}) async {
    final response = await _apiService.get(
      ApiEndpoints.boqLineUtils,
      queryParams: {'company_id': companyId, if (projectCode != null) 'project_code': projectCode},
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return BoqLineItemUtils.fromJson(decoded);
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to fetch BOQ line item utils',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  // ─── BOQ Headers ───────────────────────────────────────────────────────────

  Future<FetchBoqHeadersResponse> fetchBoqHeaders({
    required String companyId,
    String? projectCode,
    String? projectWorkId,
    String? status,
    String? search,
    int? page,
  }) async {
    final params = <String, dynamic>{'company_id': companyId};
    if (projectCode != null) params['project_code'] = projectCode;
    if (projectWorkId != null) params['project_work_id'] = projectWorkId;
    if (status != null) params['status'] = status;
    if (search != null && search.isNotEmpty) params['search'] = search;
    if (page != null) params['page'] = page;

    final response = await _apiService.get(
      ApiEndpoints.boqHeaderFetch,
      queryParams: params,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return FetchBoqHeadersResponse.fromJson(decoded);
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to fetch BOQ headers',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<BoqHeaderDetail> fetchBoqHeaderById(int id) async {
    final response = await _apiService.get(
      ApiEndpoints.boqHeaderFetchById(id.toString()),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return BoqHeaderDetail.fromJson(decoded);
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to fetch BOQ header',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<String?> previewBoqHeaderCode({required Map<String, dynamic> data}) async {
    final response = await _apiService.post(
      ApiEndpoints.boqHeaderPreviewCode,
      data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return decoded['boq_header_code_preview']?.toString();
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to preview BOQ code',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<BoqHeaderDetail> createBoqHeader({required Map<String, dynamic> data}) async {
    final response = await _apiService.post(
      ApiEndpoints.boqHeaderCreate,
      data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return BoqHeaderDetail.fromJson(decoded);
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to create BOQ header',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<BoqHeaderDetail> updateBoqHeader({required int id, required Map<String, dynamic> data}) async {
    final response = await _apiService.put(
      ApiEndpoints.boqHeaderUpdate(id.toString()),
      data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return BoqHeaderDetail.fromJson(decoded);
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to update BOQ header',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<String?> deleteBoqHeader(int id) async {
    final response = await _apiService.delete(
      ApiEndpoints.boqHeaderDelete(id.toString()),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return decoded['message']?.toString();
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to delete BOQ header',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<AuditHistoryResponse> fetchBoqHeaderModelHistory() async {
    final response = await _apiService.get(
      ApiEndpoints.boqHeaderModelHistory,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AuditHistoryResponse.fromJson(decoded);
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to fetch BOQ model history',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<AuditHistoryByIdResponse<BoqHeaderHistoryByIdData>> fetchBoqHeaderHistoryById(int id) async {
    final response = await _apiService.get(
      ApiEndpoints.boqHeaderHistoryById(id.toString()),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AuditHistoryByIdResponse.fromJson(
        json: decoded,
        moduleDataParser: (json) => BoqHeaderHistoryByIdData.fromJson(json),
      );
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to fetch BOQ history',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  // ─── BOQ Line Items ────────────────────────────────────────────────────────

  Future<FetchBoqLineItemsResponse> fetchBoqLineItems({required int boqHeaderPk, String? searchText, int? page}) async {
    final response = await _apiService.get(
      ApiEndpoints.boqLineFetch,
      queryParams: {
        'boq_header_pk': boqHeaderPk,
        if (searchText != null && searchText.isNotEmpty) 'search': searchText,
        if (page != null) 'page': page
      },
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return FetchBoqLineItemsResponse.fromJson(decoded);
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to fetch BOQ line items',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<FetchBoqLineItemsResponse> fetchBoqCompanyLineItems({required String companyId, String? projectCode, int? boqHeaderPk, int? workBreakdownId, String? searchText, int? page}) async {
    final response = await _apiService.get(
      ApiEndpoints.boqCompanyLineFetch,
      queryParams: {
        'company_id': companyId,
        if (boqHeaderPk != null) 'boq_header_pk': boqHeaderPk,
        if (projectCode != null) 'project_code': projectCode,
        if (workBreakdownId != null) 'work_breakdown_id': workBreakdownId,
        if (searchText != null && searchText.isNotEmpty) 'search': searchText,
        if (page != null) 'page': page
      },
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return FetchBoqLineItemsResponse.fromJson(decoded);
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to fetch BOQ line items',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<BoqLineItemDetail> fetchBoqLineItemById(int id) async {
    final response = await _apiService.get(
      ApiEndpoints.boqLineFetchById(id.toString()),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return BoqLineItemDetail.fromJson(decoded);
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to fetch BOQ line item',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<BoqLineItemDetail> createBoqLineItem({required Map<String, dynamic> data}) async {
    final response = await _apiService.post(
      ApiEndpoints.boqLineCreate,
      data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return BoqLineItemDetail.fromJson(decoded);
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to create BOQ line item',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<BoqLineItemDetail> updateBoqLineItem({required int id, required Map<String, dynamic> data}) async {
    final response = await _apiService.put(
      ApiEndpoints.boqLineUpdate(id.toString()),
      data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return BoqLineItemDetail.fromJson(decoded);
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to update BOQ line item',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<String?> deleteBoqLineItem(int id) async {
    final response = await _apiService.delete(
      ApiEndpoints.boqLineDelete(id.toString()),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return decoded['message']?.toString();
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to delete BOQ line item',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<AuditHistoryResponse> fetchBoqLineItemModelHistory() async {
    final response = await _apiService.get(
      ApiEndpoints.boqLineModelHistory,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AuditHistoryResponse.fromJson(decoded);
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to fetch BOQ line item model history',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<AuditHistoryByIdResponse<BoqLineItemHistoryByIdData>> fetchBoqLineItemHistoryById(int id) async {
    final response = await _apiService.get(
      ApiEndpoints.boqLineHistoryById(id.toString()),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AuditHistoryByIdResponse.fromJson(
        json: decoded,
        moduleDataParser: (json) => BoqLineItemHistoryByIdData.fromJson(json),
      );
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to fetch BOQ line item history',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }
}
