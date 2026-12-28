import '../../models/common/erp_json.dart';
import '../../models/common/erp_utils_models.dart';
import '../../models/procurementManagement/rfq_models.dart';
import '../../repositories/procurementManagementRepositories/rfq_repository.dart';
import '../../utils/api_endpoints.dart';
import '../common/erp_pickers.dart';

/// What the RFQ filters and forms choose from.
class RfqOptions extends ErpOptionSource {
  RfqOptions(RfqRepository repository, {super.companyId})
    : super(repository, ApiEndpoints.rfqUtils);

  late final suppliers = picker<RfqVendor>('suppliers', RfqVendor.fromJson);

  /// The raises the server lists here are those already on an RFQ or a purchase
  /// order. A pending raise gets its first RFQ from its own page.
  /// Temporary (see the guide): the server accepts a pending raise but does not
  /// list it.
  late final raisedRequisitions = picker<ErpOption>(
    'raised_requisitions_for_po',
    (json) {
      final number = erpText(json['raised_no']);
      final requisition = erpText(json['requisition_no']);
      return ErpOption(
        id: erpText(json['id']),
        label: requisition.isEmpty ? number : '$number · $requisition',
      );
    },
  );

  /// The purchase orders waiting for approval.
  late final purchaseOrders = picker<ErpOption>('purchase_orders', (json) {
    final id = erpText(json['id']);
    final number = erpText(json['po_no']);
    return ErpOption(id: id, label: number.isEmpty ? id : number);
  });

  /// Terms and conditions templates.
  late final terms = picker<ErpOption>('terms_and_conditions', (json) {
    final id = erpText(json['id']);
    final title = erpText(json['title'] ?? json['name']);
    return ErpOption(id: id, label: title.isEmpty ? id : title);
  });
}
