import '../../integration_test/flows/app_flows.dart';
import '../../integration_test/flows/leave_flow.dart';
import '../../integration_test/flows/payroll_flow.dart';
import '../../integration_test/flows/raised_requisition_flow.dart';
import '../../integration_test/flows/rfq_flow.dart';
import '../../integration_test/flows/supplier_quotation_flow.dart';
import '../../integration_test/flows/comparative_statement_flow.dart';
import '../../integration_test/flows/purchase_order_flow.dart';
import '../../integration_test/flows/procurement_accounting_config_flow.dart';
import '../../integration_test/flows/procurement_reports_flow.dart';
import '../../integration_test/flows/terms_and_conditions_flow.dart';
import '../../integration_test/flows/vendor_adjustment_flow.dart';
import '../../integration_test/flows/vendor_bill_flow.dart';
import '../../integration_test/flows/item_category_flow.dart';
import '../../integration_test/flows/item_flow.dart';
import '../../integration_test/flows/item_sub_category_flow.dart';
import '../../integration_test/flows/uom_conversion_flow.dart';
import '../../integration_test/flows/unit_of_measurement_flow.dart';

/// The app's main journeys on the host; integration_test/ runs the same on a
/// device.
void main() {
  appFlows();
  leaveFlows();
  payrollFlows();
  raisedRequisitionFlows();
  rfqFlows();
  supplierQuotationFlows();
  comparativeStatementFlows();
  purchaseOrderFlows();
  procurementReportsFlows();
  termsAndConditionsFlows();
  procurementAccountingConfigFlows();
  vendorBillFlows();
  vendorAdjustmentFlows();
  unitOfMeasurementFlows();
  uomConversionFlows();
  itemCategoryFlows();
  itemSubCategoryFlows();
  itemFlows();
}
