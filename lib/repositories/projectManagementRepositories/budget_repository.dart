import 'dart:developer';

import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/signatory_details_model.dart';
import 'package:nexora/repositories/projectManagementRepositories/boq_management_and_items_repository.dart';
import 'package:nexora/repositories/projectManagementRepositories/project_types_and_works_repository.dart';

import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';

class BudgetHeaderHistoryByIdData {
  final String uuid;
  final String boqHeaderCode;
  final String title;
  final String status;

  BudgetHeaderHistoryByIdData({required this.uuid, required this.boqHeaderCode, required this.title, required this.status});

  factory BudgetHeaderHistoryByIdData.fromJson(Map<String, dynamic> json) => BudgetHeaderHistoryByIdData(
    uuid: json['id'] ?? '',
    boqHeaderCode: json['boq_code'] ?? '',
    title: json['title'] ?? '',
    status: json['status'] ?? '',
  );
}

class BudgetHeaderDetail {
  final String uuid;
  final String title;
  final String boqHeaderPk;
  final String boqHeaderCode;
  final String boqHeaderProjectCode;
  final String boqHeaderProjectName;
  final String statusDisplay;
  final int latestVersionPk;
  final List<BudgetVersionDetail> boqBudgetVersions;
  final Map<int, List<SignatoryDetailModel>> signatoryDetails;
  final DateTime createdAt;
  final CreatedByDetail? createdBy;

  BudgetHeaderDetail({required this.uuid, required this.title, required this.boqHeaderPk, required this.boqHeaderCode, required this.boqHeaderProjectCode, required this.boqHeaderProjectName, required this.statusDisplay, required this.latestVersionPk, required this.boqBudgetVersions, required this.signatoryDetails, required this.createdAt, required this.createdBy});

  factory BudgetHeaderDetail.fromJson(Map<String, dynamic> json) => BudgetHeaderDetail(
    uuid: json['id'] ?? '',
    title: json['title'] ?? '',
    boqHeaderPk: json['boq_header_pk'] ?? '',
    boqHeaderCode: json['boq_header_code'] ?? '',
    boqHeaderProjectCode: json['boq_header_project_code'] ?? '',
    boqHeaderProjectName: json['boq_header_project_name'] ?? '',
    statusDisplay: json['status_display'] ?? '',
    latestVersionPk: json['boq_budget_latest_version_pk'] ?? 1,
    boqBudgetVersions: (json['boq_budget_versions'] as List? ?? [])
      .map((e) => BudgetVersionDetail.fromJson(e as Map<String, dynamic>))
      .toList(growable: false),
    signatoryDetails: (json['signatory_details'] as Map).map((key, value) {
      return MapEntry(
          int.parse(key),
          (value as List).map((x) {
            return SignatoryDetailModel.fromJson(x);
          }).toList()
      );
    }),
    createdAt: DateTime.parse(json['created_at']).toLocal(),
    createdBy: json['created_by'] != null ? CreatedByDetail.fromJson(json['created_by'] as Map<String, dynamic>) : null,
  );
}

class BudgetHeaderListItem {
  final String uuid;
  final String title;
  final String boqHeaderPk;
  final String boqHeaderCode;
  final String boqHeaderProjectCode;
  final String statusDisplay;
  final DateTime createdAt;
  final List<BudgetVersion> boqBudgetVersions;

  BudgetHeaderListItem({
    required this.uuid,
    required this.title,
    required this.boqHeaderPk,
    required this.boqHeaderCode,
    required this.boqHeaderProjectCode,
    required this.statusDisplay,
    required this.createdAt,
    required this.boqBudgetVersions
  });

  factory BudgetHeaderListItem.fromJson(Map<String, dynamic> json) => BudgetHeaderListItem(
    uuid: json['id'] ?? '',
    title: json['title'] ?? '',
    boqHeaderPk: json['boq_header_pk'] ?? '',
    boqHeaderCode: json['boq_header_code'] ?? '',
    boqHeaderProjectCode: json['boq_header_project_code'] ?? '',
    statusDisplay: json['status_display'] ?? '',
    createdAt: DateTime.parse(json['created_at']).toLocal(),
    boqBudgetVersions: (json['boq_budget_versions'] as List? ?? [])
      .map((e) => BudgetVersion.fromJson(e as Map<String, dynamic>))
      .toList(growable: false),
  );
}

class BudgetVersion {
  final int id;
  final String budgetHeaderTitle;
  final int versionNumber;
  final DateTime createdAt;

  BudgetVersion({required this.id, required this.budgetHeaderTitle, required this.versionNumber, required this.createdAt});

  factory BudgetVersion.fromJson(Map<String, dynamic> json) => BudgetVersion(
    id: json['id'] ?? 0,
    budgetHeaderTitle: json['budget_header_title'] ?? '',
    versionNumber: json['version_no'] ?? 0,
    createdAt: DateTime.parse(json['created_at']).toLocal(),
  );
}

class CreatedByDetail {
  final String employeeId;
  final String employeeFullName;
  final String companyName;

  CreatedByDetail({required this.employeeId, required this.employeeFullName, required this.companyName});

  factory CreatedByDetail.fromJson(Map<String, dynamic> json) => CreatedByDetail(
    employeeId: json['employee_id'] ?? '',
    employeeFullName: json['employee_full_name'] ?? '',
    companyName: json['company_name'] ?? '',
  );
}

class BudgetVersionDetail {
  final int id;
  final String budgetHeaderTitle;
  final int versionNumber;
  final String? description;
  final CreatedByDetail? createdBy;
  final DateTime createdAt;

  BudgetVersionDetail({required this.id, required this.budgetHeaderTitle, required this.versionNumber, this.description, this.createdBy, required this.createdAt});

  factory BudgetVersionDetail.fromJson(Map<String, dynamic> json) => BudgetVersionDetail(
    id: json['id'] ?? 0,
    budgetHeaderTitle: json['budget_header_title'] ?? '',
    versionNumber: json['version_no'] ?? 0,
    description: json['description']?.toString(),
    createdBy: json['created_by'] != null ? CreatedByDetail.fromJson(json['created_by'] as Map<String, dynamic>) : null,
    createdAt: DateTime.parse(json['created_at']).toLocal(),
  );
}

class FetchBudgetHeadersResponse {
  final int count;
  final int totalPages;
  final int currentPage;
  final String? next;
  final String? previous;
  final List<BudgetHeaderListItem> results;

  FetchBudgetHeadersResponse({required this.count, required this.totalPages, required this.currentPage, required this.next, required this.previous, required this.results});

  factory FetchBudgetHeadersResponse.fromJson(Map<String, dynamic> json) => FetchBudgetHeadersResponse(
    count: json['count'] ?? 0,
    totalPages: json['total_pages'] ?? 0,
    currentPage: json['current_page'] ?? 0,
    next: json['next'],
    previous: json['previous'],
    results: (json['results'] as List? ?? [])
      .map((e) => BudgetHeaderListItem.fromJson(e as Map<String, dynamic>))
      .toList(growable: false),
  );
}

class BudgetHeaderUtilsResponse {
  final List<BudgetCompany> companies;
  final List<ProjectListItem>? projects;
  final List<BoqHeaderListItem>? boqHeaders;
  final List<BoqLineItemListItem>? boqItems;

  BudgetHeaderUtilsResponse({required this.companies, required this.projects, required this.boqHeaders, required this.boqItems});

  factory BudgetHeaderUtilsResponse.fromJson(Map<String, dynamic> json) => BudgetHeaderUtilsResponse(
    companies: (json['companies'] as List? ?? [])
      .map((e) => BudgetCompany.fromJson(e as Map<String, dynamic>))
      .toList(growable: false),
    projects: (json['projects'] as List? ?? [])
      .map((e) => ProjectListItem.fromJson(e as Map<String, dynamic>))
      .toList(growable: false),
    boqHeaders: (json['boq_headers'] as List? ?? [])
      .map((e) => BoqHeaderListItem.fromJson(e as Map<String, dynamic>))
      .toList(growable: false),
    boqItems: (json['boq_header_items'] as List? ?? [])
      .map((e) => BoqLineItemListItem.fromJson(e as Map<String, dynamic>))
      .toList(growable: false),
  );
}

class BudgetCompany {
  final String id;
  final String referenceId;
  final String companyName;

  BudgetCompany({required this.id, required this.referenceId, required this.companyName});

  factory BudgetCompany.fromJson(Map<String, dynamic> json) => BudgetCompany(
    id: json['id'] ?? '',
    referenceId: (json['reference_id'] ?? '').toString(),
    companyName: json['company_name'] ?? '',
  );
}

class BudgetRepository {
  final ApiService _apiService;
  final BackendSource backend;

  BudgetRepository({
    required ApiService apiService,
    this.backend = BackendSource.erp,
  }) : _apiService = apiService;

  // Budget Header Apis

  Future<FetchBudgetHeadersResponse> fetchBudgetHeaders({required String companyId, String? projectCode, String? boqHeaderCode, String? status, String? searchText, int? page}) async {
    final params = <String, dynamic>{'company_id': companyId};
    if (projectCode != null) params['project_code'] = projectCode;
    if (boqHeaderCode != null) params['boq_budgeting_header_code'] = boqHeaderCode;
    if (status != null) params['status'] = status;
    if (searchText != null && searchText.isNotEmpty) params['search'] = searchText;
    params['page'] = page ?? 1;

    final response = await _apiService.get(
      ApiEndpoints.budgetHeaderFetch,
      queryParams: params,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return FetchBudgetHeadersResponse.fromJson(decoded);
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to fetch budget headers',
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

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return BudgetHeaderDetail.fromJson(decoded);
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to fetch budget header',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<BudgetHeaderDetail> createBudgetHeader({required Map<String, dynamic> data}) async {
    final response = await _apiService.post(
      ApiEndpoints.budgetHeaderCreate,
      data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return BudgetHeaderDetail.fromJson(decoded);
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to create budget header',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<BudgetHeaderDetail> updateBudgetHeader({required String id, required Map<String, dynamic> data}) async {
    final response = await _apiService.put(
      ApiEndpoints.budgetHeaderUpdate(id),
      data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return BudgetHeaderDetail.fromJson(decoded);
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to update budget header',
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

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return _apiService.extractMessage(decoded) ?? 'Budget header deleted successfully';
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to delete budget header',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<AuditHistoryResponse> fetchBudgetHeaderModelHistory() async {
    final response = await _apiService.get(
      ApiEndpoints.budgetHeaderModelHistory,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AuditHistoryResponse.fromJson(decoded);
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to fetch budget header model history',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<AuditHistoryByIdResponse<BudgetHeaderHistoryByIdData>> fetchBudgetHeaderHistoryById(String id) async {
    final response = await _apiService.get(
      ApiEndpoints.budgetHeaderHistoryById(id),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AuditHistoryByIdResponse.fromJson(
        json: decoded,
        moduleDataParser: (json) => BudgetHeaderHistoryByIdData.fromJson(json)
      );
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to fetch budget header model history by id',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<String?> submitBudgetHeader({required String id}) async {
    final response = await _apiService.post(
      ApiEndpoints.budgetHeaderSubmit(id),
      const <String, dynamic>{},
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return _apiService.extractMessage(decoded) ?? decoded['message']?.toString();
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to submit budget header',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<bool> canResubmitBudgetHeader({required String id}) async {
    final response = await _apiService.get(
      ApiEndpoints.budgetHeaderCanResubmit(id),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return decoded['can_resubmit'] == true;
    }
    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to check can resubmit',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<String?> resubmitBudgetHeader({required String id}) async {
    final response = await _apiService.post(
      ApiEndpoints.budgetHeaderResubmit(id),
      const <String, dynamic>{},
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return _apiService.extractMessage(decoded) ?? decoded['message']?.toString();
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to resubmit budget header',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<BudgetHeaderUtilsResponse> fetchBudgetHeaderUtils(String? companyId, String? projectCode, int? boqHeaderId) async {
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

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return BudgetHeaderUtilsResponse.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to fetch budget header utils',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }


  // Budget Lines Apis

  Future<BudgetLineFetchResponse> fetchBudgetLinesGeneric({required String companyId, String? projectCode, String? boqHeaderPk, String? boqLineItemPk, String? budgetHeaderId, String? versionId, String? search, int? page, int? pageSize}) async {
    final params = <String, dynamic>{
      'company_id': companyId,
      'page': page ?? 1,
    };
    if (projectCode != null) params['project_code'] = projectCode;
    if (boqHeaderPk != null) params['boq_header_pk'] = boqHeaderPk;
    if (boqLineItemPk != null) params['boq_header_line_item_pk'] = boqLineItemPk;
    if (budgetHeaderId != null) params['boq_budgeting_header_id'] = budgetHeaderId;
    if (versionId != null) params['version_id'] = versionId;
    if (search != null) params['search'] = search;
    if (pageSize != null) params['page_size'] = pageSize;

    final response = await _apiService.get(
      ApiEndpoints.budgetItemCompanyFetch,
      queryParams: params,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return BudgetLineFetchResponse.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to fetch budget lines',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<BudgetLineFetchResponse> fetchBudgetLines({required String budgetHeaderId, String? versionId, String? search, int? page, int? pageSize}) async {
    final params = <String, dynamic>{
      'boq_budgeting_header_id': budgetHeaderId,
      'page': page ?? 1,
    };

    if (versionId != null) params['version_id'] = versionId;
    if (search != null) params['search'] = search;
    if (pageSize != null) params['page_size'] = pageSize;

    final response = await _apiService.get(
      ApiEndpoints.budgetItemFetch,
      queryParams: params,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return BudgetLineFetchResponse.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to fetch budget lines',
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

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return BudgetLineDetail.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to fetch budget line',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<BudgetLineDetail> createBudgetLine({required Map<String, dynamic> data}) async {
    final response = await _apiService.post(
      ApiEndpoints.budgetItemCreate,
      data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return BudgetLineDetail.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to create budget line',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<BudgetLineDetail> updateBudgetLine({required String id, required Map<String, dynamic> data}) async {
    final response = await _apiService.put(
      ApiEndpoints.budgetItemUpdate(id),
      data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return BudgetLineDetail.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to update budget line',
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

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return _apiService.extractMessage(decoded) ?? 'Budget line deleted successfully';
    }
    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to delete budget line',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<AuditHistoryResponse> fetchBudgetLineModelHistory() async {
    final response = await _apiService.get(
      ApiEndpoints.budgetItemModelHistory,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AuditHistoryResponse.fromJson(decoded);
    }
    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to fetch budget line model history',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<AuditHistoryByIdResponse<BudgetLineHistoryByIdData>> fetchBudgetLineHistoryById(String id) async {
    final response = await _apiService.get(
      ApiEndpoints.budgetItemHistoryById(id),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AuditHistoryByIdResponse.fromJson(
        json: decoded,
        moduleDataParser: (json) => BudgetLineHistoryByIdData.fromJson(json)
      );
    }
    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to fetch budget line model history by id',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<BudgetLineUtilsResponse> fetchBudgetLineUtils({String? companyId, String? itemCategoryPk, String? itemSubcategoryPk, String? projectCode, String? boqHeaderPk, String? boqItemPk, String? budgetHeaderPk}) async {
    final params = <String, dynamic>{};

    if (companyId != null) params['company_id'] = companyId;
    if (itemCategoryPk != null) params['item_category_pk'] = itemCategoryPk;
    if (itemSubcategoryPk != null) params['item_subcategory_pk'] = itemSubcategoryPk;
    if (projectCode != null) params['project_code'] = projectCode;
    if (boqHeaderPk != null) params['boq_header_pk'] = boqHeaderPk;
    if (boqItemPk != null) params['boq_header_line_item_pk'] = boqItemPk;
    if (budgetHeaderPk != null) params['boq_budgeting_header_pk'] = budgetHeaderPk;

    final response = await _apiService.get(
      ApiEndpoints.budgetItemUtils,
      queryParams: params,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return BudgetLineUtilsResponse.fromJson(decoded);
    }
    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to fetch budget line utils',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }
}

class BudgetLineUtilsResponse {
  final List<BudgetLineUtilsItemType> boqItemTypes;
  final List<BudgetLineUtilsItemCategory>? itemCategories;
  final List<BudgetLineUtilsProject>? projects;
  final List<BudgetLineUnitDetail>? units;
  final List<BudgetLineUtilsItemSubCategory>? itemSubCategories;
  final List<BudgetLineBoqItem>? items;
  final List<BudgetLineUtilsBoqHeaders>? boqHeaders;
  final List<BudgetLineUtilsLineItem>? boqItems;
  final List<BudgetLineUtilsBudgetHeader>? budgetHeaders;
  final List<BudgetLineUtilsBudgetVersion>? budgetVersions;
  final List<BudgetLineUtilsCompany> companies;

  BudgetLineUtilsResponse({
    required this.boqItemTypes,
    required this.itemCategories,
    required this.projects,
    required this.units,
    required this.itemSubCategories,
    required this.items,
    required this.boqHeaders,
    required this.boqItems,
    required this.budgetHeaders,
    required this.budgetVersions,
    required this.companies,
  });

  factory BudgetLineUtilsResponse.fromJson(Map<String, dynamic> json) => BudgetLineUtilsResponse(
    boqItemTypes: (json['boq_item_types'] as Map<String, dynamic>).entries.map((e) {
      return BudgetLineUtilsItemType.fromJson(e);
    }).toList(growable: false),
    itemCategories: (json['item_category'] as List? ?? [])
      .map((e) => BudgetLineUtilsItemCategory.fromJson(e as Map<String, dynamic>))
      .toList(growable: false),
    projects: (json['projects'] as List? ?? [])
      .map((e) => BudgetLineUtilsProject.fromJson(e as Map<String, dynamic>))
      .toList(growable: false),
    units: (json['units'] as List? ?? [])
      .map((e) => BudgetLineUnitDetail.fromJson(e as Map<String, dynamic>))
      .toList(growable: false),
    itemSubCategories: (json['item_sub_category'] as List? ?? [])
      .map((e) => BudgetLineUtilsItemSubCategory.fromJson(e as Map<String, dynamic>))
      .toList(growable: false),
    items: (json['items'] as List? ?? [])
      .map((e) => BudgetLineBoqItem.fromJson(e as Map<String, dynamic>))
      .toList(growable: false),
    boqHeaders: (json['boq_headers'] as List? ?? [])
      .map((e) => BudgetLineUtilsBoqHeaders.fromJson(e as Map<String, dynamic>))
      .toList(growable: false),
    boqItems: (json['boq_header_line_items'] as List? ?? [])
      .map((e) => BudgetLineUtilsLineItem.fromJson(e as Map<String, dynamic>))
      .toList(growable: false),
    budgetHeaders: (json['boq_budgeting_headers'] as List? ?? [])
      .map((e) => BudgetLineUtilsBudgetHeader.fromJson(e as Map<String, dynamic>))
      .toList(growable: false),
    budgetVersions: (json['boq_budgeting_versions'] as List? ?? [])
      .map((e) => BudgetLineUtilsBudgetVersion.fromJson(e as Map<String, dynamic>))
      .toList(growable: false),
    companies: (json['companies'] as List? ?? [])
      .map((e) => BudgetLineUtilsCompany.fromJson(e as Map<String, dynamic>))
      .toList(growable: false),
  );
}

class BudgetLineUtilsItemType {
  final String key;
  final String name;

  BudgetLineUtilsItemType({
    required this.key,
    required this.name,
  });

  factory BudgetLineUtilsItemType.fromJson(MapEntry<String, dynamic> json) => BudgetLineUtilsItemType(
    key: json.key,
    name: json.value,
  );
}

class BudgetLineUtilsItemCategory {
  final String uuid;
  final String code;
  final String companyId;
  final String companyName;
  final String name;
  final String? parentId;
  final String? parentName;
  final String valuationMethodKey;
  final String valuationMethodDisplay;
  final String? inventoryAccountId;
  final String? inventoryAccountName;
  final String? cogsAccountId;
  final String? cogsAccountName;
  final String? adjustmentAccountId;
  final String? adjustmentAccountName;
  final bool isActive;
  final int categoryPriority;

  BudgetLineUtilsItemCategory({
    required this.uuid,
    required this.code,
    required this.companyId,
    required this.companyName,
    required this.name,
    required this.parentId,
    required this.parentName,
    required this.valuationMethodKey,
    required this.valuationMethodDisplay,
    required this.inventoryAccountId,
    required this.inventoryAccountName,
    required this.cogsAccountId,
    required this.cogsAccountName,
    required this.adjustmentAccountId,
    required this.adjustmentAccountName,
    required this.isActive,
    required this.categoryPriority,
  });

  factory BudgetLineUtilsItemCategory.fromJson(Map<String, dynamic> json) => BudgetLineUtilsItemCategory(
    uuid: json['id'] ?? '',
    code: json['code'] ?? '',
    companyId: json['company'] ?? '',
    companyName: json['company_name'] ?? '',
    name: json['name'] ?? '',
    parentId: json['parent']?.toString(),
    parentName: json['parent_name']?.toString(),
    valuationMethodKey: json['valuation_method'] ?? '',
    valuationMethodDisplay: json['valuation_method_display'] ?? '',
    inventoryAccountId: json['inventory_account']?.toString(),
    inventoryAccountName: json['inventory_account_name']?.toString(),
    cogsAccountId: json['cogs_account']?.toString(),
    cogsAccountName: json['cogs_account_name']?.toString(),
    adjustmentAccountId: json['adjustment_account']?.toString(),
    adjustmentAccountName: json['adjustment_account_name']?.toString(),
    isActive: json['is_active'] ?? false,
    categoryPriority: json['category_priority'] ?? 0,
  );
}

class BudgetLineUtilsProject {
  final String code;
  final String name;

  BudgetLineUtilsProject({
    required this.code,
    required this.name,
  });

  factory BudgetLineUtilsProject.fromJson(Map<String, dynamic> json) => BudgetLineUtilsProject(
    code: json['project_code'] ?? '',
    name: json['project_name'] ?? '',
  );
}

class BudgetLineUtilsItemSubCategory {
  final String uuid;
  final String categoryId;
  final String categoryName;
  final String categoryCode;
  final String companyName;
  final String name;

  BudgetLineUtilsItemSubCategory({
    required this.uuid,
    required this.categoryId,
    required this.categoryName,
    required this.categoryCode,
    required this.companyName,
    required this.name,
  });

  factory BudgetLineUtilsItemSubCategory.fromJson(Map<String, dynamic> json) => BudgetLineUtilsItemSubCategory(
    uuid: json['id'] ?? '',
    categoryId: json['category'] ?? '',
    categoryName: json['category_name'] ?? '',
    categoryCode: json['category_code'] ?? '',
    companyName: json['company_name'] ?? '',
    name: json['name'] ?? '',
  );
}

class BudgetLineUtilsBoqHeaders {
  final int? pk;
  final String code;
  final String title;

  BudgetLineUtilsBoqHeaders({
    required this.pk,
    required this.code,
    required this.title,
  });

  factory BudgetLineUtilsBoqHeaders.fromJson(Map<String, dynamic> json) => BudgetLineUtilsBoqHeaders(
    pk: json['boq_header_pk'],
    code: json['boq_header_code'] ?? '',
    title: json['title'] ?? '',
  );
}

class BudgetLineUtilsLineItem {
  final int pk;
  final String code;

  BudgetLineUtilsLineItem({
    required this.pk,
    required this.code,
  });

  factory BudgetLineUtilsLineItem.fromJson(Map<String, dynamic> json) => BudgetLineUtilsLineItem(
    pk: json['boq_header_line_item_pk'],
    code: json['boq_header_line_item_code'],
  );
}

class BudgetLineUtilsBudgetHeader {
  final String pk;
  final String title;

  BudgetLineUtilsBudgetHeader({
    required this.pk,
    required this.title,
  });

  factory BudgetLineUtilsBudgetHeader.fromJson(Map<String, dynamic> json) => BudgetLineUtilsBudgetHeader(
    pk: json['boq_budgeting_header_pk'] ?? '',
    title: json['title'] ?? '',
  );
}

class BudgetLineUtilsBudgetVersion {
  final int pk;
  final int versionNo;

  BudgetLineUtilsBudgetVersion({
    required this.pk,
    required this.versionNo,
  });

  factory BudgetLineUtilsBudgetVersion.fromJson(Map<String, dynamic> json) => BudgetLineUtilsBudgetVersion(
    pk: json['boq_budget_version_pk'],
    versionNo: json['version_no'],
  );
}

class BudgetLineUtilsCompany {
  final String id;
  final String referenceId;
  final String companyName;

  BudgetLineUtilsCompany({
    required this.id,
    required this.referenceId,
    required this.companyName,
  });

  factory BudgetLineUtilsCompany.fromJson(Map<String, dynamic> json) => BudgetLineUtilsCompany(
    id: json['id'] ?? '',
    referenceId: (json['reference_id'] ?? '').toString(),
    companyName: json['company_name'] ?? '',
  );
}


class BudgetLineHistoryByIdData {
  final String uuid;
  final String budgetHeaderTitle;
  final int budgetHeaderVersion;
  final String boqItem;
  final String unit;
  final double plannedQuantity;
  final double plannedRate;
  final double plannedCost;
  final double consumption;

  BudgetLineHistoryByIdData({
    required this.uuid,
    required this.budgetHeaderTitle,
    required this.budgetHeaderVersion,
    required this.boqItem,
    required this.unit,
    required this.plannedQuantity,
    required this.plannedRate,
    required this.plannedCost,
    required this.consumption,
  });

  factory BudgetLineHistoryByIdData.fromJson(Map<String, dynamic> json) => BudgetLineHistoryByIdData(
    uuid: json['id'] ?? '',
    budgetHeaderTitle: json['boq_budgeting_header'] ?? '',
    budgetHeaderVersion: json['version_id'] ?? 1,
    boqItem: json['boq_item'] ?? '',
    unit: json['unit'] ?? '',
    plannedQuantity: json['planned_quantity'],
    plannedRate: json['planned_rate'],
    plannedCost: json['planned_cost'],
    consumption: json['consumption'],
  );
}

class BudgetLineFetchResponse {
  final int count;
  final int totalPages;
  final int currentPage;
  final String? next;
  final String? previous;
  final List<BudgetLineItemType> itemTypes;
  final BudgetLineGrandTotal grandTotal;
  final BudgetLinePageTotal pageTotal;

  BudgetLineFetchResponse({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.next,
    required this.previous,
    required this.itemTypes,
    required this.grandTotal,
    required this.pageTotal,
  });

  factory BudgetLineFetchResponse.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> results = json['results'];

    return BudgetLineFetchResponse(
      count: json['count'] ?? 0,
      totalPages: json['total_pages'] ?? 0,
      currentPage: json['current_page'] ?? 0,
      next: json['next'],
      previous: json['previous'],
      itemTypes: (results['item_types'] as List? ?? [])
        .map((e) => BudgetLineItemType.fromJson(e as Map<String, dynamic>))
        .toList(growable: false),
      grandTotal: BudgetLineGrandTotal.fromJson(results['grand_total'] as Map<String, dynamic>),
      pageTotal: BudgetLinePageTotal.fromJson(results['page_total'] as Map<String, dynamic>),
    );
  }
}

class BudgetLineGrandTotal {
  final double totalCost;
  final double totalQuantity;

  BudgetLineGrandTotal({
    required this.totalCost,
    required this.totalQuantity,
  });

  factory BudgetLineGrandTotal.fromJson(Map<String, dynamic> json) => BudgetLineGrandTotal(
    totalCost:json['total_cost'],
    totalQuantity: json['total_quantity'],
  );
}

class BudgetLinePageTotal {
  final double totalCost;
  final double totalQuantity;

  BudgetLinePageTotal({
    required this.totalCost,
    required this.totalQuantity,
  });

  factory BudgetLinePageTotal.fromJson(Map<String, dynamic> json) => BudgetLinePageTotal(
    totalCost: json['total_cost'],
    totalQuantity: json['total_quantity'],
  );
}

class BudgetLineItemType {
  final String name;
  final List<BudgetLineItemTypeCategory> categories;
  final double totalCost;
  final double totalQuantity;

  BudgetLineItemType({
    required this.name,
    required this.categories,
    required this.totalCost,
    required this.totalQuantity,
  });

  factory BudgetLineItemType.fromJson(Map<String, dynamic> json) {
    final itemTypeName = json.keys.first;
    final categoriesList = json[itemTypeName];

    return BudgetLineItemType(
      name: itemTypeName,
      categories: (categoriesList as List? ?? [])
        .map((e) => BudgetLineItemTypeCategory.fromJson(e as Map<String, dynamic>))
        .toList(growable: false),
      totalCost: double.parse(json['total_cost'].toString()),
      totalQuantity: double.parse(json['total_quantity'].toString()),
    );
  }
}

class BudgetLineItemTypeCategory {
  final String name;
  final List<BudgetLineListDetail> budgetLines;
  final double totalCost;
  final double totalQuantity;

  BudgetLineItemTypeCategory({
    required this.name,
    required this.budgetLines,
    required this.totalCost,
    required this.totalQuantity,
  });

  factory BudgetLineItemTypeCategory.fromJson(Map<String, dynamic> json) {
    final categoryName = json.keys.first;
    final Map<String, dynamic> categoryData = json[categoryName];

    return BudgetLineItemTypeCategory(
      name: categoryName,
      budgetLines: (categoryData['data'] as List? ?? [])
          .map((e) => BudgetLineListDetail.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      totalCost: double.parse(categoryData['total_cost'].toString()),
      totalQuantity: double.parse(categoryData['total_quantity'].toString()),
    );
  }
}

class BudgetLineListDetail {
  final String uuid;
  final String budgetHeaderTitle;
  final String budgetHeaderVersion;
  final BudgetLineBoqItem boqItem;
  final BudgetBoqItemCategory boqItemCategory;
  final BudgetBoqItemSubCategory boqItemSubCategory;
  final String boqItemType;
  final double plannedQuantity;
  final double plannedRate;
  final double plannedCost;
  final double consumption;

  BudgetLineListDetail({
    required this.uuid,
    required this.budgetHeaderTitle,
    required this.budgetHeaderVersion,
    required this.boqItem,
    required this.boqItemCategory,
    required this.boqItemSubCategory,
    required this.boqItemType,
    required this.plannedQuantity,
    required this.plannedRate,
    required this.plannedCost,
    required this.consumption,
  });

  factory BudgetLineListDetail.fromJson(Map<String, dynamic> json) => BudgetLineListDetail(
    uuid: json['id'] ?? '',
    budgetHeaderTitle: json['budget_header_title'] ?? '',
    budgetHeaderVersion: json['budget_header_version'] ?? '',
    boqItem: BudgetLineBoqItem.fromJson(json['boq_item'] as Map<String, dynamic>),
    boqItemCategory: BudgetBoqItemCategory.fromJson(json['boq_item_category'] as Map<String, dynamic>),
    boqItemSubCategory: BudgetBoqItemSubCategory.fromJson(json['boq_item_sub_category'] as Map<String, dynamic>),
    boqItemType: json['boq_item_type'] ?? '',
    plannedQuantity: double.parse(json['planned_quantity']),
    plannedRate: double.parse(json['planned_rate']),
    plannedCost: double.parse(json['planned_cost']),
    consumption: double.parse(json['consumption']),
  );
}



class BudgetLineBoqItem {
  final String uuid;
  final String sku;
  final String company;
  final String companyName;
  final String subCategory;
  final String categoryName;
  final String categoryCode;
  final String subCategoryName;
  final String name;
  final String baseUom;
  final String baseUomName;
  final String baseUomSymbol;
  final String purchaseUom;
  final String purchaseUomName;
  final String purchaseUomSymbol;
  final String saleUom;
  final String saleUomName;
  final String saleUomSymbol;
  final bool isStockItem;
  final bool isService;
  final bool isProducible;
  final bool isTool;
  final String minStockLevel;
  final String reorderQty;
  final bool isBatchTracked;
  final bool isSerialTracked;
  final bool isActive;


  BudgetLineBoqItem({
    required this.uuid,
    required this.sku,
    required this.company,
    required this.companyName,
    required this.subCategory,
    required this.categoryName,
    required this.categoryCode,
    required this.subCategoryName,
    required this.name,
    required this.baseUom,
    required this.baseUomName,
    required this.baseUomSymbol,
    required this.purchaseUom,
    required this.purchaseUomName,
    required this.purchaseUomSymbol,
    required this.saleUom,
    required this.saleUomName,
    required this.saleUomSymbol,
    required this.isStockItem,
    required this.isService,
    required this.isProducible,
    required this.isTool,
    required this.minStockLevel,
    required this.reorderQty,
    required this.isBatchTracked,
    required this.isSerialTracked,
    required this.isActive,
  });

  factory BudgetLineBoqItem.fromJson(Map<String, dynamic> json) => BudgetLineBoqItem(
    uuid: json['id'] ?? '',
    sku: json['sku'] ?? '',
    company: json['company'] ?? '',
    companyName: json['company_name'] ?? '',
    subCategory: json['sub_category'] ?? '',
    categoryName: json['category_name'] ?? '',
    categoryCode: json['category_code'] ?? '',
    subCategoryName: json['sub_category_name'] ?? '',
    name: json['name'] ?? '',
    baseUom: json['base_uom'] ?? '',
    baseUomName: json['base_uom_name'] ?? '',
    baseUomSymbol: json['base_uom_symbol'] ?? '',
    purchaseUom: json['purchase_uom'] ?? '',
    purchaseUomName: json['purchase_uom_name'] ?? '',
    purchaseUomSymbol: json['purchase_uom_symbol'] ?? '',
    saleUom: json['sale_uom'] ?? '',
    saleUomName: json['sale_uom_name'] ?? '',
    saleUomSymbol: json['sale_uom_symbol'] ?? '',
    isStockItem: json['is_stock_item'] ?? false,
    isService: json['is_service'] ?? false,
    isProducible: json['is_producible'] ?? false,
    isTool: json['is_tool'] ?? false,
    minStockLevel: json['min_stock_level'] ?? '',
    reorderQty: json['reorder_qty'] ?? '',
    isBatchTracked: json['is_batch_tracked'] ?? false,
    isSerialTracked: json['is_serial_tracked'] ?? false,
    isActive: json['is_active'] ?? false,
  );
}

class BudgetBoqItemCategory {
  final String uuid;
  final String name;

  BudgetBoqItemCategory({
    required this.uuid,
    required this.name,
  });

  factory BudgetBoqItemCategory.fromJson(Map<String, dynamic> json) => BudgetBoqItemCategory(
    uuid: json['item_category_id'] ?? '',
    name: json['item_category_name'] ?? '',
  );
}

class BudgetBoqItemSubCategory {
  final String uuid;
  final String name;

  BudgetBoqItemSubCategory({
    required this.uuid,
    required this.name,
  });

  factory BudgetBoqItemSubCategory.fromJson(Map<String, dynamic> json) => BudgetBoqItemSubCategory(
    uuid: json['item_sub_category_id'] ?? '',
    name: json['item_sub_category_name'] ?? '',
  );
}

class BudgetLineDetail {
  final String uuid;
  final String budgetHeaderTitle;
  final String budgetHeaderVersion;
  final String boqItemType;
  final BudgetLineBoqItemDetail boqItem;
  final BudgetLineUnitDetail unit;
  final double plannedQuantity;
  final double plannedRate;
  final double plannedCost;
  final double consumption;

  BudgetLineDetail ({
    required this.uuid,
    required this.budgetHeaderTitle,
    required this.budgetHeaderVersion,
    required this.boqItemType,
    required this.boqItem,
    required this.unit,
    required this.plannedQuantity,
    required this.plannedRate,
    required this.plannedCost,
    required this.consumption,
  });

  factory BudgetLineDetail.fromJson(Map<String, dynamic> json) => BudgetLineDetail(
    uuid: json['id'] ?? '',
    budgetHeaderTitle: json['budget_header_title'] ?? '',
    budgetHeaderVersion: json['budget_header_version'] ?? '',
    boqItemType: json['boq_item_type'] ?? '',
    boqItem: BudgetLineBoqItemDetail.fromJson(json['boq_item'] as Map<String, dynamic>),
    unit: BudgetLineUnitDetail.fromJson(json['unit'] as Map<String, dynamic>),
    plannedQuantity: double.parse(json['planned_quantity']),
    plannedRate: double.parse(json['planned_rate']),
    plannedCost: double.parse(json['planned_cost']),
    consumption: double.parse(json['consumption']),
  );
}

class BudgetLineUnitDetail {
  final String uuid;
  final String companyId;
  final String companyName;
  final String name;
  final String symbol;

  BudgetLineUnitDetail({
    required this.uuid,
    required this.companyId,
    required this.companyName,
    required this.name,
    required this.symbol,
  });

  factory BudgetLineUnitDetail.fromJson(Map<String, dynamic> json) => BudgetLineUnitDetail(
    uuid: json['id'] ?? '',
    companyId: json['company_id'] ?? '',
    companyName: json['company_name'] ?? '',
    name: json['name'] ?? '',
    symbol: json['symbol'] ?? '',
  );
}

class BudgetLineBoqItemDetail {
  final String uuid;
  final String companyId;
  final String companyName;
  final BudgetBoqItemCategoryDetail category;
  final String? subCategoryUuid;
  final BudgetBoqItemSubCategoryDetail subCategory;
  final String? baseUomUuid;
  final BudgetBoqItemUomDetail baseUomDetail;
  final String? purchaseUomUuid;
  final BudgetBoqItemUomDetail purchaseUomDetail;
  final String? saleUomUuid;
  final BudgetBoqItemUomDetail saleUomDetail;
  final String name;
  final String sku;
  final bool isStockItem;
  final bool isService;
  final bool isProducible;
  final bool isTool;
  final String minStockLevel;
  final String reorderQty;
  final bool isBatchTracked;
  final bool isSerialTracked;
  final bool isActive;

  BudgetLineBoqItemDetail({
    required this.uuid,
    required this.companyId,
    required this.companyName,
    required this.category,
    this.subCategoryUuid,
    required this.subCategory,
    this.baseUomUuid,
    required this.baseUomDetail,
    this.purchaseUomUuid,
    required this.purchaseUomDetail,
    this.saleUomUuid,
    required this.saleUomDetail,
    required this.name,
    required this.sku,
    required this.isStockItem,
    required this.isService,
    required this.isProducible,
    required this.isTool,
    required this.minStockLevel,
    required this.reorderQty,
    required this.isBatchTracked,
    required this.isSerialTracked,
    required this.isActive,
  });

  factory BudgetLineBoqItemDetail.fromJson(Map<String, dynamic> json) => BudgetLineBoqItemDetail(
    uuid: json['id'] ?? '',
    companyId: json['company'] ?? '',
    companyName: json['company_name'] ?? '',
    category: BudgetBoqItemCategoryDetail.fromJson(json['category'] as Map<String, dynamic>),
    subCategoryUuid: json['sub_category']?.toString(),
    subCategory: BudgetBoqItemSubCategoryDetail.fromJson(json['sub_category_detail'] as Map<String, dynamic>),
    baseUomUuid: json['base_uom']?.toString(),
    baseUomDetail: BudgetBoqItemUomDetail.fromJson(json['base_uom_detail'] as Map<String, dynamic>),
    purchaseUomUuid: json['purchase_uom']?.toString(),
    purchaseUomDetail: BudgetBoqItemUomDetail.fromJson(json['purchase_uom_detail'] as Map<String, dynamic>),
    saleUomUuid: json['sale_uom']?.toString(),
    saleUomDetail: BudgetBoqItemUomDetail.fromJson(json['sale_uom_detail'] as Map<String, dynamic>),
    name: json['name'] ?? '',
    sku: json['sku'] ?? '',
    isStockItem: json['is_stock_item'] ?? false,
    isService: json['is_service'] ?? false,
    isProducible: json['is_producible'] ?? false,
    isTool: json['is_tool'] ?? false,
    minStockLevel: json['min_stock_level'] ?? '',
    reorderQty: json['reorder_qty'] ?? '',
    isBatchTracked: json['is_batch_tracked'] ?? false,
    isSerialTracked: json['is_serial_tracked'] ?? false,
    isActive: json['is_active'] ?? false,
  );
}

class BudgetBoqItemCategoryDetail {
  final String uuid;
  final String code;
  final String name;

  BudgetBoqItemCategoryDetail({
    required this.uuid,
    required this.code,
    required this.name,
  });

  factory BudgetBoqItemCategoryDetail.fromJson(Map<String, dynamic> json) => BudgetBoqItemCategoryDetail(
    uuid: json['id'] ?? '',
    code: json['code'] ?? '',
    name: json['name'] ?? '',
  );
}

class BudgetBoqItemSubCategoryDetail {
  final String uuid;
  final String name;

  BudgetBoqItemSubCategoryDetail({
    required this.uuid,
    required this.name,
  });

  factory BudgetBoqItemSubCategoryDetail.fromJson(Map<String, dynamic> json) => BudgetBoqItemSubCategoryDetail(
    uuid: json['id'] ?? '',
    name: json['name'] ?? '',
  );
}

class BudgetBoqItemUomDetail {
  final String uuid;
  final String name;
  final String symbol;

  BudgetBoqItemUomDetail({
    required this.uuid,
    required this.name,
    required this.symbol,
  });

  factory BudgetBoqItemUomDetail.fromJson(Map<String, dynamic> json) => BudgetBoqItemUomDetail(
    uuid: json['id'] ?? '',
    name: json['name'] ?? '',
    symbol: json['symbol'] ?? '',
  );
}