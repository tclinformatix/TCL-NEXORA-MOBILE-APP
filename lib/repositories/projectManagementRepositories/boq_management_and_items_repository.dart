import 'package:nexora/utils/api_endpoints.dart';

import '../../models/audit_history_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_exception.dart';

// ─── Utils models ──────────────────────────────────────────────────────────────

class BoqCompany {
  final String id;
  final String referenceId;
  final String companyName;

  BoqCompany({required this.id, required this.referenceId, required this.companyName});

  factory BoqCompany.fromJson(Map<String, dynamic> json) => BoqCompany(
    id: json['id'] ?? '',
    referenceId: (json['reference_id'] ?? '').toString(),
    companyName: json['company_name'] ?? '',
  );
}

class BoqProject {
  final String projectCode;
  final String projectName;
  final String? shortName;
  final String projectTypeName;
  final String companyName;
  final int worksCount;

  BoqProject({
    required this.projectCode,
    required this.projectName,
    this.shortName,
    required this.projectTypeName,
    required this.companyName,
    required this.worksCount,
  });

  factory BoqProject.fromJson(Map<String, dynamic> json) => BoqProject(
    projectCode: json['project_code'] ?? '',
    projectName: json['project_name'] ?? '',
    shortName: json['short_name']?.toString(),
    projectTypeName: json['project_type_name'] ?? '',
    companyName: json['company_name'] ?? '',
    worksCount: json['works_count'] ?? 0,
  );
}

class BoqProjectWork {
  final String projectWorkId;
  final String projectWorkName;
  final String projectName;
  final String projectCode;
  final String projectWorkStatus;
  final String statusDisplay;
  final int? boqHeaderPk;

  BoqProjectWork({
    required this.projectWorkId,
    required this.projectWorkName,
    required this.projectName,
    required this.projectCode,
    required this.projectWorkStatus,
    required this.statusDisplay,
    this.boqHeaderPk,
  });

  factory BoqProjectWork.fromJson(Map<String, dynamic> json) => BoqProjectWork(
    projectWorkId: json['project_work_id'] ?? '',
    projectWorkName: json['project_work_name'] ?? '',
    projectName: json['project_name'] ?? '',
    projectCode: json['project_code'] ?? '',
    projectWorkStatus: json['project_work_status'] ?? '',
    statusDisplay: json['status_display'] ?? '',
    boqHeaderPk: json['boq_header_pk'] as int?,
  );
}

class BoqHeaderUtils {
  final List<BoqCompany> companies;
  final List<String> statuses;
  final List<BoqProject> projects;
  final List<BoqProjectWork> projectWorks;

  BoqHeaderUtils({
    required this.companies,
    required this.statuses,
    required this.projects,
    required this.projectWorks,
  });

  factory BoqHeaderUtils.fromJson(Map<String, dynamic> json) => BoqHeaderUtils(
    companies: (json['companies'] as List? ?? [])
        .map((e) => BoqCompany.fromJson(e as Map<String, dynamic>))
        .toList(growable: false),
    statuses: (json['boq_header_statuses'] as List? ?? [])
        .map((e) => e.toString())
        .toList(growable: false),
    projects: (json['projects'] as List? ?? [])
        .map((e) => BoqProject.fromJson(e as Map<String, dynamic>))
        .toList(growable: false),
    projectWorks: (json['project_works'] as List? ?? [])
        .map((e) => BoqProjectWork.fromJson(e as Map<String, dynamic>))
        .toList(growable: false),
  );
}

// ─── BOQ Header models ─────────────────────────────────────────────────────────

class BoqHeaderListItem {
  final int id;
  final String code;
  final String title;
  final int version;
  final String status;
  final String statusDisplay;
  final String projectName;
  final String projectCode;
  final String projectWorkName;
  final String projectWorkId;
  final String createdAt;
  final String updatedAt;

  BoqHeaderListItem({
    required this.id,
    required this.code,
    required this.title,
    required this.version,
    required this.status,
    required this.statusDisplay,
    required this.projectName,
    required this.projectCode,
    required this.projectWorkName,
    required this.projectWorkId,
    required this.createdAt,
    required this.updatedAt,
  });

  factory BoqHeaderListItem.fromJson(Map<String, dynamic> json) => BoqHeaderListItem(
    id: json['id'] ?? 0,
    code: json['code'] ?? '',
    title: json['title'] ?? '',
    version: json['version'] ?? 1,
    status: json['status'] ?? '',
    statusDisplay: json['status_display'] ?? '',
    projectName: json['project_name'] ?? '',
    projectCode: json['project_code'] ?? '',
    projectWorkName: json['project_work_name'] ?? '',
    projectWorkId: json['project_work_id'] ?? '',
    createdAt: json['created_at'] ?? '',
    updatedAt: json['updated_at'] ?? '',
  );
}

class FetchBoqHeadersResponse {
  final int count;
  final int totalPages;
  final int currentPage;
  final String? next;
  final String? previous;
  final List<BoqHeaderListItem> results;

  FetchBoqHeadersResponse({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.next,
    required this.previous,
    required this.results,
  });

  factory FetchBoqHeadersResponse.fromJson(Map<String, dynamic> json) => FetchBoqHeadersResponse(
    count: json['count'] ?? 0,
    totalPages: json['total_pages'] ?? 0,
    currentPage: json['current_page'] ?? 0,
    next: json['next'],
    previous: json['previous'],
    results: (json['results'] as List? ?? [])
        .map((e) => BoqHeaderListItem.fromJson(e as Map<String, dynamic>))
        .toList(growable: false),
  );
}

class BoqHeaderDetailProject {
  final String projectCode;
  final String projectName;
  final String? shortName;
  final String? projectValue;
  final String projectType;

  BoqHeaderDetailProject({
    required this.projectCode,
    required this.projectName,
    this.shortName,
    this.projectValue,
    required this.projectType,
  });

  factory BoqHeaderDetailProject.fromJson(Map<String, dynamic> json) => BoqHeaderDetailProject(
    projectCode: json['project_code'] ?? '',
    projectName: json['project_name'] ?? '',
    shortName: json['short_name']?.toString(),
    projectValue: json['project_value']?.toString(),
    projectType: json['project_type'] ?? '',
  );
}

class BoqHeaderDetailProjectWork {
  final String projectWorkId;
  final String projectWorkName;
  final String projectWorkStatus;
  final String statusDisplay;
  final String? expectedDeliveryDate;

  BoqHeaderDetailProjectWork({
    required this.projectWorkId,
    required this.projectWorkName,
    required this.projectWorkStatus,
    required this.statusDisplay,
    this.expectedDeliveryDate,
  });

  factory BoqHeaderDetailProjectWork.fromJson(Map<String, dynamic> json) => BoqHeaderDetailProjectWork(
    projectWorkId: json['project_work_id'] ?? '',
    projectWorkName: json['project_work_name'] ?? '',
    projectWorkStatus: json['project_work_status'] ?? '',
    statusDisplay: json['status_display'] ?? '',
    expectedDeliveryDate: json['expected_delivery_date']?.toString(),
  );
}

class BoqHeaderDetail {
  final int id;
  final String code;
  final String title;
  final int version;
  final String status;
  final String statusDisplay;
  final BoqHeaderDetailProject? project;
  final BoqHeaderDetailProjectWork? projectWork;
  final String createdAt;
  final String updatedAt;

  BoqHeaderDetail({
    required this.id,
    required this.code,
    required this.title,
    required this.version,
    required this.status,
    required this.statusDisplay,
    this.project,
    this.projectWork,
    required this.createdAt,
    required this.updatedAt,
  });

  factory BoqHeaderDetail.fromJson(Map<String, dynamic> json) => BoqHeaderDetail(
    id: json['id'] ?? 0,
    code: json['code'] ?? '',
    title: json['title'] ?? '',
    version: json['version'] ?? 1,
    status: json['status'] ?? '',
    statusDisplay: json['status_display'] ?? '',
    project: json['project'] != null
        ? BoqHeaderDetailProject.fromJson(json['project'] as Map<String, dynamic>)
        : null,
    projectWork: json['project_work'] != null
        ? BoqHeaderDetailProjectWork.fromJson(json['project_work'] as Map<String, dynamic>)
        : null,
    createdAt: json['created_at'] ?? '',
    updatedAt: json['updated_at'] ?? '',
  );
}

class BoqHeaderHistoryByIdData {
  final String code;
  final String boqHeaderStatus;
  final String projectName;
  final String projectCode;
  final String projectWorkName;
  final String title;
  final int version;

  BoqHeaderHistoryByIdData({
    required this.code,
    required this.boqHeaderStatus,
    required this.projectName,
    required this.projectCode,
    required this.projectWorkName,
    required this.title,
    required this.version,
  });

  factory BoqHeaderHistoryByIdData.fromJson(Map<String, dynamic> json) => BoqHeaderHistoryByIdData(
    code: json['code'] ?? '',
    boqHeaderStatus: json['boq_header_status'] ?? '',
    projectName: json['project_name'] ?? '',
    projectCode: json['project_code'] ?? '',
    projectWorkName: json['project_work_name'] ?? '',
    title: json['title'] ?? '',
    version: json['version'] ?? 1,
  );
}

// ─── BOQ Line Item models ──────────────────────────────────────────────────────

class BoqWorkBreakdown {
  final int pk;
  final String workType;
  final String name;
  final String code;

  BoqWorkBreakdown({required this.pk, required this.workType, required this.name, required this.code});

  factory BoqWorkBreakdown.fromJson(Map<String, dynamic> json) => BoqWorkBreakdown(
    pk: json['pk'] ?? 0,
    workType: json['work_type'] ?? '',
    name: json['name'] ?? '',
    code: json['code'] ?? '',
  );
}

class BoqLineItemListItem {
  final int id;
  final String boqHeaderTitle;
  final String workType;
  final String workBreakdownName;
  final String workBreakdownCode;
  final String code;
  final String description;
  final String unit;
  final double? quantity;
  final double? rate;
  final double? estimatedCost;
  final String? itemName;
  final String boqBudgetingHeaderPk;
  final String? referenceToClientBoq;
  final String createdAt;
  final String updatedAt;

  BoqLineItemListItem({
    required this.id,
    required this.boqHeaderTitle,
    required this.workType,
    required this.workBreakdownName,
    required this.workBreakdownCode,
    required this.code,
    required this.description,
    required this.unit,
    required this.quantity,
    required this.rate,
    required this.estimatedCost,
    this.itemName,
    required this.boqBudgetingHeaderPk,
    this.referenceToClientBoq,
    required this.createdAt,
    required this.updatedAt,
  });

  factory BoqLineItemListItem.fromJson(Map<String, dynamic> json) => BoqLineItemListItem(
    id: json['id'] ?? 0,
    boqHeaderTitle: json['boq_header_title'] ?? '',
    workType: json['work_type'] ?? '',
    workBreakdownName: json['work_breakdown_name'] ?? '',
    workBreakdownCode: json['work_breakdown_code'] ?? '',
    code: json['code'] ?? '',
    description: json['description'] ?? '',
    unit: json['unit'] ?? '',
    quantity: double.tryParse(json['quantity']),
    rate: double.tryParse(json['rate']),
    estimatedCost: double.tryParse(json['estimated_cost']),
    itemName: json['item_name']?.toString(),
    referenceToClientBoq: json['reference_to_client_BOQ']?.toString(),
    boqBudgetingHeaderPk: json['boq_budgeting_header_pk'] ?? '',
    createdAt: json['created_at'] ?? '',
    updatedAt: json['updated_at'] ?? '',
  );
}

class BoqLineItemDetail {
  final int id;
  final String boqHeaderPk;
  final String projectCode;
  final String boqHeaderTitle;
  final String boqHeaderVersion;
  final BoqWorkBreakdown? workBreakdown;
  final String code;
  final String? description;
  final String unit;
  final double? quantity;
  final double? rate;
  final double? estimatedCost;
  final String? itemName;
  final String? referenceToClientBoq;
  final String createdAt;
  final String updatedAt;

  BoqLineItemDetail({
    required this.id,
    required this.boqHeaderPk,
    required this.projectCode,
    required this.boqHeaderTitle,
    required this.boqHeaderVersion,
    this.workBreakdown,
    required this.code,
    this.description,
    required this.unit,
    required this.quantity,
    required this.rate,
    required this.estimatedCost,
    this.itemName,
    this.referenceToClientBoq,
    required this.createdAt,
    required this.updatedAt,
  });

  factory BoqLineItemDetail.fromJson(Map<String, dynamic> json) => BoqLineItemDetail(
    id: json['id'] ?? 0,
    boqHeaderPk: json['boq_header_pk'] ?? '',
    projectCode: json['project_code'] ?? '',
    boqHeaderTitle: json['boq_header_title'] ?? '',
    boqHeaderVersion: (json['boq_header_version'] ?? '').toString(),
    workBreakdown: json['work_breakdown'] != null
        ? BoqWorkBreakdown.fromJson(json['work_breakdown'] as Map<String, dynamic>)
        : null,
    code: json['code'] ?? '',
    description: json['description']?.toString(),
    unit: json['unit'] ?? '',
    quantity: double.tryParse(json['quantity']),
    rate: double.tryParse(json['rate']),
    estimatedCost: double.tryParse(json['estimated_cost']),
    itemName: json['item_name']?.toString(),
    referenceToClientBoq: json['reference_to_client_BOQ']?.toString(),
    createdAt: json['created_at'] ?? '',
    updatedAt: json['updated_at'] ?? '',
  );
}

class BoqLineItemHistoryByIdData {
  final String boqHeaderTitle;
  final int boqHeaderVersion;
  final String? description;
  final String? quantity;
  final String? rate;
  final String? estimatedCost;

  BoqLineItemHistoryByIdData({
    required this.boqHeaderTitle,
    required this.boqHeaderVersion,
    this.description,
    this.quantity,
    this.rate,
    this.estimatedCost,
  });

  factory BoqLineItemHistoryByIdData.fromJson(Map<String, dynamic> json) => BoqLineItemHistoryByIdData(
    boqHeaderTitle: json['boq_header_title'] ?? '',
    boqHeaderVersion: json['boq_header_version'] ?? 1,
    description: json['description']?.toString(),
    quantity: json['quantity']?.toString(),
    rate: json['rate']?.toString(),
    estimatedCost: json['estimated_cost']?.toString(),
  );
}

class BoqWorkBreakdownUtils {
  final int pk;
  final String name;
  final String code;

  BoqWorkBreakdownUtils({required this.pk, required this.name, required this.code});

  factory BoqWorkBreakdownUtils.fromJson(Map<String, dynamic> json) => BoqWorkBreakdownUtils(
    pk: json['pk'] ?? 0,
    name: json['name'] ?? '',
    code: json['code'] ?? '',
  );
}

class BoqLineItemUnit {
  final String pk;
  final String name;
  final String symbol;

  BoqLineItemUnit({required this.pk, required this.name, required this.symbol});

  factory BoqLineItemUnit.fromJson(Map<String, dynamic> json) => BoqLineItemUnit(
    pk: json['pk']?.toString() ?? '',
    name: json['name'] ?? '',
    symbol: json['symbol'] ?? '',
  );
}

class BoqLineItemProject {
  final String pk;
  final String name;
  final String code;

  BoqLineItemProject({required this.pk, required this.name, required this.code});

  factory BoqLineItemProject.fromJson(Map<String, dynamic> json) => BoqLineItemProject(
    pk: json['pk']?.toString() ?? '',
    name: json['name'] ?? '',
    code: json['code'] ?? '',
  );
}

class BoqLineItemBoqHeader {
  final int pk;
  final String title;
  final String code;

  BoqLineItemBoqHeader({required this.pk, required this.title, required this.code});

  factory BoqLineItemBoqHeader.fromJson(Map<String, dynamic> json) => BoqLineItemBoqHeader(
    pk: json['pk'],
    title: json['name'] ?? '',
    code: json['code'] ?? '',
  );
}

class BoqLineItemUtils {
  final List<BoqCompany> companies;
  final List<BoqWorkBreakdownUtils> workBreakdown;
  final List<BoqLineItemUnit> units;
  final List<BoqLineItemProject>? projects;
  final List<BoqLineItemBoqHeader>? boqHeaders;

  BoqLineItemUtils({required this.companies, required this.workBreakdown, required this.units, this.projects, this.boqHeaders});

  factory BoqLineItemUtils.fromJson(Map<String, dynamic> json) => BoqLineItemUtils(
    companies: (json['companies'] as List? ?? [])
        .map((e) => BoqCompany.fromJson(e as Map<String, dynamic>))
        .toList(growable: false),
    workBreakdown: (json['work_breakdown'] as List? ?? [])
        .map((e) => BoqWorkBreakdownUtils.fromJson(e as Map<String, dynamic>))
        .toList(growable: false),
    units: (json['units'] as List? ?? [])
        .map((e) => BoqLineItemUnit.fromJson(e as Map<String, dynamic>))
        .toList(growable: false),
    projects: (json['projects'] as List? ?? [])
        .map((e) => BoqLineItemProject.fromJson(e as Map<String, dynamic>))
        .toList(growable: false),
    boqHeaders: (json['boq_headers'] as List? ?? [])
        .map((e) => BoqLineItemBoqHeader.fromJson(e as Map<String, dynamic>))
        .toList(growable: false),
  );
}

class FetchBoqLineItemsResponse {
  final int count;
  final int totalPages;
  final int currentPage;
  final String? next;
  final String? previous;
  final List<BoqLineItemListItem> results;

  FetchBoqLineItemsResponse({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.next,
    required this.previous,
    required this.results,
  });

  factory FetchBoqLineItemsResponse.fromJson(Map<String, dynamic> json) => FetchBoqLineItemsResponse(
    count: json['count'] ?? 0,
    totalPages: json['total_pages'] ?? 0,
    currentPage: json['current_page'] ?? 0,
    next: json['next'],
    previous: json['previous'],
    results: (json['results'] as List? ?? [])
        .map((e) => BoqLineItemListItem.fromJson(e as Map<String, dynamic>))
        .toList(growable: false),
  );
}

// ─── Repository ────────────────────────────────────────────────────────────────

class BoqManagementRepository {
  final ApiService _apiService;
  final BackendSource backend;

  BoqManagementRepository({
    required ApiService apiService,
    this.backend = BackendSource.erp,
  }) : _apiService = apiService;

  // ─── Utils ─────────────────────────────────────────────────────────────────

  Future<BoqHeaderUtils> fetchBoqHeaderUtils({String? companyId, String? projectCode}) async {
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
      return BoqHeaderUtils.fromJson(decoded);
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
