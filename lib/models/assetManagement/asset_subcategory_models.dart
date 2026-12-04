
import '../utils_company_model.dart';
import 'asset_category_models.dart';
import 'package:nexora/utils/json_read.dart';

class AssetSubCategoryListItem {
  final int id;
  final int categoryId;
  final String categoryName;
  final String name;
  final String codePrefix;
  final int assetCount;

  AssetSubCategoryListItem({
    required this.id,
    required this.categoryId,
    required this.categoryName,
    required this.name,
    required this.codePrefix,
    required this.assetCount,
  });

  factory AssetSubCategoryListItem.fromJson(Map<String, dynamic> json) {
    return AssetSubCategoryListItem(
      id: jsonInt(json['id']),
      categoryId: jsonInt(json['category']),
      categoryName: jsonString(json['category_name']),
      name: jsonString(json['name']),
      codePrefix: jsonString(json['code_prefix']),
      assetCount: jsonInt(json['asset_count']),
    );
  }
}

class AssetSubCategoryListFetchResponse {
  final int count;
  final int totalPages;
  final int currentPage;
  final int? pageSize;
  final String? next;
  final String? previous;
  final List<AssetSubCategoryListItem> results;

  AssetSubCategoryListFetchResponse({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    this.pageSize,
    this.next,
    this.previous,
    required this.results,
  });

  factory AssetSubCategoryListFetchResponse.fromJson(Map<String, dynamic> json) {
    final List<dynamic> resultsJson = jsonList(json['results']);
    final List<AssetSubCategoryListItem> results = resultsJson
        .map((json) => AssetSubCategoryListItem.fromJson(json))
        .toList(growable: false);

    return AssetSubCategoryListFetchResponse(
      count: jsonInt(json['count']),
      totalPages: jsonInt(json['total_pages']),
      currentPage: jsonInt(json['current_page']),
      pageSize: jsonIntOrNull(json['page_size']),
      next: json['next'],
      previous: json['previous'],
      results: results,
    );
  }
}

class AssetSubCategoryDetailModel {
  final int id;
  final String name;
  final String categoryName;
  final String categoryId;
  final String codePrefix;
  final String description;
  final List<AssetCategoryFieldRequirement> inheritedFieldRequirements;
  final List<AssetSubCategoryFieldRequirement> fieldRequirements;

  AssetSubCategoryDetailModel({
    required this.id,
    required this.name,
    required this.categoryName,
    required this.categoryId,
    required this.codePrefix,
    required this.description,
    required this.inheritedFieldRequirements,
    required this.fieldRequirements,
  });

  factory AssetSubCategoryDetailModel.fromJson(Map<String, dynamic> json) {
    final List<dynamic> inheritedFieldRequirementsJson = jsonList(json['inherited_field_requirements']);
    final List<AssetCategoryFieldRequirement> inheritedFieldRequirements = inheritedFieldRequirementsJson
        .map((json) => AssetCategoryFieldRequirement.fromJson(json))
        .toList(growable: false);

    final List<dynamic> fieldRequirementsJson = jsonList(json['asset_sub_category_field_requirements']);
    final List<AssetSubCategoryFieldRequirement> fieldRequirements = fieldRequirementsJson
        .map((json) => AssetSubCategoryFieldRequirement.fromJson(json))
        .toList(growable: false);

    return AssetSubCategoryDetailModel(
      id: jsonInt(json['id']),
      name: jsonString(json['name']),
      categoryName: jsonString(json['category_name']),
      categoryId: jsonString(json['category_id']),
      codePrefix: jsonString(json['code_prefix']),
      description: jsonString(json['description']),
      inheritedFieldRequirements: inheritedFieldRequirements,
      fieldRequirements: fieldRequirements,
    );
  }
}

class AssetSubCategoryFieldRequirement {
  final int id;
  final int subCategoryId;
  final String subCategoryName;
  final String fieldName;
  final String requirement;

  AssetSubCategoryFieldRequirement({
    required this.id,
    required this.subCategoryId,
    required this.subCategoryName,
    required this.fieldName,
    required this.requirement,
  });

  factory AssetSubCategoryFieldRequirement.fromJson(Map<String, dynamic> json) {
    return AssetSubCategoryFieldRequirement(
      id: jsonInt(json['id']),
      subCategoryId: jsonInt(json['sub_category']),
      subCategoryName: jsonString(json['sub_category_name']),
      fieldName: jsonString(json['field_name']),
      requirement: jsonString(json['requirement']),
    );
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = <String, dynamic>{};
    data['id'] = id;
    data['sub_category'] = subCategoryId;
    data['sub_category_name'] = subCategoryName;
    data['field_name'] = fieldName;
    data['requirement'] = requirement;
    return data;
  }
}

class AssetSubCategoryHistoryByIdData {
  final int id;
  final String name;
  final String codePrefix;

  AssetSubCategoryHistoryByIdData({
    required this.id,
    required this.name,
    required this.codePrefix,
  });

  factory AssetSubCategoryHistoryByIdData.fromJson(Map<String, dynamic> json) {
    return AssetSubCategoryHistoryByIdData(
      id: jsonInt(json['asset_subcategory_id']),
      name: jsonString(json['asset_subcategory_name']),
      codePrefix: jsonString(json['asset_subcategory_code_prefix']),
    );
  }
}

class AssetSubcategoryUtilsResponse {
  final List<UtilsCompanyModel> companies;
  final Map<String, dynamic> assetFieldChoices;
  final Map<String, dynamic> assetFieldRequirementLevel;
  final List<AssetSubcategoryUtilsCategory>? categories;

  AssetSubcategoryUtilsResponse({
    required this.companies,
    required this.assetFieldChoices,
    required this.assetFieldRequirementLevel,
    this.categories,
  });

  factory AssetSubcategoryUtilsResponse.fromJson(Map<String, dynamic> json) {
    final List<dynamic> companiesJson = jsonList(json['companies']);
    final List<UtilsCompanyModel> companies = companiesJson
        .map((json) => UtilsCompanyModel.fromJson(json))
        .toList(growable: false);

    final Map<String, dynamic> assetFieldChoices = jsonMap(json['asset_field_choices']);
    final Map<String, dynamic> assetFieldRequirementLevel = jsonMap(json['asset_field_requirement_level']);

    final List<dynamic>? categoriesJson = json['categories'];
    final List<AssetSubcategoryUtilsCategory>? categories = categoriesJson
        ?.map((json) => AssetSubcategoryUtilsCategory.fromJson(json))
        .toList(growable: false);

    return AssetSubcategoryUtilsResponse(
      companies: companies,
      assetFieldChoices: assetFieldChoices,
      assetFieldRequirementLevel: assetFieldRequirementLevel,
      categories: categories,
    );
  }
}

class AssetSubcategoryUtilsCategory {
  final int id;
  final String name;
  final String codePrefix;
  final String? depreciationMethodKey;

  AssetSubcategoryUtilsCategory({
    required this.id,
    required this.name,
    required this.codePrefix,
    required this.depreciationMethodKey,
  });

  factory AssetSubcategoryUtilsCategory.fromJson(Map<String, dynamic> json) {
    return AssetSubcategoryUtilsCategory(
      id: jsonInt(json['id']),
      name: jsonString(json['name']),
      codePrefix: jsonString(json['code_prefix']),
      depreciationMethodKey: json['depreciation_method'],
    );
  }
}
