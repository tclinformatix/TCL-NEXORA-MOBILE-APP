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
import 'package:nexora/models/assetManagement/asset_models.dart' as m11;
import 'package:nexora/models/assetManagement/asset_subcategory_models.dart'
    as m12;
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
import 'package:nexora/models/signatory_details_model.dart' as m25;
import 'package:nexora/models/utils_company_model.dart' as m26;
import 'package:nexora/models/assetManagement/asset_assignment_models.dart'
    as n0;
import 'package:nexora/models/assetManagement/asset_fuel_log_models.dart' as n1;
import 'package:nexora/models/assetManagement/asset_maintenance_plan_models.dart'
    as n2;
import 'package:nexora/models/assetManagement/asset_meter_reading_models.dart'
    as n3;
import 'package:nexora/models/assetManagement/asset_work_log_models.dart' as n4;
import 'package:nexora/models/assetManagement/asset_record_models.dart' as n5;
import 'package:nexora/models/assetManagement/asset_request_models.dart' as n6;
import 'package:nexora/models/assetManagement/asset_return_models.dart' as n7;
import 'package:nexora/models/assetManagement/asset_setup_models.dart' as n8;
import 'package:nexora/models/common/erp_utils_models.dart' as n20;
import 'package:nexora/models/procurementManagement/raised_requisition_models.dart'
    as n21;
import 'package:nexora/models/procurementManagement/rfq_models.dart' as n22;
import 'package:nexora/models/procurementManagement/comparative_statement_models.dart'
    as ncs;
import 'package:nexora/models/procurementManagement/purchase_order_models.dart'
    as npo;
import 'package:nexora/models/procurementManagement/terms_and_conditions_models.dart'
    as ntc;
import 'package:nexora/models/procurementManagement/procurement_accounting_config_models.dart'
    as npc;
import 'package:nexora/models/procurementManagement/vendor_adjustment_models.dart'
    as nva;
import 'package:nexora/models/procurementManagement/vendor_bill_models.dart'
    as nvb;
import 'package:nexora/models/procurementManagement/supplier_quotation_models.dart'
    as nsq;
import 'package:nexora/models/inventoryManagement/inventory_item_models.dart'
    as niim;
import 'package:nexora/models/inventoryManagement/item_category_models.dart'
    as nicm;
import 'package:nexora/models/inventoryManagement/item_models.dart' as nim;
import 'package:nexora/models/inventoryManagement/item_sub_category_models.dart'
    as niscm;
import 'package:nexora/models/inventoryManagement/uom_conversion_models.dart'
    as nuomc;
import 'package:nexora/models/inventoryManagement/uom_models.dart' as nuom;
import 'package:nexora/models/requisitionManagement/daily_site_models.dart'
    as n9;
import 'package:nexora/models/requisitionManagement/requisition_models.dart'
    as n11;
import 'package:nexora/models/requisitionManagement/requisition_utils_models.dart'
    as n12;
import 'package:nexora/models/requisitionManagement/summarizer_models.dart'
    as n13;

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
  'CanApprove': m25.CanApprove.fromJson,
  'CanOverride': m25.CanOverride.fromJson,
  'UtilsCompanyModel': m26.UtilsCompanyModel.fromJson,
  'AssetAssignmentRow': n0.AssetAssignmentRow.fromJson,
  'AssetAssignmentRecord': n0.AssetAssignmentRecord.fromJson,
  'FuelLogRow': n1.FuelLogRow.fromJson,
  'FuelLogRecord': n1.FuelLogRecord.fromJson,
  'FuelTotals': n1.FuelTotals.fromJson,
  'MaintenancePlanRow': n2.MaintenancePlanRow.fromJson,
  'MaintenancePlanRecord': n2.MaintenancePlanRecord.fromJson,
  'MeterReadingRow': n3.MeterReadingRow.fromJson,
  'MeterReadingRecord': n3.MeterReadingRecord.fromJson,
  'WorkLogRow': n4.WorkLogRow.fromJson,
  'WorkLogRecord': n4.WorkLogRecord.fromJson,
  'WorkTotals': n4.WorkTotals.fromJson,
  'AssetSubCategoryOption': n5.AssetSubCategoryOption.fromJson,
  'AssetRow': n5.AssetRow.fromJson,
  'AssetDepreciation': n5.AssetDepreciation.fromJson,
  'AssetAssignmentEntry': n5.AssetAssignmentEntry.fromJson,
  'AssetCustodianEntry': n5.AssetCustodianEntry.fromJson,
  'AssetStatusEntry': n5.AssetStatusEntry.fromJson,
  'AssetRecord': n5.AssetRecord.fromJson,
  'AssetRequestRow': n6.AssetRequestRow.fromJson,
  'AssetRequestAssignment': n6.AssetRequestAssignment.fromJson,
  'AssetRequestRecord': n6.AssetRequestRecord.fromJson,
  'AssetReturnRow': n7.AssetReturnRow.fromJson,
  'AssetReturnRecord': n7.AssetReturnRecord.fromJson,
  'ErpStatic': n20.ErpStatic.fromJson,
  'ErpOption': n20.ErpOption.fromJson,
  'ErpEmployee': n20.ErpEmployee.fromJson,
  'RaisedRequisitionRow': n21.RaisedRequisitionRow.fromJson,
  'RaisedStatistics': n21.RaisedStatistics.fromJson,
  'RaisedLine': n21.RaisedLine.fromJson,
  'RaisedRequisitionRecord': n21.RaisedRequisitionRecord.fromJson,
  'RaiseResult': n21.RaiseResult.fromJson,
  'RfqRow': n22.RfqRow.fromJson,
  'RfqLine': n22.RfqLine.fromJson,
  'RfqSupplier': n22.RfqSupplier.fromJson,
  'RfqRecord': n22.RfqRecord.fromJson,
  'RfqVendor': n22.RfqVendor.fromJson,
  'RfqVendor.fromMatch': n22.RfqVendor.fromMatch,
  'RfqRaiseResult': n22.RfqRaiseResult.fromJson,
  'SupplierQuotationRow': nsq.SupplierQuotationRow.fromJson,
  'SupplierQuotationLine': nsq.SupplierQuotationLine.fromJson,
  'SupplierQuotationRecord': nsq.SupplierQuotationRecord.fromJson,
  'ComparisonRow': ncs.ComparisonRow.fromJson,
  'ComparableQuotation': ncs.ComparableQuotation.fromJson,
  'ComparedQuotation': ncs.ComparedQuotation.fromJson,
  'ComparisonPrice': ncs.ComparisonPrice.fromJson,
  'ComparisonLine': ncs.ComparisonLine.fromJson,
  'ComparisonSupplierTotal': ncs.ComparisonSupplierTotal.fromJson,
  'ComparisonOrder': ncs.ComparisonOrder.fromJson,
  'ComparisonRecord': ncs.ComparisonRecord.fromJson,
  'PurchaseOrderRow': npo.PurchaseOrderRow.fromJson,
  'TermsRow': ntc.TermsRow.fromJson,
  'TermsRecord': ntc.TermsRecord.fromJson,
  'UomRow': nuom.UomRow.fromJson,
  'UomRecord': nuom.UomRecord.fromJson,
  'UomConversion': nuomc.UomConversion.fromJson,
  'ItemCategory': nicm.ItemCategory.fromJson,
  'ItemSubCategory': niscm.ItemSubCategory.fromJson,
  'ItemDetail': nim.ItemDetail.fromJson,
  'ItemSupplier': nim.ItemSupplier.fromJson,
  'ItemStockBalance': nim.ItemStockBalance.fromJson,
  'ItemStockAlert': nim.ItemStockAlert.fromJson,
  'InventoryItem': niim.InventoryItem.fromJson,
  'UomOption': nuomc.UomOption.fromJson,
  'AccountingConfigRecord': npc.AccountingConfigRecord.fromJson,
  'VendorBillRow': nvb.VendorBillRow.fromJson,
  'VendorBillLine': nvb.VendorBillLine.fromJson,
  'VendorBillAdjustment': nvb.VendorBillAdjustment.fromJson,
  'VendorBillTaxLine': nvb.VendorBillTaxLine.fromJson,
  'VendorBillEvent': nvb.VendorBillEvent.fromJson,
  'VendorBillPending': nvb.VendorBillPending.fromJson,
  'VendorBillRecord': nvb.VendorBillRecord.fromJson,
  'VendorBillMatchResult': nvb.VendorBillMatchResult.fromJson,
  'ExpectedAdjustment': nvb.ExpectedAdjustment.fromJson,
  'BillableGrnLine': nvb.BillableGrnLine.fromJson,
  'BillSupplier': nvb.BillSupplier.fromJson,
  'VendorAdjustmentRow': nva.VendorAdjustmentRow.fromJson,
  'VendorAdjustmentLine': nva.VendorAdjustmentLine.fromJson,
  'VendorAdjustmentStep': nva.VendorAdjustmentStep.fromJson,
  'VendorAdjustmentRecord': nva.VendorAdjustmentRecord.fromJson,
  'OpenCredit': nva.OpenCredit.fromJson,
  'OpenBill': nva.OpenBill.fromJson,
  'AdjustmentSupplier': nva.AdjustmentSupplier.fromJson,
  'SuggestedLine': nva.SuggestedLine.fromJson,
  'PoLine': npo.PoLine.fromJson,
  'PoSourceLine': npo.PoSourceLine.fromJson,
  'PoAdjustment': npo.PoAdjustment.fromJson,
  'PurchaseOrderRecord': npo.PurchaseOrderRecord.fromJson,
  'PoCurrency': npo.PoCurrency.fromJson,
  'PoTermsTemplate': npo.PoTermsTemplate.fromJson,
  'PoSource': npo.PoSource.fromJson,
  'PoStatusLogEntry': npo.PoStatusLogEntry.fromJson,
  'PoStatusLog': npo.PoStatusLog.fromJson,
  'AssetClassRow': n8.AssetClassRow.fromJson,
  'AssetFieldRule': n8.AssetFieldRule.fromJson,
  'AssetClassDetail': n8.AssetClassDetail.fromJson,
  'AssetSummary': n8.AssetSummary.fromJson,
  'AssetApprovalLevel': n8.AssetApprovalLevel.fromJson,
  'DailySiteLine': n9.DailySiteLine.fromJson,
  'DailySiteProject': n9.DailySiteProject.fromJson,
  'DailySiteStaticUtils': n9.DailySiteStaticUtils.fromJson,
  'DailySiteLineOption': n9.DailySiteLineOption.fromJson,
  'RequisitionPurchaseOrder': n11.RequisitionPurchaseOrder.fromJson,
  'RequisitionRaisedRecord': n11.RequisitionRaisedRecord.fromJson,
  'RequisitionPurchaseOrders': n11.RequisitionPurchaseOrders.fromJson,
  'RequisitionMaterialIssue': n11.RequisitionMaterialIssue.fromJson,
  'RequisitionMaterialIssues': n11.RequisitionMaterialIssues.fromJson,
  'RequisitionStockTransfer': n11.RequisitionStockTransfer.fromJson,
  'RequisitionStockTransfers': n11.RequisitionStockTransfers.fromJson,
  'RequisitionItemHistoryRow': n11.RequisitionItemHistoryRow.fromJson,
  'RequisitionItemHistoryPage': n11.RequisitionItemHistoryPage.fromJson,
  'RequisitionItemHistorySummary': n11.RequisitionItemHistorySummary.fromJson,
  'CanRaiseForPoModel': n11.CanRaiseForPoModel.fromJson,
  'RequisitionListItem': n11.RequisitionListItem.fromJson,
  'PoStatModel': n11.PoStatModel.fromJson,
  'PoStatsModel': n11.PoStatsModel.fromJson,
  'ProjectBreakdownModel': n11.ProjectBreakdownModel.fromJson,
  'OverdueStatsModel': n11.OverdueStatsModel.fromJson,
  'RequisitionStatisticsModel': n11.RequisitionStatisticsModel.fromJson,
  'RequisitionListResponse': n11.RequisitionListResponse.fromJson,
  'RequisitionBudgetSummary': n11.RequisitionBudgetSummary.fromJson,
  'RequisitionDetail': n11.RequisitionDetail.fromJson,
  'RequisitionLine': n11.RequisitionLine.fromJson,
  'RequisitionLines': n11.RequisitionLines.fromJson,
  'RequisitionQuantityAdjustment': n11.RequisitionQuantityAdjustment.fromJson,
  'RequisitionHistoryByIdData': n11.RequisitionHistoryByIdData.fromJson,
  'RequisitionLineHistoryByIdData': n11.RequisitionLineHistoryByIdData.fromJson,
  'RequisitionStaticUtils': n12.RequisitionStaticUtils.fromJson,
  'RequisitionBudgetStats': n12.RequisitionBudgetStats.fromJson,
  'RequisitionItemOption': n12.RequisitionItemOption.fromJson,
  'TopSheetRow': n13.TopSheetRow.fromJson,
  'TopSheet': n13.TopSheet.fromJson,
  'SummarizeProject': n13.SummarizeProject.fromJson,
  'SummarizeJob': n13.SummarizeJob.fromJson,
  'SummarizerTrendDay': n13.SummarizerTrendDay.fromJson,
  'SummarizerAnalytics': n13.SummarizerAnalytics.fromJson,
};

void main() {
  for (final MapEntry(key: name, value: fromJson) in _models.entries) {
    test('$name reads an answer with every field missing', () {
      expect(() => fromJson(<String, dynamic>{}), returnsNormally);
    });
  }
}
