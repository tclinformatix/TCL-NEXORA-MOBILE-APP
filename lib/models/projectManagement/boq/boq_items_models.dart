import '../../utils_company_model.dart';
import 'boq_utils_models.dart';
import 'package:nexora/utils/json_read.dart';

class BoqLineItemWorkBreakdown {
  final int pk;
  final String workType;
  final String name;
  final String code;

  BoqLineItemWorkBreakdown({required this.pk, required this.workType, required this.name, required this.code});

  factory BoqLineItemWorkBreakdown.fromJson(Map<String, dynamic> json) => BoqLineItemWorkBreakdown(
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
  final String itemName;
  final String? boqBudgetingHeaderPk;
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
    required this.itemName,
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
    quantity: jsonDoubleOrNull(json['quantity']),
    rate: jsonDoubleOrNull(json['rate']),
    estimatedCost: jsonDoubleOrNull(json['estimated_cost']),
    itemName: json['item_name']?.toString() ?? 'N/A',
    referenceToClientBoq: json['reference_to_client_BOQ']?.toString(),
    boqBudgetingHeaderPk: json['boq_budgeting_header_pk'],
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
  final BoqLineItemWorkBreakdown workBreakdown;
  final String code;
  final String? description;
  final String unit;
  final double? quantity;
  final double? rate;
  final double? estimatedCost;
  final String itemName;
  final String? referenceToClientBoq;
  final String createdAt;
  final String updatedAt;

  BoqLineItemDetail({
    required this.id,
    required this.boqHeaderPk,
    required this.projectCode,
    required this.boqHeaderTitle,
    required this.boqHeaderVersion,
    required this.workBreakdown,
    required this.code,
    this.description,
    required this.unit,
    required this.quantity,
    required this.rate,
    required this.estimatedCost,
    required this.itemName,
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
    workBreakdown: BoqLineItemWorkBreakdown.fromJson(jsonMap(json['work_breakdown'])),
    code: json['code'] ?? '',
    description: json['description']?.toString(),
    unit: json['unit'] ?? '',
    quantity: jsonDoubleOrNull(json['quantity']),
    rate: jsonDoubleOrNull(json['rate']),
    estimatedCost: jsonDoubleOrNull(json['estimated_cost']),
    itemName: jsonString(json['item_name']),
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
    pk: jsonInt(json['pk']),
    title: json['name'] ?? '',
    code: json['code'] ?? '',
  );
}

class BoqLineItemUtils {
  final List<UtilsCompanyModel> companies;
  final List<BoqWorkBreakdownUtilsModel> workBreakdown;
  final List<BoqLineItemUnit> units;
  final List<BoqLineItemProject>? projects;
  final List<BoqLineItemBoqHeader>? boqHeaders;

  BoqLineItemUtils({required this.companies, required this.workBreakdown, required this.units, this.projects, this.boqHeaders});

  factory BoqLineItemUtils.fromJson(Map<String, dynamic> json) => BoqLineItemUtils(
    companies: (json['companies'] as List? ?? [])
        .map((e) => UtilsCompanyModel.fromJson(e as Map<String, dynamic>))
        .toList(growable: false),
    workBreakdown: (json['work_breakdown'] as List? ?? [])
        .map((e) => BoqWorkBreakdownUtilsModel.fromJson(e as Map<String, dynamic>))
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