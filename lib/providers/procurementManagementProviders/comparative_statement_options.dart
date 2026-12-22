import '../../models/common/erp_json.dart';
import '../../models/common/erp_utils_models.dart';
import '../../models/procurementManagement/comparative_statement_models.dart';
import '../../repositories/procurementManagementRepositories/comparative_statement_repository.dart';
import '../../utils/api_endpoints.dart';
import '../common/erp_pickers.dart';

/// What the statement filters and the new-statement form choose from.
class ComparativeStatementOptions extends ErpOptionSource {
  ComparativeStatementOptions(
    ComparativeStatementRepository repository, {
    super.companyId,
  }) : super(repository, ApiEndpoints.comparisonUtils);

  /// The server lists the published RFQs, the ones a statement can be made for.
  late final rfqs = picker<ErpOption>(
    'request_for_quotations',
    (json) =>
        ErpOption(id: erpText(json['id']), label: erpText(json['rfq_no'])),
  );

  /// The RFQ whose quotations [quotations] lists.
  String? rfqId;

  /// The submitted quotations of [rfqId]; nothing is asked until one is set.
  late final quotations = picker<ComparableQuotation>(
    'supplier_quotations',
    ComparableQuotation.fromJson,
    params: () => rfqId == null ? null : {'rfq_id': rfqId},
  );
}
