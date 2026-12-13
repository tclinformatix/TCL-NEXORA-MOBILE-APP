// Minimal bodies the ERP accounting, project and requisition models accept:
// every key their fromJson reads without a null check, generated from
// lib/models. Nested models are filled with their own minimal body.

/// One company the ERP utils answers offer, so lists have one to show.
const erpCompany = <String, dynamic>{
  'id': 'c-1',
  'reference_id': '1',
  'company_name': 'Tanvir Constructions',
};

const voucherModelBasic = <String, dynamic>{
  'id': 'x',
  'company': 'x',
  'journal': 'x',
  'journal_code': 'x',
  'journal_name': 'x',
  'date': '2026-01-01',
  'period': 'x',
  'period_name': 'x',
  'doc_no': 'x',
  'status': 'x',
  'currency_code': 'x',
  'line_count': 1,
  'total_debit': 1.0,
  'total_credit': 1.0,
  'can_be_resubmitted': false,
};
const voucherEntriesResponse = <String, dynamic>{
  'count': 1,
  'total_pages': 1,
  'current_page': 1,
  'results': <dynamic>[],
};
const voucherDetailModel = <String, dynamic>{
  'id': 'x',
  'company': 'x',
  'journal': 'x',
  'journal_code': 'x',
  'journal_name': 'x',
  'date': '2026-01-01',
  'period': 'x',
  'period_name': 'x',
  'doc_no': 'x',
  'status': 'x',
  'reference': 'x',
  'narration': 'x',
  'currency': 1,
  'currency_code': 'x',
  'coa_entity_type': 'x',
  'coa_entity_id': 'x',
  'coa_entity_name': 'x',
  'reference_id': 'x',
  'lines': <dynamic>[],
  'signatory_details': <String, dynamic>{},
};
const voucherLineModel = <String, dynamic>{
  'id': 'x',
  'line_no': 1,
  'account': 1,
  'account_code': 'x',
  'account_name': 'x',
  'cost_center': '100.00',
  'cost_center_name': 'x',
  'debit': '1',
  'credit': '1',
};
const voucherHistoryByIdResponse = <String, dynamic>{
  'journal_entry_id': 'x',
  'company': 'x',
  'journal_name': 'x',
  'doc_no': 'x',
  'status': 'x',
};
const voucherTypeModel = <String, dynamic>{
  'company': 'x',
  'name': 'x',
  'category': 'x',
  'allow_manual': false,
  'default_currency': 1,
};
const accountingVoucherUtilsModel = <String, dynamic>{
  'journal_entry_statuses': <dynamic>[],
  'companies': <dynamic>[erpCompany],
  'company_journals': <dynamic>[],
  'company_fiscal_period': <dynamic>[],
  'company_currency': <dynamic>[],
  'accounting_condigurations': utilsAccountingConfigModel,
};
const voucherLinesUtilsModel = <String, dynamic>{
  'accounts': <dynamic>[],
  'cost_centers': <dynamic>[],
};
const voucherLinesUtilsAccountModel = <String, dynamic>{
  'id': 1,
  'code': 'x',
  'name': 'x',
  'account_type': 'x',
  'coa_entity_type': 'x',
  'coa_entity_id': 'x',
  'coa_entity_name': 'x',
  'description': 'x',
  'is_active': false,
  'is_header': false,
  'level': 1,
  'normal_balance': '100.00',
};
const voucherLinesUtilsCostCenterModel = <String, dynamic>{
  'id': 'x',
  'cost_center_name': 'x',
};
const utilsCompanyFiscalPeriodModel = <String, dynamic>{};
const utilsAccountingConfigModel = <String, dynamic>{
  'entity_types': <dynamic>[],
};
const voucherTypeHistoryByIdResponse = <String, dynamic>{
  'id': 'x',
  'journal_code': 'x',
  'journal_name': 'x',
  'journal_sequence_prefix': 'x',
  'company_name': 'x',
};
const accountingConfigCompanyModel = <String, dynamic>{
  'id': 'x',
  'reference_id': 'x',
  'reference_source': 'x',
  'company_name': 'x',
  'company_legal_name': 'x',
  'company_short_name': 'x',
  'company_type': 'x',
  'company_status': 'x',
  'address_line1': 'x',
  'address_line2': 'x',
  'city': 'x',
  'state_province': 'x',
  'postal_code': 'x',
  'country': 'x',
  'health': 'x',
  'last_synced_at': '2026-01-01',
  'created_at': '2026-01-01',
};
const fiscalYearModel = <String, dynamic>{
  'id': 'x',
  'company': 'x',
  'company_name': 'x',
  'start_date': '2026-01-01',
  'end_date': '2026-01-01',
  'is_active': false,
  'is_closed': false,
  'fiscal_periods': <dynamic>[],
};
const fiscalPeriodModel = <String, dynamic>{
  'id': 'x',
  'fiscal_year': 'x',
  'name': 'x',
  'start_date': '2026-01-01',
  'end_date': '2026-01-01',
  'status': <String, dynamic>{},
};
const fxRateModel = <String, dynamic>{
  'id': 'x',
  'from_currency': 1,
  'to_currency': 1,
  'from_currency_code': 'x',
  'to_currency_code': 'x',
  'rate': '100.00',
  'date': '2026-01-01',
  'company': 'x',
};
const currencyHistoryByIdResponse = <String, dynamic>{};
const fxRateHistoryByIdResponse = <String, dynamic>{};
const fiscalYearHistoryByIdResponse = <String, dynamic>{};
const fiscalPeriodHistoryByIdResponse = <String, dynamic>{};
const accountingConfig = <String, dynamic>{};
const accountingConfigsResponseModel = <String, dynamic>{};
const accountingConfigUtilsModel = <String, dynamic>{
  'companies': <dynamic>[erpCompany],
  'fiscal_years': <dynamic>[],
  'entity_types': <dynamic>[],
};
const currencyModel = <String, dynamic>{
  'id': 1,
  'company': 'x',
  'code': 'x',
  'name': 'x',
  'symbol': 'x',
  'precision': 1,
};
const boqLineItemWorkBreakdown = <String, dynamic>{
  'pk': 1,
  'work_type': 'x',
  'name': 'x',
  'code': 'x',
};
const boqLineItemListItem = <String, dynamic>{
  'id': 1,
  'boq_header_title': 'x',
  'work_type': 'x',
  'work_breakdown_name': 'x',
  'work_breakdown_code': 'x',
  'code': 'x',
  'description': 'x',
  'unit': 'x',
  'quantity': '1',
  'rate': '1',
  'estimated_cost': '1',
  'item_name': 'x',
  'created_at': '2026-03-01T09:00:00Z',
  'updated_at': '2026-03-01T09:00:00Z',
};
const boqLineItemDetail = <String, dynamic>{
  'id': 1,
  'boq_header_pk': 'x',
  'project_code': 'x',
  'boq_header_title': 'x',
  'boq_header_version': 'x',
  'work_breakdown': boqLineItemWorkBreakdown,
  'code': 'x',
  'unit': 'x',
  'quantity': '1',
  'rate': '1',
  'estimated_cost': '1',
  'item_name': 'x',
  'created_at': '2026-03-01T09:00:00Z',
  'updated_at': '2026-03-01T09:00:00Z',
};
const boqLineItemHistoryByIdData = <String, dynamic>{
  'boq_header_title': 'x',
  'boq_header_version': 1,
};
const boqLineItemUnit = <String, dynamic>{
  'pk': 'x',
  'name': 'x',
  'symbol': 'x',
};
const boqLineItemProject = <String, dynamic>{
  'pk': 'x',
  'name': 'x',
  'code': 'x',
};
const boqLineItemBoqHeader = <String, dynamic>{
  'pk': 1,
  'name': 'x',
  'code': 'x',
};
const boqLineItemUtils = <String, dynamic>{
  'companies': <dynamic>[erpCompany],
  'work_breakdown': <dynamic>[],
  'units': <dynamic>[],
};
const fetchBoqLineItemsResponse = <String, dynamic>{
  'count': 1,
  'total_pages': 1,
  'current_page': 1,
  'results': <dynamic>[boqLineItemListItem],
};
const boqHeaderListItem = <String, dynamic>{
  'id': 1,
  'code': 'x',
  'title': 'x',
  'version': 1,
  'status': 'x',
  'status_display': 'x',
  'project_name': 'x',
  'project_code': 'x',
  'project_work_name': 'x',
  'project_work_id': 'x',
  'created_at': '2026-03-01T09:00:00Z',
  'updated_at': '2026-03-01T09:00:00Z',
};
const fetchBoqHeadersResponse = <String, dynamic>{
  'count': 1,
  'total_pages': 1,
  'current_page': 1,
  'results': <dynamic>[boqHeaderListItem],
};
const boqHeaderDetailProject = <String, dynamic>{
  'project_code': 'x',
  'project_name': 'x',
  'project_type': 'x',
};
const boqHeaderDetailProjectWork = <String, dynamic>{
  'project_work_id': 'x',
  'project_work_name': 'x',
  'project_work_status': 'x',
  'status_display': 'x',
};
const boqHeaderDetail = <String, dynamic>{
  'id': 1,
  'code': 'x',
  'title': 'x',
  'version': 1,
  'status': 'x',
  'status_display': 'x',
  'project': boqHeaderDetailProject,
  'project_work': boqHeaderDetailProjectWork,
  'created_at': '2026-03-01T09:00:00Z',
  'updated_at': '2026-03-01T09:00:00Z',
};
const boqHeaderHistoryByIdData = <String, dynamic>{
  'code': 'x',
  'boq_header_status': 'x',
  'project_name': 'x',
  'project_code': 'x',
  'project_work_name': 'x',
  'title': 'x',
  'version': 1,
};
const boqUtilsProjectModel = <String, dynamic>{
  'project_code': 'x',
  'project_name': 'x',
  'project_type_name': 'x',
  'company_name': 'x',
  'works_count': 1,
};
const boqUtilsProjectWorkModel = <String, dynamic>{
  'project_work_id': 'x',
  'project_work_name': 'x',
  'project_name': 'x',
  'project_code': 'x',
  'project_work_status': 'x',
  'status_display': 'x',
};
const boqHeaderUtilsModel = <String, dynamic>{
  'companies': <dynamic>[erpCompany],
  'boq_header_statuses': <dynamic>[],
  'projects': <dynamic>[],
  'project_works': <dynamic>[],
};
const boqWorkBreakdownUtilsModel = <String, dynamic>{
  'pk': 1,
  'name': 'x',
  'code': 'x',
};
const budgetLineHistoryByIdData = <String, dynamic>{
  'id': 'x',
  'boq_budgeting_header': '100.00',
  'version_id': 1,
  'boq_item': 'x',
  'unit': 'x',
  'planned_quantity': 1.0,
  'planned_rate': 1.0,
  'planned_cost': 1.0,
  'consumption': 1.0,
};
const budgetLineFetchResponse = <String, dynamic>{
  'count': 1,
  'total_pages': 1,
  'current_page': 1,
  'results': <String, dynamic>{},
};
const budgetLineGrandTotal = <String, dynamic>{
  'total_cost': 1.0,
  'total_quantity': 1.0,
};
const budgetLinePageTotal = <String, dynamic>{
  'total_cost': 1.0,
  'total_quantity': 1.0,
};
const budgetLineItemType = <String, dynamic>{
  'total_cost': 1.0,
  'total_quantity': 1.0,
};
const budgetLineItemTypeCategory = <String, dynamic>{};
const budgetLineListDetail = <String, dynamic>{
  'id': 'x',
  'budget_header_title': '100.00',
  'budget_header_version': '100.00',
  'boq_item': budgetLineBoqItem,
  'boq_item_category': budgetBoqItemCategory,
  'boq_item_sub_category': budgetBoqItemSubCategory,
  'boq_item_type': 'x',
  'planned_quantity': '1',
  'planned_rate': '1',
  'planned_cost': '1',
  'consumption': '1',
};
const budgetLineBoqItem = <String, dynamic>{
  'id': 'x',
  'sku': 'x',
  'company': 'x',
  'company_name': 'x',
  'sub_category': 'x',
  'category_name': 'x',
  'category_code': 'x',
  'sub_category_name': 'x',
  'name': 'x',
  'base_uom': 'x',
  'base_uom_name': 'x',
  'base_uom_symbol': 'x',
  'purchase_uom': 'x',
  'purchase_uom_name': 'x',
  'purchase_uom_symbol': 'x',
  'sale_uom': 'x',
  'sale_uom_name': 'x',
  'sale_uom_symbol': 'x',
  'is_stock_item': false,
  'is_service': false,
  'is_producible': false,
  'is_tool': false,
  'min_stock_level': 'x',
  'reorder_qty': '100.00',
  'is_batch_tracked': false,
  'is_serial_tracked': false,
  'is_active': false,
};
const budgetBoqItemCategory = <String, dynamic>{
  'item_category_id': 'x',
  'item_category_name': 'x',
};
const budgetBoqItemSubCategory = <String, dynamic>{
  'item_sub_category_id': 'x',
  'item_sub_category_name': 'x',
};
const budgetLineDetail = <String, dynamic>{
  'id': 'x',
  'budget_header_title': '100.00',
  'budget_header_version': '100.00',
  'boq_item_type': 'x',
  'boq_item': budgetLineBoqItemDetail,
  'unit': budgetLineUnitDetail,
  'planned_quantity': '1',
  'planned_rate': '1',
  'planned_cost': '1',
  'consumption': '1',
};
const budgetLineUnitDetail = <String, dynamic>{
  'id': 'x',
  'company_id': 'x',
  'company_name': 'x',
  'name': 'x',
  'symbol': 'x',
};
const budgetLineBoqItemDetail = <String, dynamic>{
  'id': 'x',
  'company': 'x',
  'company_name': 'x',
  'category': budgetBoqItemCategoryDetail,
  'sub_category_detail': budgetBoqItemSubCategoryDetail,
  'base_uom_detail': budgetBoqItemUomDetail,
  'purchase_uom_detail': budgetBoqItemUomDetail,
  'sale_uom_detail': budgetBoqItemUomDetail,
  'name': 'x',
  'sku': 'x',
  'is_stock_item': false,
  'is_service': false,
  'is_producible': false,
  'is_tool': false,
  'min_stock_level': 'x',
  'reorder_qty': '100.00',
  'is_batch_tracked': false,
  'is_serial_tracked': false,
  'is_active': false,
};
const budgetBoqItemCategoryDetail = <String, dynamic>{
  'id': 'x',
  'code': 'x',
  'name': 'x',
};
const budgetBoqItemSubCategoryDetail = <String, dynamic>{
  'id': 'x',
  'name': 'x',
};
const budgetBoqItemUomDetail = <String, dynamic>{
  'id': 'x',
  'name': 'x',
  'symbol': 'x',
};
const budgetHeaderHistoryByIdData = <String, dynamic>{
  'id': 'x',
  'boq_code': 'x',
  'title': 'x',
  'status': 'x',
};
const budgetHeaderDetail = <String, dynamic>{
  'id': 'x',
  'title': 'x',
  'boq_header_pk': 'x',
  'boq_header_code': 'x',
  'boq_header_project_code': 'x',
  'boq_header_project_name': 'x',
  'status_display': 'x',
  'can_submit': false,
  'can_resubmit': false,
  'boq_budget_latest_version_pk': 1,
  'boq_budget_versions': <dynamic>[],
  'signatory_details': <String, dynamic>{},
  'created_at': '2026-01-01',
  'created_by': createdByDetail,
  'boq_header_line_estimated_cost': 1.0,
};
const budgetHeaderListItem = <String, dynamic>{
  'id': 'x',
  'title': 'x',
  'boq_header_pk': 'x',
  'boq_header_code': 'x',
  'boq_header_project_code': 'x',
  'status_display': 'x',
  'created_at': '2026-01-01',
  'boq_budget_versions': <dynamic>[],
};
const budgetVersion = <String, dynamic>{
  'id': 1,
  'budget_header_title': '100.00',
  'version_no': 1,
  'created_at': '2026-01-01',
};
const createdByDetail = <String, dynamic>{
  'employee_id': 'x',
  'employee_full_name': 'x',
  'company_name': 'x',
};
const budgetVersionDetail = <String, dynamic>{
  'id': 1,
  'budget_header_title': '100.00',
  'version_no': 1,
  'created_by': createdByDetail,
  'created_at': '2026-01-01',
};
const fetchBudgetHeadersResponse = <String, dynamic>{
  'count': 1,
  'total_pages': 1,
  'current_page': 1,
  'results': <dynamic>[budgetHeaderListItem],
};
const budgetHeaderUtilsResponse = <String, dynamic>{
  'companies': <dynamic>[erpCompany],
};
const budgetLineUtilsResponse = <String, dynamic>{
  'boq_item_types': <String, dynamic>{},
  'companies': <dynamic>[erpCompany],
};
const budgetLineUtilsItemType = <String, dynamic>{};
const budgetLineUtilsItemCategory = <String, dynamic>{
  'id': 'x',
  'code': 'x',
  'company': 'x',
  'company_name': 'x',
  'name': 'x',
  'valuation_method': 'x',
  'valuation_method_display': 'x',
  'is_active': false,
  'category_priority': 1,
};
const budgetLineUtilsProject = <String, dynamic>{
  'project_code': 'x',
  'project_name': 'x',
};
const budgetLineUtilsItemSubCategory = <String, dynamic>{
  'id': 'x',
  'category': 'x',
  'category_name': 'x',
  'category_code': 'x',
  'company_name': 'x',
  'name': 'x',
};
const budgetLineUtilsBoqHeaders = <String, dynamic>{
  'boq_header_code': 'x',
  'title': 'x',
};
const budgetLineUtilsLineItem = <String, dynamic>{
  'boq_header_line_item_pk': 1,
  'boq_header_line_item_code': 'x',
};
const budgetLineUtilsBudgetHeader = <String, dynamic>{
  'boq_budgeting_header_pk': '100.00',
  'title': 'x',
};
const budgetLineUtilsBudgetVersion = <String, dynamic>{
  'boq_budget_version_pk': 1,
  'version_no': 1,
};
const projectUtilsProjectType = <String, dynamic>{
  'id': 'x',
  'type_name': 'x',
  'company_name': 'x',
  'company_reference_id': 'x',
  'project_count': 1,
};
const projectUtilsLocation = <String, dynamic>{
  'id': 'x',
  'reference_id': 'x',
  'location_name': 'x',
};
const projectUtilsEmployee = <String, dynamic>{
  'employee_id': 'x',
  'employee_full_name': 'x',
};
const projectsUtilsModel = <String, dynamic>{
  'companies': <dynamic>[erpCompany],
  'project_types': <dynamic>[],
  'location': <dynamic>[],
  'employees': <dynamic>[],
};
const projectListItem = <String, dynamic>{
  'project_code': 'x',
  'project_name': 'x',
  'project_type_name': 'x',
  'company_name': 'x',
  'works_count': 1,
  'created_at': '2026-03-01T09:00:00Z',
};
const fetchProjectsResponse = <String, dynamic>{
  'count': 1,
  'total_pages': 1,
  'current_page': 1,
  'results': <dynamic>[projectListItem],
};
const projectDetailWork = <String, dynamic>{
  'project_work_id': 'x',
  'project_work_name': 'x',
  'project_work_status': 'x',
  'created_at': '2026-03-01T09:00:00Z',
};
const projectStatistics = <String, dynamic>{
  'total_works': 1,
  'status_breakdown': <String, dynamic>{},
};
const projectDetail = <String, dynamic>{
  'project_code': 'x',
  'project_name': 'x',
  'project_type': projectDetailProjectTypeModel,
  'project_location': projectDetailsLocationModel,
  'manager': projectDetailManagerModel,
  'works': <dynamic>[],
  'statistics': projectStatistics,
};
const projectDetailProjectTypeModel = <String, dynamic>{
  'id': 'x',
  'type_name': 'x',
  'company': projectTypeUtilsCompanyModel,
};
const projectDetailManagerModel = <String, dynamic>{
  'employee_id': 'x',
  'employee_full_name': 'x',
  'employee_status': 'x',
  'health': 'x',
};
const projectDetailsLocationModel = <String, dynamic>{
  'id': 'x',
  'reference_id': 'x',
  'location_name': 'x',
  'location_code': 'x',
  'city': 'x',
  'country': 'x',
};
const projectHistoryByIdData = <String, dynamic>{
  'project_code': 'x',
  'project_name': 'x',
  'company_name': 'x',
};
const projectTypeUtilsCompanyModel = <String, dynamic>{
  'id': 'x',
  'reference_id': 'x',
  'company_name': 'x',
};
const projectTypeUtilsModel = <String, dynamic>{};
const fetchProjectTypesResponse = <String, dynamic>{
  'count': 1,
  'total_pages': 1,
  'current_page': 1,
  'results': <dynamic>[projectTypeListItem],
};
const projectTypeListItem = <String, dynamic>{
  'id': 'x',
  'type_name': 'x',
  'company_name': 'x',
  'company_reference_id': 'x',
  'project_count': 1,
};
const projectTypeDetailCompany = <String, dynamic>{
  'id': 'x',
  'reference_id': 'x',
  'company_name': 'x',
  'company_short_name': 'x',
  'health': 'x',
};
const projectTypeProject = <String, dynamic>{
  'project_code': 'x',
  'project_name': 'x',
};
const projectTypeDetail = <String, dynamic>{
  'id': 'x',
  'type_name': 'x',
  'company': projectTypeDetailCompany,
};
const projectTypeHistoryByIdData = <String, dynamic>{
  'project_type_id': 'x',
  'type_name': 'x',
  'company_name': 'x',
};
const projectWorkListItem = <String, dynamic>{
  'project_work_id': 'x',
  'project_work_name': 'x',
  'project_name': 'x',
  'project_code': 'x',
  'project_work_status': 'x',
  'status_display': 'x',
  'created_at': '2026-03-01T09:00:00Z',
  'is_overdue': false,
};
const fetchProjectWorksResponse = <String, dynamic>{
  'count': 1,
  'total_pages': 1,
  'current_page': 1,
  'results': <dynamic>[projectWorkListItem],
};
const projectWorkDetailProject = <String, dynamic>{
  'project_code': 'x',
  'project_name': 'x',
  'project_type': 'x',
  'company': 'x',
};
const projectWorkDetail = <String, dynamic>{
  'project_work_id': 'x',
  'project_work_name': 'x',
  'project': projectWorkDetailProject,
  'project_work_status': 'x',
  'status_display': 'x',
  'sub_works': <dynamic>[],
  'created_at': '2026-03-01T09:00:00Z',
};
const projectWorkHistoryByIdData = <String, dynamic>{
  'project_work_id': 'x',
  'project_name': 'x',
  'project_code': 'x',
  'project_work_name': 'x',
  'project_work_status': 'x',
};
const requisitionUnitModel = <String, dynamic>{
  'id': 'x',
  'name': 'x',
  'symbol': 'x',
};
const requisitionInfoUtils = <String, dynamic>{
  'requisition_status': <String, dynamic>{},
  'requisition_priority': <String, dynamic>{},
};
const requisitionUtilsProjectWorkModel = <String, dynamic>{
  'project_work_id': 'x',
  'project_work_name': 'x',
};
const requisitionProjectModel = <String, dynamic>{
  'project_code': 'x',
  'project_name': 'x',
};
const requisitionUtilsEmployeeModel = <String, dynamic>{
  'employee_id': 'x',
  'employee_full_name': 'x',
  'company_name': 'x',
};
const requisitionCostCenterModel = <String, dynamic>{
  'id': 'x',
  'cost_center_name': 'x',
};
const requisitionWarehouseModel = <String, dynamic>{
  'id': 'x',
  'code': 'x',
  'name': 'x',
};
const requisitionHistoryByIdData = <String, dynamic>{};
const requisitionLineHistoryByIdData = <String, dynamic>{
  'line_item_id': 'x',
  'item_name': 'x',
  'line_no': 1,
  'requisition_no': 'x',
};
const requisitionListItemModel = <String, dynamic>{
  'id': 'x',
  'requisition_no': 'x',
  'description': 'x',
  'project': 'x',
  'project_code': 'x',
  'project_name': 'x',
  'from_store': 'x',
  'from_store_name': 'x',
  'to_store': 'x',
  'to_store_name': 'x',
  'priority': 'x',
  'priority_display': 'x',
  'requisition_status': 'x',
  'status_display': 'x',
  'requested_by': 'x',
  'requested_by_name': 'x',
  'created_by': 'x',
  'created_by_name': 'x',
  'created_at': '2026-03-01T09:00:00Z',
  'total_amount': '100.00',
  'raised_for_purchase_order': false,
  'can_raise_for_po': canRaiseForPoModel,
  'line_item_count': 1,
};
const canRaiseForPoModel = <String, dynamic>{'can': false};
const statusPriorityBreakdownModel = <String, dynamic>{
  'key': 'x',
  'label': 'x',
  'count': 1,
  'total_amount': 1.0,
};
const poStatsModel = <String, dynamic>{
  'raised_for_po': poStatModel,
  'not_raised_for_po': poStatModel,
};
const poStatModel = <String, dynamic>{'count': 1, 'total_amount': 1.0};
const projectBreakdownModel = <String, dynamic>{
  'project_code': 'x',
  'project_name': 'x',
  'count': 1,
  'total_amount': 1.0,
};
const overdueStatsModel = <String, dynamic>{
  'count': 1,
  'total_amount': 1.0,
  'project_breakdown': <dynamic>[],
};
const requisitionStatisticsModel = <String, dynamic>{
  'total_count': 1,
  'total_amount': 1.0,
  'status_breakdown': <String, dynamic>{},
  'priority_breakdown': <String, dynamic>{},
  'po_stats': poStatsModel,
  'project_breakdown': <dynamic>[],
  'overdue_stats': overdueStatsModel,
};
const listPaginationModel = <String, dynamic>{
  'current_page': 1,
  'total_pages': 1,
  'page_size': 1,
  'total_count': 1,
  'has_next': false,
  'has_previous': false,
};
const requisitionListResponseModel = <String, dynamic>{
  'pagination': listPaginationModel,
  'results': <dynamic>[],
  'statistics': requisitionStatisticsModel,
};
const requisitionLinesByRequisitionResponse = <String, dynamic>{
  'requisition_id': 'x',
  'requisition_no': 'x',
  'line_items': <dynamic>[],
  'total_items': 1,
  'total_amount': 1.0,
};
const requisitionDetailModel = <String, dynamic>{
  'id': 'x',
  'company_id': 'x',
  'requisition_no': 'x',
  'project': 'x',
  'project_code': 'x',
  'project_name': 'x',
  'from_store': 'x',
  'from_store_code': 'x',
  'from_store_name': 'x',
  'from_store_type': 'x',
  'to_store': 'x',
  'to_store_code': 'x',
  'to_store_name': 'x',
  'to_store_type': 'x',
  'priority': 'x',
  'priority_display': 'x',
  'requested_by': 'x',
  'requested_by_id': 'x',
  'requested_by_name': 'x',
  'created_by': 'x',
  'created_by_id': 'x',
  'created_by_name': 'x',
  'created_at': '2026-03-01T09:00:00Z',
  'requisition_status': 'x',
  'status_display': 'x',
  'raised_for_purchase_order': false,
  'total_amount': '100.00',
  'line_item_count': 1,
  'total_quantity': 1.0,
  'can_edit': false,
  'can_delete': false,
  'can_submit': false,
  'signatory_details': <String, dynamic>{},
  'can_raise_for_po': canRaiseForPoModel,
  'budget_summary': budgetSummaryModel,
};
const requisitionLineItemModel = <String, dynamic>{
  'id': 'x',
  'line_no': 1,
  'requisition': 'x',
  'requisition_no': 'x',
  'requisition_item': 'x',
  'item_name': 'x',
  'item_sku': 'x',
  'item_id': 'x',
  'uom_id': 'x',
  'item_category': 'x',
  'item_sub_category': 'x',
  'requisition_item_type': 'x',
  'item_type_display': 'x',
  'requisition_quantity': '100.00',
  'unit': 'x',
  'unit_name': 'x',
  'unit_symbol': 'x',
  'unit_price': 'x',
  'line_total': '100.00',
  'is_over_budget': false,
  'ordered_quantity': '100.00',
  'received_quantity': '100.00',
  'order_status': 'x',
  'order_status_display': 'x',
  'receive_status': 'x',
  'receive_status_display': 'x',
  'issue_status': 'x',
  'issue_status_display': 'x',
  'transfer_status': 'x',
  'transfer_status_display': 'x',
  'requisition_remarks': 'x',
  'specification': 'x',
  'created_at': '2026-03-01T09:00:00Z',
  'updated_at': '2026-03-01T09:00:00Z',
  'can_add_to_summary': false,
};
const requisitionLinesUtilsModel = <String, dynamic>{
  'header_type': <String, dynamic>{},
};
const raisedForPoResponse = <String, dynamic>{
  'id': 'x',
  'requisition_no': 'x',
  'requisition_no_display': 'x',
  'requisition_id': 'x',
  'requisition_info': requisitionInfoForPoRaiseResponse,
  'status': 'x',
  'status_display': 'x',
  'remarks': 'x',
  'line_items': <dynamic>[],
  'created_by': 'x',
  'created_by_name': 'x',
  'created_by_employee_id': 'x',
  'created_at': '2026-03-01T09:00:00Z',
  'last_updated_by': '2026-03-01',
  'last_updated_by_name': '2026-03-01',
  'last_updated_at': '2026-03-01T09:00:00Z',
  'can_edit': false,
  'can_delete': false,
  'can_raise_for_rfq': false,
};
const requisitionInfoForPoRaiseResponse = <String, dynamic>{
  'id': 'x',
  'requisition_no': 'x',
  'project': 'x',
  'project_code': 'x',
  'project_name': 'x',
  'requisition_status': 'x',
  'status_display': 'x',
  'total_amount': 1.0,
  'required_by_date': '2026-01-01',
  'raised_for_purchase_order': false,
  'requested_by': 'x',
  'requested_by_name': 'x',
};
const requisitionLineItemForPoRaiseResponse = <String, dynamic>{
  'id': 'x',
  'line_no': 1,
  'requisition_item': 'x',
  'item_name': 'x',
  'item_sku': 'x',
  'requisition_item_type': 'x',
  'item_type_display': 'x',
  'requisition_quantity': '100.00',
  'unit': 'x',
  'unit_name': 'x',
  'unit_symbol': 'x',
  'unit_price': 'x',
  'line_total': '100.00',
  'ordered_quantity': '100.00',
  'received_quantity': '100.00',
  'order_status': 'x',
  'order_status_display': 'x',
  'receive_status': 'x',
  'receive_status_display': 'x',
  'requisition_remarks': 'x',
  'specification': 'x',
};
const budgetSummaryModel = <String, dynamic>{
  'requisition_id': 'x',
  'requisition_no': 'x',
  'total_line_items': 1,
  'items_with_budget': 1,
  'items_without_budget': 1,
  'over_budget_items_count': 1,
  'total_requested_value': 1.0,
  'total_budget_value': 1.0,
  'has_budget_warnings': false,
  'over_budget_items': <dynamic>[],
  'items_without_budget_list': <dynamic>[],
};
const overBudgetItemModel = <String, dynamic>{
  'line_no': 1,
  'item_id': 'x',
  'item_name': 'x',
  'requested_quantity': 1.0,
  'unit': 'x',
  'line_total': 1.0,
  'can_add_to_summary': false,
  'warning': 'x',
};
const auditHistoryResponse = <String, dynamic>{};
const historyDate = <String, dynamic>{};
const auditHistoryEntry = <String, dynamic>{};
const auditHistoryByIdEntry = <String, dynamic>{};
const auditHistoryChange = <String, dynamic>{};
const auditHistoryMonthOption = <String, dynamic>{
  'month': 1,
  'month_name': 'x',
};
const auditHistoryLevelResponse = <String, dynamic>{};
const auditHistoryByIdResponse = <String, dynamic>{'history': <dynamic>[]};
