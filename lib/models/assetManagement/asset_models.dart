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
      purchaseDate: json['purchase_date'] != null ? DateTime.parse(json['purchase_date']).toLocal() : null,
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

class AssetDetailModel {
  final int id;
  final String companyId;
  final String companyName;
  final String assetCode;
  final String name;
  final int categoryId;
  final String categoryName;
  final int subCategoryId;
  final String subCategoryName;
  final String status;
  final String statusDisplay;
  final AssetModelAssetDepreciationModel assetDepreciation;
  final String? brand;
  final String? model;
  final String? serialNumber;
  final String? yearOfManufacture;
  final String? chassisNumber;
  final String? engineNumber;
  final String? registrationNumber;
  final String? registrationExpiry;
  final String? address;
  final String? landArea;
  final String? landAreaUnit;
  final String? landAreaUnitDisplay;
  final String? gpsCoordinates;
  final String? ipAddress;
  final String? macAddress;
  final String? hostName;
  final String? osVersion;
  final String? capacity;
  final String? capacityUnit;

  final DateTime? purchaseDate;
  final double? purchaseCost;
  final DateTime? warrantyEndDate;
  final String? insurancePolicyNumber;
  final String? insuranceExpiry;
  final String? insuredValue;

  final String? currentLocationId;
  final String? currentLocationName;
  final String? projectId;
  final String? projectName;

  final String? custodianId;
  final String? custodianName;
  final bool? requiresFuelLog;
  final bool? requiresMeterLog;
  final bool? requiresWorkLog;

  final Map<String, String> fieldRequirements;
  final DateTime createdAt;
  final DateTime updatedAt;

  final List<AssetCustodianHistoryModel> assetCustodianHistory;
  final List<AssetStatusHistoryModel> assetStatusHistory;
  final List<AssetAssignmentHistoryModel> assetAssignmentHistory;

  AssetDetailModel({
    required this.id,
    required this.companyId,
    required this.companyName,
    required this.assetCode,
    required this.name,
    required this.categoryId,
    required this.categoryName,
    required this.subCategoryId,
    required this.subCategoryName,
    required this.status,
    required this.statusDisplay,
    required this.assetDepreciation,
    required this.brand,
    required this.model,
    required this.serialNumber,
    required this.yearOfManufacture,
    required this.chassisNumber,
    required this.engineNumber,
    required this.registrationNumber,
    required this.registrationExpiry,
    required this.address,
    required this.landArea,
    required this.landAreaUnit,
    required this.landAreaUnitDisplay,
    required this.gpsCoordinates,
    required this.ipAddress,
    required this.macAddress,
    required this.hostName,
    required this.osVersion,
    required this.capacity,
    required this.capacityUnit,
    required this.purchaseDate,
    required this.purchaseCost,
    required this.warrantyEndDate,
    required this.insurancePolicyNumber,
    required this.insuranceExpiry,
    required this.insuredValue,
    required this.currentLocationId,
    required this.currentLocationName,
    required this.projectId,
    required this.projectName,
    required this.custodianId,
    required this.custodianName,
    required this.requiresFuelLog,
    required this.requiresMeterLog,
    required this.requiresWorkLog,
    required this.fieldRequirements,
    required this.createdAt,
    required this.updatedAt,
    required this.assetCustodianHistory,
    required this.assetStatusHistory,
    required this.assetAssignmentHistory,
  });
}

class AssetModelAssetDepreciationModel {
  final bool isDepreciable;
  final String depreciationMethod;
  final int usefulLifeMonths;
  final double residualPercent;
  final DateTime? depreciationDate;
  final String convention;

  AssetModelAssetDepreciationModel({
    required this.isDepreciable,
    required this.depreciationMethod,
    required this.usefulLifeMonths,
    required this.residualPercent,
    this.depreciationDate,
    required this.convention
  });

  factory AssetModelAssetDepreciationModel.fromJson(Map<String, dynamic> json) {
    return AssetModelAssetDepreciationModel(
      isDepreciable: json['is_depreciable'],
      depreciationMethod: json['depreciation_method'],
      usefulLifeMonths: json['useful_life_months'],
      residualPercent: json['residual_percent'],
      depreciationDate: json['depreciation_date'] != null ? DateTime.parse(json['depreciation_date']).toLocal() : null,
      convention: json['convention'],
    );
  }
}

class AssetCustodianHistoryModel {
  final int assetId;
  final String custodianId;
  final CustodianHistoryCustodianInfoModel custodianInformation;
  final DateTime? assignedFrom;
  final DateTime? assignedTo;

  AssetCustodianHistoryModel({
    required this.assetId,
    required this.custodianId,
    required this.custodianInformation,
    this.assignedFrom,
    this.assignedTo,
  });

  factory AssetCustodianHistoryModel.fromJson(Map<String, dynamic> json) {
    return AssetCustodianHistoryModel(
      assetId: json['asset_id'],
      custodianId: json['custodian_id'],
      custodianInformation: CustodianHistoryCustodianInfoModel.fromJson(json['custodian_information']),
      assignedFrom: json['assigned_from'] != null ? DateTime.parse(json['assigned_from']).toLocal() : null,
      assignedTo: json['assigned_to'] != null ? DateTime.parse(json['assigned_to']).toLocal() : null,
    );
  }
}

class CustodianHistoryCustodianInfoModel {
  final String employeeId;
  final String employeeFullName;
  final String employeeFirstName;
  final String employeeLastName;
  final String companyName;
  final String employeeDepartmentName;
  final String employeeDesignationTitle;

  CustodianHistoryCustodianInfoModel({
    required this.employeeId,
    required this.employeeFullName,
    required this.employeeFirstName,
    required this.employeeLastName,
    required this.companyName,
    required this.employeeDepartmentName,
    required this.employeeDesignationTitle,
  });

  factory CustodianHistoryCustodianInfoModel.fromJson(Map<String, dynamic> json) {
    return CustodianHistoryCustodianInfoModel(
      employeeId: json['employee_id'],
      employeeFullName: json['employee_full_name'],
      employeeFirstName: json['employee_first_name'],
      employeeLastName: json['employee_last_name'],
      companyName: json['company_name'],
      employeeDepartmentName: json['employee_department_name'],
      employeeDesignationTitle: json['employee_designation_title'],
    );
  }
}

class AssetStatusHistoryModel {
  final int assetId;
  final String currentStatus;
  final DateTime? createdAt;

  AssetStatusHistoryModel({
    required this.assetId,
    required this.currentStatus,
    this.createdAt,
  });

  factory AssetStatusHistoryModel.fromJson(Map<String, dynamic> json) {
    return AssetStatusHistoryModel(
      assetId: json['asset_id'],
      currentStatus: json['current_status'],
      createdAt: json['created_at'] != null ? DateTime.parse(json['created_at']).toLocal() : null,
    );
  }
}

class AssetAssignmentHistoryModel {

}