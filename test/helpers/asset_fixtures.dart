// Minimal bodies the ERP asset models accept: every key their fromJson reads
// without a null check, generated from lib/models/assetManagement.
// ignore_for_file: constant_identifier_names

/// One company the ERP utils answers offer, so lists have one to show.
const erpCompany = <String, dynamic>{
  'id': 'c-1',
  'reference_id': '1',
  'company_name': 'Tanvir Constructions',
};

const assetCategoryListItem = <String, dynamic>{
  'id': 1,
  'name': 'x',
  'code_prefix': 'x',
  'default_is_depreciable': false,
  'default_depreciation_method': 'x',
  'sub_category_counts': 1,
  'asset_count': 1,
};
const assetCategoryListFetchResponse = <String, dynamic>{
  'count': 1,
  'total_pages': 1,
  'current_page': 1,
  'results': <dynamic>[assetCategoryListItem],
};
const assetCategoryDetail = <String, dynamic>{
  'company': 'x',
  'name': 'x',
  'description': 'x',
  'code_prefix': 'x',
  'default_is_depreciable': false,
  'default_depreciation_method': 'x',
  'asset_field_requirements': <dynamic>[],
};
const assetCategoryFieldRequirement = <String, dynamic>{
  'id': 1,
  'category': 1,
  'category_name': 'x',
  'field_name': 'x',
  'requirement': 'x',
};
const assetCategoryUtilsResponse = <String, dynamic>{
  'asset_field_choices': <String, dynamic>{},
  'asset_field_requirement_level': <String, dynamic>{},
  'asset_depreciation_method': <String, dynamic>{},
  'asset_depreciation_convention': <String, dynamic>{},
  'companies': <dynamic>[erpCompany],
};
const assetCategoryHistoryByIdData = <String, dynamic>{
  'asset_category_id': 1,
  'asset_category_name': 'x',
  'asset_category_code_prefix': 'x',
  'asset_category_default_is_depreciable': false,
  'asset_category_default_depreciation_method': 'x',
};
const assetCategoryFieldRequirementHistoryData = <String, dynamic>{
  'asset_field_requirement_id': 1,
  'category': 'x',
  'field_name': 'x',
  'requirement': 'x',
};
const assetFuelLogUtils = <String, dynamic>{
  'fuel_type': <String, dynamic>{},
  'fuel_unit': <String, dynamic>{},
  'companies': <dynamic>[erpCompany],
};
const assetFuelLogUtilsAsset = <String, dynamic>{
  'id': 1,
  'asset_code': 'x',
  'name': 'x',
};
const assetFuelLogUtilsSupplier = <String, dynamic>{
  'id': 'x',
  'supplier_name': 'x',
};
const assetFuelLogListItem = <String, dynamic>{
  'id': 1,
  'asset': 1,
  'asset_code': 'x',
  'asset_name': 'x',
  'fuel_date': '2026-01-01',
  'fuel_type': 'x',
  'quantity': 1.0,
  'unit': 'x',
  'rate_per_unit': 1.0,
  'total_cost': 1.0,
  'can_delete': false,
};
const assetFuelLogListResponse = <String, dynamic>{
  'count': 1,
  'total_pages': 1,
  'current_page': 1,
  'results': <dynamic>[assetFuelLogListItem],
  'grand_total_cost': 1.0,
  'filtered_total_cost': 1.0,
};
const assetFuelLogDetail = <String, dynamic>{
  'id': 1,
  'asset': 1,
  'asset_code': 'x',
  'asset_name': 'x',
  'fuel_date': '2026-01-01',
  'fuel_type': 'x',
  'quantity': 1.0,
  'unit': 'x',
  'rate_per_unit': 1.0,
  'total_cost': 1.0,
  'can_delete': false,
};
const assetFuelLogHistoryData = <String, dynamic>{'fuel_log_pk': 1};
const assetMaintenancePlanUtils = <String, dynamic>{
  'companies': <dynamic>[erpCompany],
  'assets': <dynamic>[],
  'asset_maintainance_plan_status': <String, dynamic>{},
};
const assetMaintenancePlanUtilsAsset = <String, dynamic>{
  'id': 1,
  'asset_code': 'x',
  'name': 'x',
};
const assetMaintenancePlanListItem = <String, dynamic>{
  'id': 1,
  'asset': 1,
  'asset_code': 'x',
  'asset_name': 'x',
  'name': 'x',
  'active': false,
};
const assetMaintenancePlanListResponse = <String, dynamic>{
  'count': 1,
  'total_pages': 1,
  'current_page': 1,
  'results': <dynamic>[assetMaintenancePlanListItem],
};
const assetMaintenancePlanDetail = <String, dynamic>{
  'id': 1,
  'asset': 1,
  'asset_code': 'x',
  'asset_name': 'x',
  'name': 'x',
  'active': false,
  'status': 'x',
  'created_at': '2026-01-01',
  'updated_at': '2026-01-01',
};
const assetMaintenancePlanHistoryData = <String, dynamic>{'plan_pk': 1};
const assetMeterReadingUtils = <String, dynamic>{
  'companies': <dynamic>[erpCompany],
};
const assetMeterReadingUtilsAsset = <String, dynamic>{
  'id': 1,
  'asset_code': 'x',
  'name': 'x',
};
const assetMeterReadingListItem = <String, dynamic>{
  'id': 1,
  'asset': 1,
  'asset_name': 'x',
  'asset_code': 'x',
  'meter_type': 'x',
  'reading_value': 1.0,
  'reading_at': '2026-01-01',
  'can_delete': false,
};
const assetMeterReadingListResponse = <String, dynamic>{
  'count': 1,
  'total_pages': 1,
  'current_page': 1,
  'results': <dynamic>[assetMeterReadingListItem],
};
const assetMeterReadingDetail = <String, dynamic>{
  'id': 1,
  'asset': 1,
  'asset_code': 'x',
  'meter_type': 'x',
  'reading_value': 1.0,
  'reading_at': '2026-01-01',
  'can_delete': false,
};
const assetMeterReadingHistoryData = <String, dynamic>{'asset_meter_pk': 1};
const assetListItem = <String, dynamic>{
  'id': 1,
  'asset_code': 'x',
  'name': 'x',
  'category': 1,
  'category_name': 'x',
  'sub_category': 1,
  'sub_category_name': 'x',
  'status': 'x',
  'purchase_cost': 1.0,
};
const assetListFetchResponse = <String, dynamic>{
  'count': 1,
  'total_pages': 1,
  'current_page': 1,
  'results': <dynamic>[assetListItem],
};
const assetHistoryByIdData = <String, dynamic>{
  'asset_id': 1,
  'asset_code': 'x',
  'asset_status': 'x',
  'asset_name': 'x',
  'asset_category': 'x',
  'asset_subcategory': 'x',
};
const assetDetailModel = <String, dynamic>{
  'id': 1,
  'company_id': 'x',
  'company_name': 'x',
  'asset_code': 'x',
  'name': 'x',
  'category': 1,
  'category_name': 'x',
  'sub_category': 1,
  'sub_category_name': 'x',
  'status': 'x',
  'status_display': 'x',
  'asset_depreciation': assetModelAssetDepreciationModel,
  'created_at': '2026-01-01',
  'updated_at': '2026-01-01',
  'asset_custodian_history': <dynamic>[],
  'asset_status_history': <dynamic>[],
  'asset_assignment_history': <dynamic>[],
  'field_requirements': <String, dynamic>{},
};
const assetModelAssetDepreciationModel = <String, dynamic>{
  'is_depreciable': false,
  'depreciation_method': 'x',
  'useful_life_months': 1,
  'residual_percent': 1.0,
  'convention': 'x',
};
const assetCustodianHistoryModel = <String, dynamic>{
  'asset': 1,
  'custodian': 'x',
  'custodian_information': utilsEmployeeModel,
};
const assetStatusHistoryModel = <String, dynamic>{
  'asset': 1,
  'current_status': 'x',
};
const assetAssignmentHistoryModel = <String, dynamic>{
  'id': 1,
  'assigned_from': '2026-01-01',
};
const assetUtilsResponse = <String, dynamic>{
  'companies': <dynamic>[erpCompany],
  'land_area_units': <String, dynamic>{},
  'asset_status': <String, dynamic>{},
};
const utilsCompanyLocationModel = <String, dynamic>{
  'id': 'x',
  'reference_id': 'x',
  'location_name': 'x',
};
const utilsProjectModel = <String, dynamic>{'code': 'x', 'name': 'x'};
const utilsEmployeeModel = <String, dynamic>{
  'employee_id': 'x',
  'employee_full_name': 'x',
  'employee_first_name': 'x',
  'employee_last_name': 'x',
};
const assetSubCategoryListItem = <String, dynamic>{
  'id': 1,
  'category': 1,
  'category_name': 'x',
  'name': 'x',
  'code_prefix': 'x',
  'asset_count': 1,
};
const assetSubCategoryListFetchResponse = <String, dynamic>{
  'count': 1,
  'total_pages': 1,
  'current_page': 1,
  'results': <dynamic>[assetSubCategoryListItem],
};
const assetSubCategoryDetailModel = <String, dynamic>{
  'id': 1,
  'name': 'x',
  'category_name': 'x',
  'category_id': 'x',
  'code_prefix': 'x',
  'description': 'x',
  'inherited_field_requirements': <dynamic>[],
  'asset_sub_category_field_requirements': <dynamic>[],
};
const assetSubCategoryFieldRequirement = <String, dynamic>{
  'id': 1,
  'sub_category': 1,
  'sub_category_name': 'x',
  'field_name': 'x',
  'requirement': 'x',
};
const assetSubCategoryHistoryByIdData = <String, dynamic>{
  'asset_subcategory_id': 1,
  'asset_subcategory_name': 'x',
  'asset_subcategory_code_prefix': 'x',
};
const assetSubcategoryUtilsResponse = <String, dynamic>{
  'companies': <dynamic>[erpCompany],
  'asset_field_choices': <String, dynamic>{},
  'asset_field_requirement_level': <String, dynamic>{},
};
const assetSubcategoryUtilsCategory = <String, dynamic>{
  'id': 1,
  'name': 'x',
  'code_prefix': 'x',
};
const assetWorkLogUtils = <String, dynamic>{
  'companies': <dynamic>[erpCompany],
  'assets': <dynamic>[],
  'projects': <dynamic>[],
  'cost_centers': <dynamic>[],
  'operators': <dynamic>[],
  'asset_meter_reading': <dynamic>[],
  'asset_fuel_log': <dynamic>[],
};
const assetWorkLogUtilsAsset = <String, dynamic>{
  'id': 1,
  'asset_code': 'x',
  'name': 'x',
};
const assetWorkLogUtilsProject = <String, dynamic>{
  'project_code': 'x',
  'project_name': 'x',
};
const assetWorkLogUtilsCostCenter = <String, dynamic>{
  'id': 'x',
  'cost_center_name': 'x',
};
const assetWorkLogListItem = <String, dynamic>{
  'id': 1,
  'asset': 1,
  'asset_code': 'x',
  'asset_name': 'x',
  'work_date': '2026-01-01',
  'start_time': '08:30:00',
  'end_time': '08:30:00',
  'run_hours': 1.0,
};
const assetWorkLogListResponse = <String, dynamic>{
  'count': 1,
  'total_pages': 1,
  'current_page': 1,
  'results': <dynamic>[assetWorkLogListItem],
  'grand_total_run_hours': 1.0,
  'filtered_total_run_hours': 1.0,
};
const assetWorkLogDetail = <String, dynamic>{
  'id': 1,
  'asset': 1,
  'asset_code': 'x',
  'asset_name': 'x',
  'work_date': '2026-01-01',
  'start_time': '08:30:00',
  'end_time': '08:30:00',
  'run_hours': 1.0,
};
const assetWorkLogHistoryData = <String, dynamic>{'work_log_pk': 1};
