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
    latestVersionPk: json['latest_version_pk'] ?? 1,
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

  Future<String?> unsubmitBudgetHeader({required String id}) async {
    final response = await _apiService.post(
      ApiEndpoints.budgetHeaderUnsubmit(id),
      const <String, dynamic>{},
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.statusCode! >= 200 && response.statusCode! < 300 ? response.data : null);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return _apiService.extractMessage(decoded) ?? decoded['message']?.toString();
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to unsubmit budget header',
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
}


class BudgetLineResponse {
  final int count;
  final int totalPages;
  final int currentPage;
  final String? next;
  final String? previous;
  final List<BudgetLineItemTypeCategory> itemTypes;
  final BudgetLineGrandTotal grandTotal;
  final BudgetLinePageTotal pageTotal;

  BudgetLineResponse({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.next,
    required this.previous,
    required this.itemTypes,
    required this.grandTotal,
    required this.pageTotal,
  });

  factory BudgetLineResponse.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> results = json['results'];

    return BudgetLineResponse(
      count: json['count'] ?? 0,
      totalPages: json['total_pages'] ?? 0,
      currentPage: json['current_page'] ?? 0,
      next: json['next'],
      previous: json['previous'],
      itemTypes: (results['item_types'] as List? ?? [])
        .map((e) => BudgetLineItemTypeCategory.fromJson(e as Map<String, dynamic>))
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
    totalCost: double.parse(json['total_cost']),
    totalQuantity: double.parse(json['total_quantity']),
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
    totalCost: double.parse(json['total_cost']),
    totalQuantity: double.parse(json['total_quantity']),
  );
}

class BudgetLineItemTypeCategory {
  final String name;
  final List<BudgetLineItemTypeSubCategory> subCategories;
  final double totalCost;
  final double totalQuantity;

  BudgetLineItemTypeCategory({
    required this.name,
    required this.subCategories,
    required this.totalCost,
    required this.totalQuantity,
  });

  factory BudgetLineItemTypeCategory.fromJson(Map<String, dynamic> json) {
    final categoryName = json.keys.first;
    final Map<String, dynamic> categoryData = json[categoryName];

    return BudgetLineItemTypeCategory(
      name: categoryName,
      subCategories: (categoryData['data'] as List? ?? [])
        .map((e) => BudgetLineItemTypeSubCategory.fromJson(e as Map<String, dynamic>))
        .toList(growable: false),
      totalCost: double.parse(categoryData['total_cost']),
      totalQuantity: double.parse(categoryData['total_quantity']),
    );
  }
}

class BudgetLineItemTypeSubCategory {
  final String name;
  final List<BudgetLineDetail> budgetLines;
  final double totalCost;
  final double totalQuantity;

  BudgetLineItemTypeSubCategory({
    required this.name,
    required this.budgetLines,
    required this.totalCost,
    required this.totalQuantity,
  });

  factory BudgetLineItemTypeSubCategory.fromJson(Map<String, dynamic> json) {
    final categoryName = json.keys.first;
    final Map<String, dynamic> subCategoryData = json[categoryName];

    return BudgetLineItemTypeSubCategory(
      name: categoryName,
      budgetLines: (subCategoryData['data'] as List? ?? [])
        .map((e) => BudgetLineDetail.fromJson(e as Map<String, dynamic>))
        .toList(growable: false),
      totalCost: double.parse(subCategoryData['total_cost']),
      totalQuantity: double.parse(subCategoryData['total_quantity']),
    );
  }
}

class BudgetLineDetail {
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

  BudgetLineDetail({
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

  factory BudgetLineDetail.fromJson(Map<String, dynamic> json) => BudgetLineDetail(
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