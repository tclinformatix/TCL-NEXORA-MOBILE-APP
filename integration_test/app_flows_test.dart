import 'package:integration_test/integration_test.dart';

import 'flows/app_flows.dart';
import 'flows/leave_flow.dart';
import 'flows/payroll_flow.dart';
import 'flows/raised_requisition_flow.dart';
import 'flows/rfq_flow.dart';
import 'flows/supplier_quotation_flow.dart';
import 'flows/comparative_statement_flow.dart';
import 'flows/purchase_order_flow.dart';
import 'flows/procurement_accounting_config_flow.dart';
import 'flows/procurement_reports_flow.dart';
import 'flows/terms_and_conditions_flow.dart';
import 'flows/vendor_adjustment_flow.dart';
import 'flows/vendor_bill_flow.dart';
import 'flows/item_category_flow.dart';
import 'flows/item_flow.dart';
import 'flows/item_sub_category_flow.dart';
import 'flows/uom_conversion_flow.dart';
import 'flows/unit_of_measurement_flow.dart';

/// The app's main journeys on a device or emulator, against the fake server:
///
///   `flutter test integration_test -d <device>`
///
/// test/flows/app_flows_test.dart runs the same flows on the host.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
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
  vendorBillFlows();
  vendorAdjustmentFlows();
  unitOfMeasurementFlows();
  uomConversionFlows();
  itemCategoryFlows();
  itemSubCategoryFlows();
  itemFlows();
  procurementAccountingConfigFlows();
}
