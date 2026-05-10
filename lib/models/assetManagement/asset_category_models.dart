import '../../repositories/assetManagementRepositories/asset_category_repository.dart';

class AssetCategoryListItem {
  final sample = {
    "id": 54,
    "name": "Test Category",
    "code_prefix": "TES",
    "depreciation_method": "STRAIGHT_LINE",
    "sub_category_counts": 1,
    "asset_count": 2
  };

  final int id;
  final String name;
  final String codePrefix;
  final String depreciationMethod;
  final int subCategoryCount;
  final int assetCount;

  AssetCategoryListItem({
    required this.id,
    required this.name,
    required this.codePrefix,
    required this.depreciationMethod,
    required this.subCategoryCount,
    required this.assetCount,
  });

  factory AssetCategoryListItem.fromJson(Map<String, dynamic> json) {
    return AssetCategoryListItem(
      id: json['id'],
      name: json['name'],
      codePrefix: json['code_prefix'],
      depreciationMethod: json['depreciation_method'],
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
  final int defaultUsefulLifeMonths;
  final double defaultResidualValue;
  final String depreciationMethod;
  final double depreciationRateAnnual;
  final List<AssetFieldRequirement> assetFieldRequirements;

  AssetCategoryDetail({
    required this.id,
    required this.companyUuid,
    required this.name,
    required this.description,
    required this.codePrefix,
    required this.defaultUsefulLifeMonths,
    required this.defaultResidualValue,
    required this.depreciationMethod,
    required this.depreciationRateAnnual,
    required this.assetFieldRequirements,
  });

  factory AssetCategoryDetail.fromJson(Map<String, dynamic> json) {
    final List<dynamic> assetFieldRequirementsJson = json['asset_field_requirements'];
    final List<AssetFieldRequirement> assetFieldRequirements = assetFieldRequirementsJson
        .map((json) => AssetFieldRequirement.fromJson(json))
        .toList(growable: false);

    return AssetCategoryDetail(
      id: (json['id'] is int) ? json['id'] : int.parse(json['id'].toString()),
      companyUuid: json['company'],
      name: json['name'],
      description: json['description'],
      codePrefix: json['code_prefix'],
      defaultUsefulLifeMonths: (json['default_useful_life_months'] is int)
          ? json['default_useful_life_months']
          : int.parse(json['default_useful_life_months'].toString()),
      defaultResidualValue: (json['default_residual_value'] is double)
          ? json['default_residual_value']
          : double.parse(json['default_residual_value'].toString()),
      depreciationMethod: json['depreciation_method'],
      depreciationRateAnnual: (json['depreciation_rate_annual'] is double)
          ? json['depreciation_rate_annual']
          : double.parse(json['depreciation_rate_annual'].toString()),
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
    data['default_useful_life_months'] = defaultUsefulLifeMonths;
    data['default_residual_value'] = defaultResidualValue;
    data['depreciation_method'] = depreciationMethod;
    data['depreciation_rate_annual'] = depreciationRateAnnual;
    data['asset_field_requirements'] = assetFieldRequirements
        .map((e) => e.toJson()).toList(growable: false);
    return data;
  }
}

class AssetFieldRequirement {
  final int id;
  final int categoryId;
  final String categoryName;
  final String fieldName;
  final String requirement;

  AssetFieldRequirement({
    required this.id,
    required this.categoryId,
    required this.categoryName,
    required this.fieldName,
    required this.requirement,
  });

  factory AssetFieldRequirement.fromJson(Map<String, dynamic> json) {
    return AssetFieldRequirement(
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
  final List<AssetUtilsCompanyModel> companies;
  final Map<String, dynamic> assetFieldChoices;
  final Map<String, dynamic> assetFieldRequirementLevel;
  final Map<String, dynamic> assetDepreciationMethod;

  AssetCategoryUtilsResponse({
    required this.companies,
    required this.assetFieldChoices,
    required this.assetFieldRequirementLevel,
    required this.assetDepreciationMethod
  });

  factory AssetCategoryUtilsResponse.fromJson(Map<String, dynamic> json) {
    final List<dynamic> companiesJson = json['companies'];
    final List<AssetUtilsCompanyModel> companies = companiesJson
        .map((json) => AssetUtilsCompanyModel.fromJson(json))
        .toList(growable: false);

    return AssetCategoryUtilsResponse(
      companies: companies,
      assetFieldChoices: json['asset_field_choices'] ?? {},
      assetFieldRequirementLevel: json['asset_field_requirement_level'] ?? {},
      assetDepreciationMethod: json['asset_depreciation_method'] ?? {},
    );
  }
}

class AssetCategoryHistoryByIdData {
  final int id;
  final String name;
  final String? description;
  final String codePrefix;
  final int? defaultUsefulLifeMonths;
  final double? defaultResidualValue;
  final String depreciationMethod;
  final double? depreciationRateAnnual;

  AssetCategoryHistoryByIdData({
    required this.id,
    required this.name,
    required this.description,
    required this.codePrefix,
    required this.defaultUsefulLifeMonths,
    required this.defaultResidualValue,
    required this.depreciationMethod,
    required this.depreciationRateAnnual,
  });

  factory AssetCategoryHistoryByIdData.fromJson(Map<String, dynamic> json) {
    return AssetCategoryHistoryByIdData(
      id: json['asset_category_id'],
      name: json['asset_category_name'],
      description: json['asset_category_description'],
      codePrefix: json['asset_category_code_prefix'],
      defaultUsefulLifeMonths: (json['asset_category_default_useful_life_months'] is int)
          ? json['asset_category_default_useful_life_months']
          : int.tryParse(json['asset_category_default_useful_life_months'].toString()),
      defaultResidualValue: (json['asset_category_default_residual_value'] is double)
          ? json['asset_category_default_residual_value']
          : double.tryParse(json['asset_category_default_residual_value'].toString()),
      depreciationMethod: json['asset_category_depreciation_method'],
      depreciationRateAnnual: (json['asset_category_depreciation_rate_annual'] is double)
          ? json['asset_category_depreciation_rate_annual']
          : double.tryParse(json['asset_category_depreciation_rate_annual'].toString()),
    );
  }
}