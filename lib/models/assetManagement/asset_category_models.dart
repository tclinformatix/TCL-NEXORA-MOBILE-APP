// ignore_for_file: unused_import

import '../../repositories/assetManagementRepositories/asset_category_repository.dart';
import '../utils_company_model.dart';

class AssetCategoryListItem {
  final sample = {
    "id": 73,
    "name": "Sami CAtegory 12222",
    "code_prefix": "SAM-0005",
    "default_is_depreciable": true,
    "default_depreciation_method": "REDUCING_BALANCE",
    "sub_category_counts": 0,
    "asset_count": 0
  };

  final int id;
  final String name;
  final String codePrefix;
  final bool defaultIsDepreciable;
  final String defaultDepreciationMethod;
  final int subCategoryCount;
  final int assetCount;

  AssetCategoryListItem({
    required this.id,
    required this.name,
    required this.codePrefix,
    required this.defaultIsDepreciable,
    required this.defaultDepreciationMethod,
    required this.subCategoryCount,
    required this.assetCount,
  });

  factory AssetCategoryListItem.fromJson(Map<String, dynamic> json) {
    return AssetCategoryListItem(
      id: json['id'],
      name: json['name'],
      codePrefix: json['code_prefix'],
      defaultIsDepreciable: json['default_is_depreciable'],
      defaultDepreciationMethod: json['default_depreciation_method'],
      subCategoryCount: json['sub_category_counts'],
      assetCount: json['asset_count'],
    );
  }
}

class AssetCategoryListFetchResponse {
  final int count;
  final int totalPages;
  final int currentPage;
  final int? pageSize;
  final String? next;
  final String? previous;
  final List<AssetCategoryListItem> results;

  AssetCategoryListFetchResponse({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    this.pageSize,
    this.next,
    this.previous,
    required this.results,
  });

  factory AssetCategoryListFetchResponse.fromJson(Map<String, dynamic> json) {
    final List<dynamic> resultsJson = json['results'];
    final List<AssetCategoryListItem> results = resultsJson
        .map((json) => AssetCategoryListItem.fromJson(json))
        .toList(growable: false);

    return AssetCategoryListFetchResponse(
      count: json['count'],
      totalPages: json['total_pages'],
      currentPage: json['current_page'],
      pageSize: json['page_size'],
      next: json['next'],
      previous: json['previous'],
      results: results,
    );
  }
}

class AssetCategoryDetail {
  final int? id;
  final String companyUuid;
  final String name;
  final String description;
  final String codePrefix;
  final String? categoryType;
  final int? defaultUsefulLifeMonths;
  final double? defaultResidualPercent;
  final bool defaultIsDepreciable;
  final String defaultDepreciationMethod;
  final double? defaultDepreciationRate;
  final String? defaultConvention;
  final List<AssetCategoryFieldRequirement>? assetFieldRequirements;

  AssetCategoryDetail({
    required this.id,
    required this.companyUuid,
    required this.name,
    required this.description,
    required this.codePrefix,
    this.categoryType,
    required this.defaultIsDepreciable,
    required this.defaultDepreciationMethod,
    required this.defaultUsefulLifeMonths,
    required this.defaultResidualPercent,
    required this.defaultDepreciationRate,
    this.defaultConvention,
    required this.assetFieldRequirements,
  });

  factory AssetCategoryDetail.fromJson(Map<String, dynamic> json) {
    final List<dynamic> assetFieldRequirementsJson = json['asset_field_requirements'] ?? [];
    final List<AssetCategoryFieldRequirement> assetFieldRequirements = assetFieldRequirementsJson
        .map((json) => AssetCategoryFieldRequirement.fromJson(json))
        .toList(growable: false);

    return AssetCategoryDetail(
      id: json['id'],
      companyUuid: json['company'],
      name: json['name'],
      description: json['description'],
      codePrefix: json['code_prefix'],
      categoryType: json['category_type'],
      defaultIsDepreciable: json['default_is_depreciable'],
      defaultDepreciationMethod: json['default_depreciation_method'],
      defaultUsefulLifeMonths: (json['default_useful_life_months'] is int)
          ? json['default_useful_life_months']
          : int.tryParse(json['default_useful_life_months'].toString()),
      defaultResidualPercent: (json['default_residual_percent'] is double)
          ? json['default_residual_percent']
          : double.tryParse(json['default_residual_percent'].toString()),
      defaultDepreciationRate: (json['default_depreciation_rate'] is double)
          ? json['default_depreciation_rate']
          : double.tryParse(json['default_depreciation_rate'].toString()),
      defaultConvention: json['default_convention'],
      assetFieldRequirements: assetFieldRequirements,
    );
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = <String, dynamic>{};
    data['id'] = id;
    data['company'] = companyUuid;
    data['name'] = name;
    data['description'] = description;
    data['code_prefix'] = codePrefix;
    data['category_type'] = categoryType;
    data['default_is_depreciable'] = defaultIsDepreciable;
    data['default_depreciation_method'] = defaultDepreciationMethod;
    data['default_useful_life_months'] = defaultUsefulLifeMonths;
    data['default_residual_percent'] = defaultResidualPercent;
    data['default_depreciation_rate'] = defaultDepreciationRate;
    data['default_convention'] = defaultConvention;
    data['asset_field_requirements'] = assetFieldRequirements
        ?.map((e) => e.toJson()).toList(growable: false);
    return data;
  }
}

class AssetCategoryFieldRequirement {
  final int id;
  final int categoryId;
  final String categoryName;
  final String fieldName;
  final String requirement;

  AssetCategoryFieldRequirement({
    required this.id,
    required this.categoryId,
    required this.categoryName,
    required this.fieldName,
    required this.requirement,
  });

  factory AssetCategoryFieldRequirement.fromJson(Map<String, dynamic> json) {
    return AssetCategoryFieldRequirement(
      id: json['id'],
      categoryId: json['category'],
      categoryName: json['category_name'],
      fieldName: json['field_name'],
      requirement: json['requirement'],
    );
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = <String, dynamic>{};
    data['id'] = id;
    data['category'] = categoryId;
    data['category_name'] = categoryName;
    data['field_name'] = fieldName;
    data['requirement'] = requirement;
    return data;
  }
}

class AssetCategoryUtilsResponse {
  final List<UtilsCompanyModel> companies;
  final Map<String, dynamic> assetFieldChoices;
  final Map<String, dynamic> assetFieldRequirementLevel;
  final Map<String, dynamic> assetDepreciationMethod;
  final Map<String, dynamic> assetDepreciationConvention;

  AssetCategoryUtilsResponse({
    required this.companies,
    required this.assetFieldChoices,
    required this.assetFieldRequirementLevel,
    required this.assetDepreciationMethod,
    required this.assetDepreciationConvention,
  });

  factory AssetCategoryUtilsResponse.fromJson(Map<String, dynamic> json) {
    final List<dynamic> companiesJson = json['companies'];
    final List<UtilsCompanyModel> companies = companiesJson
        .map((json) => UtilsCompanyModel.fromJson(json))
        .toList(growable: false);

    return AssetCategoryUtilsResponse(
      companies: companies,
      assetFieldChoices: json['asset_field_choices'] ?? {},
      assetFieldRequirementLevel: json['asset_field_requirement_level'] ?? {},
      assetDepreciationMethod: json['asset_depreciation_method'] ?? {},
      assetDepreciationConvention: json['asset_depreciation_convention'] ?? {},
    );
  }
}

class AssetCategoryHistoryByIdData {
  final int id;
  final String name;
  final String? description;
  final String codePrefix;
  final bool defaultIsDepreciable;
  final int? defaultUsefulLifeMonths;
  final double? defaultResidualPercent;
  final String depreciationMethod;
  final double? depreciationRate;
  final String? defaultConvention;

  AssetCategoryHistoryByIdData({
    required this.id,
    required this.name,
    required this.description,
    required this.codePrefix,
    required this.defaultIsDepreciable,
    required this.defaultUsefulLifeMonths,
    required this.defaultResidualPercent,
    required this.depreciationMethod,
    required this.depreciationRate,
    required this.defaultConvention,
  });

  factory AssetCategoryHistoryByIdData.fromJson(Map<String, dynamic> json) {
    return AssetCategoryHistoryByIdData(
      id: json['asset_category_id'],
      name: json['asset_category_name'],
      description: json['asset_category_description'],
      codePrefix: json['asset_category_code_prefix'],
      defaultIsDepreciable: json['asset_category_default_is_depreciable'],
      defaultUsefulLifeMonths: (json['asset_category_default_useful_life_months'] is int)
          ? json['asset_category_default_useful_life_months']
          : int.tryParse(json['asset_category_default_useful_life_months'].toString()),
      defaultResidualPercent: (json['asset_category_default_residual_percent'] is double)
          ? json['asset_category_default_residual_percent']
          : double.tryParse(json['asset_category_default_residual_percent'].toString()),
      depreciationMethod: json['asset_category_default_depreciation_method'],
      depreciationRate: (json['asset_category_default_depreciation_rate'] is double)
          ? json['asset_category_default_depreciation_rate']
          : double.tryParse(json['asset_category_default_depreciation_rate'].toString()),
      defaultConvention: json['asset_category_default_convention'],
    );
  }
}

class AssetCategoryFieldRequirementHistoryData {
  final int id;
  final String category;
  final String? subCategory;
  final String fieldName;
  final String requirementKey;

  AssetCategoryFieldRequirementHistoryData({
    required this.id,
    required this.category,
    required this.subCategory,
    required this.fieldName,
    required this.requirementKey,
  });

  factory AssetCategoryFieldRequirementHistoryData.fromJson(Map<String, dynamic> json) {
    return AssetCategoryFieldRequirementHistoryData(
      id: json['asset_field_requirement_id'],
      category: json['category'],
      subCategory: json['sub_category'],
      fieldName: json['field_name'],
      requirementKey: json['requirement'],
    );
  }
}