import '../../models/common/erp_json.dart';
import '../../models/common/erp_utils_models.dart';
import '../../repositories/procurementManagementRepositories/supplier_quotation_repository.dart';
import '../../utils/api_endpoints.dart';
import '../common/erp_pickers.dart';

/// What the quotation filters choose from.
class SupplierQuotationOptions extends ErpOptionSource {
  SupplierQuotationOptions(SupplierQuotationRepository repository)
    : super(repository, ApiEndpoints.supplierQuotationUtils);

  late final suppliers = picker<ErpOption>(
    'suppliers',
    (json) => ErpOption(
      id: erpText(json['id']),
      label: erpText(json['supplier_name']),
    ),
  );

  /// The server lists only the draft and published ones.
  late final rfqs = picker<ErpOption>(
    'rfqs',
    (json) =>
        ErpOption(id: erpText(json['id']), label: erpText(json['rfq_no'])),
  );
}
