import '../../repositories/assetManagementRepositories/asset_category_repository.dart';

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
  final List<AssetFieldRequirement>? assetFieldRequirements;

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
    final List<AssetFieldRequirement> assetFieldRequirements = assetFieldRequirementsJson
        .map((json) => AssetFieldRequirement.fromJson(json))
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
    final List<AssetUtilsCompanyModel> companies = companiesJson
        .map((json) => AssetUtilsCompanyModel.fromJson(json))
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
      id: json['id'],
      categoryId: json['category'],
      categoryName: json['category_name'],
      name: json['name'],
      codePrefix: json['code_prefix'],
      assetCount: json['asset_count'],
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
    final List<dynamic> resultsJson = json['results'];
    final List<AssetSubCategoryListItem> results = resultsJson
        .map((json) => AssetSubCategoryListItem.fromJson(json))
        .toList(growable: false);

    return AssetSubCategoryListFetchResponse(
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

const sample = {
  "id": 24,
  "asset_code": "TES-TES-0002",
  "name": "EV[oksdNGB",
  "category": 54,
  "category_name": "Test Category",
  "sub_category": 18,
  "sub_category_name": "Test Subcategory",
  "status": "IDLE",
  "purchase_cost": "0.00",
  "purchase_date": null,
  "current_location": null,
  "custodian": null
};

class AssetListItem {
  final int id;
  final String assetCode;
  final String name;
  final int categoryId;
  final String categoryName;
  final int subCategoryId;
  final String subCategoryName;
  final String status;
  final double purchaseCost;
  final DateTime? purchaseDate;
  final String? currentLocation;
  final String? custodian;

  AssetListItem({
    required this.id,
    required this.assetCode,
    required this.name,
    required this.categoryId,
    required this.categoryName,
    required this.subCategoryId,
    required this.subCategoryName,
    required this.status,
    required this.purchaseCost,
    this.purchaseDate,
    this.currentLocation,
    this.custodian,
  });

  factory AssetListItem.fromJson(Map<String, dynamic> json) {
    return AssetListItem(
      id: json['id'],
      assetCode: json['asset_code'],
      name: json['name'],
      categoryId: json['category'],
      categoryName: json['category_name'],
      subCategoryId: json['sub_category'],
      subCategoryName: json['sub_category_name'],
      status: json['status'],
      purchaseCost: (json['purchase_cost'] is double)
          ? json['purchase_cost']
          : double.parse(json['purchase_cost'].toString()),
      purchaseDate: json['purchase_date'] != null ? DateTime.parse(json['purchase_date']) : null,
      currentLocation: json['current_location'],
      custodian: json['custodian'],
    );
  }
}

class AssetListFetchResponse {
  final int count;
  final int totalPages;
  final int currentPage;
  final int? pageSize;
  final String? next;
  final String? previous;
  final List<AssetListItem> results;

  AssetListFetchResponse({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    this.pageSize,
    this.next,
    this.previous,
    required this.results,
  });

  factory AssetListFetchResponse.fromJson(Map<String, dynamic> json) {
    final List<dynamic> resultsJson = json['results'];
    final List<AssetListItem> results = resultsJson
        .map((json) => AssetListItem.fromJson(json))
        .toList(growable: false);
    return AssetListFetchResponse(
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
