// The ERP-side models (accounting, assets, BOQ, budgets, projects,
// requisitions) and the permission and signatory checks used to cast every
// field strictly: one field the server left out threw a TypeError out of
// fromJson, and the screen showed a generic failure instead of the record.
// Each of them must now read even an empty answer.
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/accounting/accounting_voucher_management_models.dart'
    as m0;
import 'package:nexora/models/accounting/accounting_voucher_type_models.dart'
    as m1;
import 'package:nexora/models/accounting/configuration/accounting_config_company_model.dart'
    as m2;
import 'package:nexora/models/accounting/configuration/accounting_config_fiscal_models.dart'
    as m3;
import 'package:nexora/models/accounting/configuration/accounting_config_fxrate_model.dart'
    as m4;
import 'package:nexora/models/accounting/configuration/accounting_config_utils_model.dart'
    as m5;
import 'package:nexora/models/accounting/configuration/currency_model.dart'
    as m6;
import 'package:nexora/models/assetManagement/asset_category_models.dart' as m7;
import 'package:nexora/models/assetManagement/asset_fuel_log_models.dart' as m8;
import 'package:nexora/models/assetManagement/asset_maintenance_plan_models.dart'
    as m9;
import 'package:nexora/models/assetManagement/asset_meter_reading_models.dart'
    as m10;
import 'package:nexora/models/assetManagement/asset_models.dart' as m11;
import 'package:nexora/models/assetManagement/asset_subcategory_models.dart'
    as m12;
import 'package:nexora/models/assetManagement/asset_work_log_models.dart'
    as m13;
import 'package:nexora/models/company_department_model.dart' as m14;
import 'package:nexora/models/company_location_model.dart' as m15;
import 'package:nexora/models/company_model.dart' as m16;
import 'package:nexora/models/designation_model.dart' as m17;
import 'package:nexora/models/permission_models.dart' as m18;
import 'package:nexora/models/projectManagement/boq/boq_items_models.dart'
    as m19;
import 'package:nexora/models/projectManagement/budget/budget_items_models.dart'
    as m20;
import 'package:nexora/models/projectManagement/budget/budget_management_models.dart'
    as m21;
import 'package:nexora/models/projectManagement/budget/budget_utils_models.dart'
    as m22;
import 'package:nexora/models/projectManagement/project/project_models.dart'
    as m23;
import 'package:nexora/models/requisitionManagement/requisition_list_models.dart'
    as m24;
import 'package:nexora/models/signatory_details_model.dart' as m25;
import 'package:nexora/models/utils_company_model.dart' as m26;

final _models = <String, Object? Function(Map<String, dynamic> json)>{
  'VoucherEntriesResponse': m0.VoucherEntriesResponse.fromJson,
  'VoucherDetailModel': m0.VoucherDetailModel.fromJson,
  'VoucherLineModel': m0.VoucherLineModel.fromJson,
  'VoucherHistoryByIdResponse': m0.VoucherHistoryByIdResponse.fromJson,
  'VoucherTypeModel': m1.VoucherTypeModel.fromJson,
  'AccountingVoucherUtilsModel': m1.AccountingVoucherUtilsModel.fromJson,
  'VoucherLinesUtilsModel': m1.VoucherLinesUtilsModel.fromJson,
  'VoucherLinesUtilsAccountModel': m1.VoucherLinesUtilsAccountModel.fromJson,
  'VoucherLinesUtilsCostCenterModel':
      m1.VoucherLinesUtilsCostCenterModel.fromJson,
  'UtilsAccountingConfigModel': m1.UtilsAccountingConfigModel.fromJson,
  'VoucherTypeHistoryByIdResponse': m1.VoucherTypeHistoryByIdResponse.fromJson,
  'AccountingConfigCompanyModel': m2.AccountingConfigCompanyModel.fromJson,
  'FiscalYearModel': m3.FiscalYearModel.fromJson,
  'FiscalPeriodModel': m3.FiscalPeriodModel.fromJson,
  'FxRateModel': m4.FxRateModel.fromJson,
  'AccountingConfigUtilsModel': m5.AccountingConfigUtilsModel.fromJson,
  'CurrencyModel': m6.CurrencyModel.fromJson,
  'AssetCategoryListItem': m7.AssetCategoryListItem.fromJson,
  'AssetCategoryListFetchResponse': m7.AssetCategoryListFetchResponse.fromJson,
  'AssetCategoryDetail': m7.AssetCategoryDetail.fromJson,
  'AssetCategoryFieldRequirement': m7.AssetCategoryFieldRequirement.fromJson,
  'AssetCategoryUtilsResponse': m7.AssetCategoryUtilsResponse.fromJson,
  'AssetCategoryHistoryByIdData': m7.AssetCategoryHistoryByIdData.fromJson,
  'AssetCategoryFieldRequirementHistoryData':
      m7.AssetCategoryFieldRequirementHistoryData.fromJson,
  'AssetFuelLogUtilsAsset': m8.AssetFuelLogUtilsAsset.fromJson,
  'AssetFuelLogListItem': m8.AssetFuelLogListItem.fromJson,
  'AssetFuelLogListResponse': m8.AssetFuelLogListResponse.fromJson,
  'AssetFuelLogDetail': m8.AssetFuelLogDetail.fromJson,
  'AssetMaintenancePlanUtilsAsset': m9.AssetMaintenancePlanUtilsAsset.fromJson,
  'AssetMaintenancePlanListItem': m9.AssetMaintenancePlanListItem.fromJson,
  'AssetMaintenancePlanListResponse':
      m9.AssetMaintenancePlanListResponse.fromJson,
  'AssetMaintenancePlanDetail': m9.AssetMaintenancePlanDetail.fromJson,
  'AssetMeterReadingUtilsAsset': m10.AssetMeterReadingUtilsAsset.fromJson,
  'AssetMeterReadingListItem': m10.AssetMeterReadingListItem.fromJson,
  'AssetMeterReadingListResponse': m10.AssetMeterReadingListResponse.fromJson,
  'AssetMeterReadingDetail': m10.AssetMeterReadingDetail.fromJson,
  'AssetListItem': m11.AssetListItem.fromJson,
  'AssetListFetchResponse': m11.AssetListFetchResponse.fromJson,
  'AssetHistoryByIdData': m11.AssetHistoryByIdData.fromJson,
  'AssetDetailModel': m11.AssetDetailModel.fromJson,
  'AssetModelAssetDepreciationModel':
      m11.AssetModelAssetDepreciationModel.fromJson,
  'AssetCustodianHistoryModel': m11.AssetCustodianHistoryModel.fromJson,
  'AssetStatusHistoryModel': m11.AssetStatusHistoryModel.fromJson,
  'AssetAssignmentHistoryModel': m11.AssetAssignmentHistoryModel.fromJson,
  'AssetUtilsResponse': m11.AssetUtilsResponse.fromJson,
  'UtilsCompanyLocationModel': m11.UtilsCompanyLocationModel.fromJson,
  'UtilsProjectModel': m11.UtilsProjectModel.fromJson,
  'AssetSubCategoryListItem': m12.AssetSubCategoryListItem.fromJson,
  'AssetSubCategoryListFetchResponse':
      m12.AssetSubCategoryListFetchResponse.fromJson,
  'AssetSubCategoryDetailModel': m12.AssetSubCategoryDetailModel.fromJson,
  'AssetSubCategoryFieldRequirement':
      m12.AssetSubCategoryFieldRequirement.fromJson,
  'AssetSubCategoryHistoryByIdData':
      m12.AssetSubCategoryHistoryByIdData.fromJson,
  'AssetSubcategoryUtilsResponse': m12.AssetSubcategoryUtilsResponse.fromJson,
  'AssetSubcategoryUtilsCategory': m12.AssetSubcategoryUtilsCategory.fromJson,
  'AssetWorkLogUtilsAsset': m13.AssetWorkLogUtilsAsset.fromJson,
  'AssetWorkLogListItem': m13.AssetWorkLogListItem.fromJson,
  'AssetWorkLogListResponse': m13.AssetWorkLogListResponse.fromJson,
  'AssetWorkLogDetail': m13.AssetWorkLogDetail.fromJson,
  'CompanyDepartmentModel': m14.CompanyDepartmentModel.fromJson,
  'CompanyLocationModel': m15.CompanyLocationModel.fromJson,
  'CompanyModel': m16.CompanyModel.fromJson,
  'DesignationModel': m17.DesignationModel.fromJson,
  'PermissionResult': m18.PermissionResult.fromJson,
  'PermissionResultDetails': m18.PermissionResultDetails.fromJson,
  'BoqLineItemListItem': m19.BoqLineItemListItem.fromJson,
  'BoqLineItemDetail': m19.BoqLineItemDetail.fromJson,
  'BoqLineItemBoqHeader': m19.BoqLineItemBoqHeader.fromJson,
  'BudgetLineHistoryByIdData': m20.BudgetLineHistoryByIdData.fromJson,
  'BudgetLineFetchResponse': m20.BudgetLineFetchResponse.fromJson,
  'BudgetLineGrandTotal': m20.BudgetLineGrandTotal.fromJson,
  'BudgetLinePageTotal': m20.BudgetLinePageTotal.fromJson,
  'BudgetLineItemType': m20.BudgetLineItemType.fromJson,
  'BudgetLineItemTypeCategory': m20.BudgetLineItemTypeCategory.fromJson,
  'BudgetLineListDetail': m20.BudgetLineListDetail.fromJson,
  'BudgetLineDetail': m20.BudgetLineDetail.fromJson,
  'BudgetLineBoqItemDetail': m20.BudgetLineBoqItemDetail.fromJson,
  'BudgetHeaderDetail': m21.BudgetHeaderDetail.fromJson,
  'BudgetHeaderListItem': m21.BudgetHeaderListItem.fromJson,
  'BudgetVersion': m21.BudgetVersion.fromJson,
  'BudgetVersionDetail': m21.BudgetVersionDetail.fromJson,
  'BudgetLineUtilsResponse': m22.BudgetLineUtilsResponse.fromJson,
  'BudgetLineUtilsLineItem': m22.BudgetLineUtilsLineItem.fromJson,
  'BudgetLineUtilsBudgetVersion': m22.BudgetLineUtilsBudgetVersion.fromJson,
  'ProjectDetail': m23.ProjectDetail.fromJson,
  'ProjectDetailProjectTypeModel': m23.ProjectDetailProjectTypeModel.fromJson,
  'RequisitionUnitModel': m24.RequisitionUnitModel.fromJson,
  'RequisitionUtilsProjectWorkModel':
      m24.RequisitionUtilsProjectWorkModel.fromJson,
  'RequisitionProjectModel': m24.RequisitionProjectModel.fromJson,
  'RequisitionUtilsEmployeeModel': m24.RequisitionUtilsEmployeeModel.fromJson,
  'RequisitionCostCenterModel': m24.RequisitionCostCenterModel.fromJson,
  'RequisitionWarehouseModel': m24.RequisitionWarehouseModel.fromJson,
  'RequisitionLineHistoryByIdData': m24.RequisitionLineHistoryByIdData.fromJson,
  'RequisitionListItemModel': m24.RequisitionListItemModel.fromJson,
  'CanRaiseForPoModel': m24.CanRaiseForPoModel.fromJson,
  'StatusPriorityBreakdownModel': m24.StatusPriorityBreakdownModel.fromJson,
  'PoStatsModel': m24.PoStatsModel.fromJson,
  'PoStatModel': m24.PoStatModel.fromJson,
  'ProjectBreakdownModel': m24.ProjectBreakdownModel.fromJson,
  'OverdueStatsModel': m24.OverdueStatsModel.fromJson,
  'RequisitionStatisticsModel': m24.RequisitionStatisticsModel.fromJson,
  'ListPaginationModel': m24.ListPaginationModel.fromJson,
  'RequisitionListResponseModel': m24.RequisitionListResponseModel.fromJson,
  'RequisitionLinesByRequisitionResponse':
      m24.RequisitionLinesByRequisitionResponse.fromJson,
  'RequisitionDetailModel': m24.RequisitionDetailModel.fromJson,
  'RequisitionLineItemModel': m24.RequisitionLineItemModel.fromJson,
  'RequisitionLinesUtilsModel': m24.RequisitionLinesUtilsModel.fromJson,
  'RaisedForPoResponse': m24.RaisedForPoResponse.fromJson,
  'RequisitionInfoForPoRaiseResponse':
      m24.RequisitionInfoForPoRaiseResponse.fromJson,
  'RequisitionLineItemForPoRaiseResponse':
      m24.RequisitionLineItemForPoRaiseResponse.fromJson,
  'OverBudgetItemModel': m24.OverBudgetItemModel.fromJson,
  'CanApprove': m25.CanApprove.fromJson,
  'CanOverride': m25.CanOverride.fromJson,
  'UtilsCompanyModel': m26.UtilsCompanyModel.fromJson,
};

void main() {
  for (final MapEntry(key: name, value: fromJson) in _models.entries) {
    test('$name reads an answer with every field missing', () {
      expect(() => fromJson(<String, dynamic>{}), returnsNormally);
    });
  }
}
