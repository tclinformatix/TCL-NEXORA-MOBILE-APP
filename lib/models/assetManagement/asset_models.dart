import 'dart:developer';

import 'package:intl/intl.dart';
import 'package:nexora/models/assetManagement/asset_category_models.dart';
import 'package:nexora/models/assetManagement/asset_subcategory_models.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_category_repository.dart';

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

class AssetHistoryByIdData {
  final int id;
  final String assetCode;
  final String statusKey;
  final String name;
  final String category;
  final String subCategory;

  AssetHistoryByIdData({
    required this.id,
    required this.assetCode,
    required this.statusKey,
    required this.name,
    required this.category,
    required this.subCategory,
  });

  factory AssetHistoryByIdData.fromJson(Map<String, dynamic> json) {
    return AssetHistoryByIdData(
      id: json['asset_id'],
      assetCode: json['asset_code'],
      statusKey: json['asset_status'],
      name: json['asset_name'],
      category: json['asset_category'],
      subCategory: json['asset_subcategory'],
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
  final int? yearOfManufacture;
  final String? chassisNumber;
  final String? engineNumber;
  final String? registrationNumber;
  final String? registrationExpiryDate;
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
  final String? insuranceExpiryDate;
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

  factory AssetDetailModel.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> rawFieldReqs = (json['field_requirements'] as Map<String, dynamic>?) ?? {};
    final fieldRequirements = rawFieldReqs.map((k, v) => MapEntry(k, v?.toString() ?? ''));

    return AssetDetailModel(
      id: json['id'],
      companyId: json['company_id'] ?? json['company'] ?? '',
      companyName: json['company_name'] ?? '',
      assetCode: json['asset_code'] ?? '',
      name: json['name'] ?? '',
      categoryId: json['category'] ?? 0,
      categoryName: json['category_name'] ?? '',
      subCategoryId: json['sub_category'] ?? 0,
      subCategoryName: json['sub_category_name'] ?? '',
      status: json['status'] ?? '',
      statusDisplay: json['status_display'] ?? '',
      assetDepreciation: json['asset_depreciation'] != null
          ? AssetModelAssetDepreciationModel.fromJson(json['asset_depreciation'])
          : AssetModelAssetDepreciationModel(isDepreciable: false, depreciationMethod: '', usefulLifeMonths: 0, residualPercent: 0.0, convention: ''),
      brand: json['brand'],
      model: json['model'],
      serialNumber: json['serial_number'],
      yearOfManufacture: json['year_of_manufacture'],
      chassisNumber: json['chassis_number'],
      engineNumber: json['engine_number'],
      registrationNumber: json['registration_number'],
      registrationExpiryDate: json['registration_expiry_date'],
      address: json['address'],
      landArea: json['land_area'],
      landAreaUnit: json['land_area_unit'],
      landAreaUnitDisplay: json['land_area_unit_display'],
      gpsCoordinates: json['gps_coordinates'],
      ipAddress: json['ip_address'],
      macAddress: json['mac_address'],
      hostName: json['hostname'],
      osVersion: json['os_version'],
      capacity: json['capacity'],
      capacityUnit: json['capacity_unit'],
      purchaseDate: json['purchase_date'] != null ? DateTime.parse(json['purchase_date']).toLocal() : null,
      purchaseCost: json['purchase_cost'] != null
          ? (json['purchase_cost'] is double ? json['purchase_cost'] : double.tryParse(json['purchase_cost'].toString()))
          : null,
      warrantyEndDate: json['warranty_end_date'] != null ? DateTime.parse(json['warranty_end_date']).toLocal() : null,
      insurancePolicyNumber: json['insurance_policy_number'],
      insuranceExpiryDate: json['insurance_expiry_date'],
      insuredValue: json['insured_value'],
      currentLocationId: json['current_location'],
      currentLocationName: json['current_location_name'],
      projectId: json['project'],
      projectName: json['project_name'],
      custodianId: json['custodian'],
      custodianName: json['custodian_name'],
      requiresFuelLog: json['requires_fuel_log'],
      requiresMeterLog: json['requires_meter_log'],
      requiresWorkLog: json['requires_work_log'],
      fieldRequirements: fieldRequirements,
      createdAt: DateTime.parse(json['created_at']).toLocal(),
      updatedAt: DateTime.parse(json['updated_at']).toLocal(),
      assetCustodianHistory: ((json['asset_custodian_history'] as List?) ?? [])
          .map((j) => AssetCustodianHistoryModel.fromJson(j))
          .toList(),
      assetStatusHistory: ((json['asset_status_history'] as List?) ?? [])
          .map((j) => AssetStatusHistoryModel.fromJson(j))
          .toList(),
      assetAssignmentHistory: ((json['asset_assignment_history'] as List?) ?? [])
          .map((j) => AssetAssignmentHistoryModel.fromJson(j))
          .toList(),
    );
  }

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
    required this.registrationExpiryDate,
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
    required this.insuranceExpiryDate,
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
      assetId: json['asset'],
      custodianId: json['custodian'],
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
    log(json.toString(), name: "AssetStatusHistoryModel.fromJson.json");
    return AssetStatusHistoryModel(
      assetId: json['asset'],
      currentStatus: json['current_status'],
      createdAt: json['created_at'] != null ? DateFormat('dd-MM-yyyy hh:mm:ss a').parse(json['created_at']).toLocal() : null,
    );
  }
}

class AssetAssignmentHistoryModel {
  final int id;
  final DateTime assignedFrom;
  final DateTime? assignedTo;
  final String? status;
  final String? location;
  final String? project;
  final String? operator;
  final String? notes;
  final String? condition;

  AssetAssignmentHistoryModel({
    required this.id,
    required this.assignedFrom,
    required this.assignedTo,
    required this.status,
    required this.location,
    required this.project,
    required this.operator,
    required this.notes,
    required this.condition,
  });

  factory AssetAssignmentHistoryModel.fromJson(Map<String, dynamic> json) {
    return AssetAssignmentHistoryModel(
      id: json['id'],
      assignedFrom: DateTime.parse(json['assigned_from']),
      assignedTo: json['assigned_to'] != null ? DateTime.parse(json['assigned_to']) : null,
      status: json['status'],
      location: json['location'],
      project: json['project'],
      operator: json['operator'],
      notes: json['notes'],
      condition: json['condition'],
    );
  }
}

class AssetUtilsResponse {
  final List<AssetUtilsCompanyModel> companies;
  final Map<String, dynamic> landAreaUnitsMap;
  final Map<String, dynamic> assetStatusMap;
  final Map<String, dynamic>? meterTypeMap;
  final List<AssetCategoryListItem>? assetCategories;
  final List<UtilsCompanyLocationModel>? locations;
  final List<UtilsProjectModel>? projects;
  final List<UtilsEmployeeModel>? employees;
  final List<AssetSubCategoryDetailModel>? assetSubCategories;

  AssetUtilsResponse({
    required this.companies,
    required this.landAreaUnitsMap,
    required this.assetStatusMap,
    required this.meterTypeMap,
    this.assetCategories,
    this.locations,
    this.projects,
    this.employees,
    this.assetSubCategories,
  });

  factory AssetUtilsResponse.fromJson(Map<String, dynamic> json) {
    final List<dynamic> companiesJson = json['companies'];
    final List<AssetUtilsCompanyModel> companies = companiesJson
        .map((json) => AssetUtilsCompanyModel.fromJson(json))
        .toList(growable: false);

    final Map<String, dynamic> landAreaUnitsMap = json['land_area_units'];
    final Map<String, dynamic> assetStatusMap = json['asset_status'];
    final Map<String, dynamic>? meterTypeMap = json['meter_type'];

    final List<dynamic>? assetCategoriesJson = json['asset_categories'];
    final List<AssetCategoryListItem>? assetCategories = assetCategoriesJson
        ?.map((json) => AssetCategoryListItem.fromJson(json))
        .toList(growable: false);

    final List<dynamic>? locationsJson = json['locations'];
    final List<UtilsCompanyLocationModel>? locations = locationsJson
        ?.map((json) => UtilsCompanyLocationModel.fromJson(json))
        .toList(growable: false);

    final List<dynamic>? projectsJson = json['projects'];
    final List<UtilsProjectModel>? projects = projectsJson
        ?.map((json) => UtilsProjectModel.fromJson(json))
        .toList(growable: false);

    final List<dynamic>? employeesJson = json['employees'];
    final List<UtilsEmployeeModel>? employees = employeesJson
        ?.map((json) => UtilsEmployeeModel.fromJson(json))
        .toList(growable: false);

    final List<dynamic>? assetSubCategoriesJson = json['asset_sub_categories'];
    final List<AssetSubCategoryDetailModel>? assetSubCategories = assetSubCategoriesJson
        ?.map((json) => AssetSubCategoryDetailModel.fromJson(json))
        .toList(growable: false);

    return AssetUtilsResponse(
      companies: companies,
      landAreaUnitsMap: landAreaUnitsMap,
      assetStatusMap: assetStatusMap,
      meterTypeMap: meterTypeMap,
      assetCategories: assetCategories,
      locations: locations,
      projects: projects,
      employees: employees,
      assetSubCategories: assetSubCategories,
    );
  }
}

class UtilsCompanyLocationModel {
  final String id;
  final String referenceId;
  final String locationName;

  UtilsCompanyLocationModel({
    required this.id,
    required this.referenceId,
    required this.locationName,
  });

  factory UtilsCompanyLocationModel.fromJson(Map<String, dynamic> json) {
    return UtilsCompanyLocationModel(
      id: json['id'],
      referenceId: json['reference_id'],
      locationName: json['location_name'],
    );
  }
}

class UtilsProjectModel {
  final String code;
  final String name;

  UtilsProjectModel({
    required this.code,
    required this.name,
  });

  factory UtilsProjectModel.fromJson(Map<String, dynamic> json) {
    return UtilsProjectModel(
      code: json['code'],
      name: json['name'],
    );
  }
}

class UtilsEmployeeModel {
  final String employeeId;
  final String employeeFullName;
  final String employeeFirstName;
  final String employeeLastName;
  final String? companyName;
  final String? departmentName;
  final String? designationTitle;

  UtilsEmployeeModel({
    required this.employeeId,
    required this.employeeFullName,
    required this.employeeFirstName,
    required this.employeeLastName,
    this.companyName,
    this.departmentName,
    this.designationTitle,
  });

  factory UtilsEmployeeModel.fromJson(Map<String, dynamic> json) {
    return UtilsEmployeeModel(
      employeeId: json['employee_id'] ?? '',
      employeeFullName: json['employee_full_name'] ?? '',
      employeeFirstName: json['employee_first_name'] ?? '',
      employeeLastName: json['employee_last_name'] ?? '',
      companyName: json['company_name']?.toString(),
      departmentName: json['employee_department_name']?.toString(),
      designationTitle: json['employee_designation_title']?.toString(),
    );
  }
}

const fieldKeyAliases = <String, String>{
  // Asset Field requirements
  'brand': 'brand',
  'model / model number': 'model',
  'model': 'model',
  'serial number': 'serial_no',
  'year of manufacture': 'year_of_manufacture',
  'chassis number': 'chassis_no',
  'engine number': 'engine_no',
  'engine no': 'engine_no',
  'registration / license plate': 'registration_no',
  'registration expiry date': 'registration_expiry',
  'registration expiry': 'registration_expiry',
  'physical address / location': 'address',
  'land area': 'land_area',
  'land area unit': 'land_area_unit',
  'gps coordinates': 'gps_coordinates',
  'ip address': 'ip_address',
  'mac address': 'mac_address',
  'hostname': 'hostname',
  'operating system / firmware': 'os_version',
  'capacity / power rating': 'capacity',
  'capacity unit': 'capacity_unit',
  'purchase date': 'purchase_date',
  'purchase cost': 'purchase_cost',
  'warranty end date': 'warranty_end_date',
  'insurance policy number': 'insurance_policy_no',
  'insurance expiry date': 'insurance_expiry',
  'insured / sum assured value': 'insured_value',
  'requires fuel log': 'requires_fuel_log',
  'requires meter log': 'requires_meter_log',
  'requires work log': 'requires_work_log',

  // Others
  'useful life (months)': 'useful_life_months',
  'residual / salvage value': 'residual_value',
  'depreciation method': 'depreciation_method',
  'depreciation rate (annual %)': 'depreciation_rate_annual',
  'current location': 'current_location',
  'location': 'current_location',
  'project': 'project',
  'current project': 'project',
  'custodian': 'custodian',
  'responsible person': 'custodian',
  'custodian / responsible person': 'custodian',
};