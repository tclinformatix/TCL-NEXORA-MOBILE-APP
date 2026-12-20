import 'package:dio/dio.dart' show CancelToken;
import 'package:nexora/models/audit_history_models.dart';
import '../../models/projectManagement/budget/budget_items_models.dart';
import '../../models/projectManagement/budget/budget_management_models.dart';
import '../../models/projectManagement/budget/budget_utils_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';

class BudgetRepository {
  final ApiService _apiService;
  final BackendSource backend;

  BudgetRepository({
    required ApiService apiService,
    this.backend = BackendSource.erp,
  }) : _apiService = apiService;

  // Budget Header Apis

  Future<FetchBudgetHeadersResponse> fetchBudgetHeaders({
    required String companyId,
    String? projectCode,
    String? boqHeaderCode,
    String? status,
    String? searchText,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    final params = <String, dynamic>{
      'company_id': companyId,
      'page_size': pageSize,
    };
    if (projectCode != null) params['project_code'] = projectCode;
    if (boqHeaderCode != null) {
      params['boq_budgeting_header_code'] = boqHeaderCode;
    }
    if (status != null) params['status'] = status;
    if (searchText != null && searchText.isNotEmpty) {
      params['search'] = searchText;
    }
    params['page'] = page ?? 1;

    final response = await _apiService.get(
      ApiEndpoints.budgetHeaderFetch,
      queryParams: params,
      requiresAuth: true,
      backend: backend,
      cancelToken: cancelToken,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return FetchBudgetHeadersResponse.fromJson(decoded);
    }

    throw ApiException(
      statusCode: response.statusCode,
      message:
          _apiService.extractMessage(decoded) ??
          'Failed to fetch budget headers',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<BudgetHeaderDetail> fetchBudgetHeaderById(String id) async {
    final response = await _apiService.get(
      ApiEndpoints.budgetHeaderFetchById(id),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return BudgetHeaderDetail.fromJson(decoded);
    }

    throw ApiException(
      statusCode: response.statusCode,
      message:
          _apiService.extractMessage(decoded) ??
          'Failed to fetch budget header',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<BudgetHeaderDetail> createBudgetHeader({
    required Map<String, dynamic> data,
  }) async {
    final response = await _apiService.post(
      ApiEndpoints.budgetHeaderCreate,
      data: data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return BudgetHeaderDetail.fromJson(decoded);
    }

    throw ApiException(
      statusCode: response.statusCode,
      message:
          _apiService.extractMessage(decoded) ??
          'Failed to create budget header',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<BudgetHeaderDetail> updateBudgetHeader({
    required String id,
    required Map<String, dynamic> data,
  }) async {
    final response = await _apiService.put(
      ApiEndpoints.budgetHeaderUpdate(id),
      data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return BudgetHeaderDetail.fromJson(decoded);
    }

    throw ApiException(
      statusCode: response.statusCode,
      message:
          _apiService.extractMessage(decoded) ??
          'Failed to update budget header',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<String> deleteBudgetHeader({required String id}) async {
    final response = await _apiService.delete(
      ApiEndpoints.budgetHeaderDelete(id),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return _apiService.extractMessage(decoded) ??
          'Budget header deleted successfully';
    }

    throw ApiException(
      statusCode: response.statusCode,
      message:
          _apiService.extractMessage(decoded) ??
          'Failed to delete budget header',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<AuditHistoryByIdResponse<BudgetHeaderHistoryByIdData>>
  fetchBudgetHeaderHistoryById(String id) async {
    final response = await _apiService.get(
      ApiEndpoints.budgetHeaderHistoryById(id),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return AuditHistoryByIdResponse.fromJson(
        json: decoded,
        moduleDataParser: (json) => BudgetHeaderHistoryByIdData.fromJson(json),
      );
    }

    throw ApiException(
      statusCode: response.statusCode,
      message:
          _apiService.extractMessage(decoded) ??
          'Failed to fetch budget header model history by id',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<String?> submitBudgetHeader({required String id}) async {
    final response = await _apiService.post(
      ApiEndpoints.budgetHeaderSubmit(id),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return _apiService.extractMessage(decoded) ??
          decoded['message']?.toString();
    }

    throw ApiException(
      statusCode: response.statusCode,
      message:
          _apiService.extractMessage(decoded) ??
          'Failed to submit budget header',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<String?> resubmitBudgetHeader({required String id}) async {
    final response = await _apiService.post(
      ApiEndpoints.budgetHeaderResubmit(id),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return _apiService.extractMessage(decoded) ??
          decoded['message']?.toString();
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to resubmit budget header',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<BudgetHeaderUtilsResponse> fetchBudgetHeaderUtils(
    String? companyId,
    String? projectCode,
    int? boqHeaderId,
  ) async {
    final params = <String, dynamic>{};

    if (companyId != null) params['company_id'] = companyId;
    if (projectCode != null) params['project_code'] = projectCode;
    if (boqHeaderId != null) params['boq_header_pk'] = boqHeaderId.toString();

    final response = await _apiService.get(
      ApiEndpoints.budgetHeaderUtils,
      queryParams: params,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return BudgetHeaderUtilsResponse.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to fetch budget header utils',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  // Budget Lines Apis

  Future<BudgetLineFetchResponse> fetchBudgetLinesGeneric({
    required String companyId,
    String? projectCode,
    String? boqHeaderPk,
    String? boqLineItemPk,
    String? budgetHeaderId,
    String? versionId,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    final params = <String, dynamic>{
      'company_id': companyId,
      'page': page ?? 1,
      'page_size': pageSize,
    };
    if (projectCode != null) params['project_code'] = projectCode;
    if (boqHeaderPk != null) params['boq_header_pk'] = boqHeaderPk;
    if (boqLineItemPk != null) {
      params['boq_header_line_item_pk'] = boqLineItemPk;
    }
    if (budgetHeaderId != null) {
      params['boq_budgeting_header_id'] = budgetHeaderId;
    }
    if (versionId != null) params['version_id'] = versionId;
    if (search != null) params['search'] = search;

    final response = await _apiService.get(
      ApiEndpoints.budgetItemCompanyFetch,
      queryParams: params,
      requiresAuth: true,
      backend: backend,
      cancelToken: cancelToken,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return BudgetLineFetchResponse.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to fetch budget lines',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<BudgetLineFetchResponse> fetchBudgetLines({
    required String budgetHeaderId,
    String? versionId,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    final params = <String, dynamic>{
      'boq_budgeting_header_id': budgetHeaderId,
      'page': page ?? 1,
      'page_size': pageSize,
    };

    if (versionId != null) params['version_id'] = versionId;
    if (search != null) params['search'] = search;

    final response = await _apiService.get(
      ApiEndpoints.budgetItemFetch,
      queryParams: params,
      requiresAuth: true,
      backend: backend,
      cancelToken: cancelToken,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return BudgetLineFetchResponse.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to fetch budget lines',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<BudgetLineDetail> fetchBudgetLineById(String id) async {
    final response = await _apiService.get(
      ApiEndpoints.budgetItemFetchById(id),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return BudgetLineDetail.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to fetch budget line',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<BudgetLineDetail> createBudgetLine({
    required Map<String, dynamic> data,
  }) async {
    final response = await _apiService.post(
      ApiEndpoints.budgetItemCreate,
      data: data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return BudgetLineDetail.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to create budget line',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<BudgetLineDetail> updateBudgetLine({
    required String id,
    required Map<String, dynamic> data,
  }) async {
    final response = await _apiService.put(
      ApiEndpoints.budgetItemUpdate(id),
      data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return BudgetLineDetail.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to update budget line',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<String> deleteBudgetLine({required String id}) async {
    final response = await _apiService.delete(
      ApiEndpoints.budgetItemDelete(id),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return _apiService.extractMessage(decoded) ??
          'Budget line deleted successfully';
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to delete budget line',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<AuditHistoryByIdResponse<BudgetLineHistoryByIdData>>
  fetchBudgetLineHistoryById(String id) async {
    final response = await _apiService.get(
      ApiEndpoints.budgetItemHistoryById(id),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return AuditHistoryByIdResponse.fromJson(
        json: decoded,
        moduleDataParser: (json) => BudgetLineHistoryByIdData.fromJson(json),
      );
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to fetch budget line model history by id',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<BudgetLineUtilsResponse> fetchBudgetLineUtils({
    String? companyId,
    String? itemCategoryPk,
    String? itemSubcategoryPk,
    String? projectCode,
    String? boqHeaderPk,
    String? boqItemPk,
    String? budgetHeaderPk,
  }) async {
    final params = <String, dynamic>{};

    if (companyId != null) params['company_id'] = companyId;
    if (itemCategoryPk != null) params['item_category_pk'] = itemCategoryPk;
    if (itemSubcategoryPk != null) {
      params['item_subcategory_pk'] = itemSubcategoryPk;
    }
    if (projectCode != null) params['project_code'] = projectCode;
    if (boqHeaderPk != null) params['boq_header_pk'] = boqHeaderPk;
    if (boqItemPk != null) params['boq_header_line_item_pk'] = boqItemPk;
    if (budgetHeaderPk != null) {
      params['boq_budgeting_header_pk'] = budgetHeaderPk;
    }

    final response = await _apiService.get(
      ApiEndpoints.budgetItemUtils,
      queryParams: params,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return BudgetLineUtilsResponse.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to fetch budget line utils',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }
}
