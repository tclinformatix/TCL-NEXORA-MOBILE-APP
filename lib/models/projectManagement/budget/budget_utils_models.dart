import '../boq/boq_items_models.dart';
import '../boq/boq_management_and_items_models.dart';
import '../project/project_models.dart';
import 'budget_items_models.dart';

class BudgetUtilsCompanyModel {
  final String id;
  final String referenceId;
  final String companyName;

  BudgetUtilsCompanyModel({required this.id, required this.referenceId, required this.companyName});

  factory BudgetUtilsCompanyModel.fromJson(Map<String, dynamic> json) => BudgetUtilsCompanyModel(
    id: json['id'] ?? '',
    referenceId: (json['reference_id'] ?? '').toString(),
    companyName: json['company_name'] ?? '',
  );
}

class BudgetHeaderUtilsResponse {
  final List<BudgetUtilsCompanyModel> companies;
  final List<ProjectListItem>? projects;
  final List<BoqHeaderListItem>? boqHeaders;
  final List<BoqLineItemListItem>? boqItems;

  BudgetHeaderUtilsResponse({required this.companies, required this.projects, required this.boqHeaders, required this.boqItems});

  factory BudgetHeaderUtilsResponse.fromJson(Map<String, dynamic> json) => BudgetHeaderUtilsResponse(
    companies: (json['companies'] as List? ?? [])
        .map((e) => BudgetUtilsCompanyModel.fromJson(e as Map<String, dynamic>))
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