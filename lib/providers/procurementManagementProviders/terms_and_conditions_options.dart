import '../../models/common/erp_json.dart';
import '../../models/common/erp_utils_models.dart';
import '../../repositories/procurementManagementRepositories/terms_and_conditions_repository.dart';
import '../../utils/api_endpoints.dart';
import '../common/erp_pickers.dart';

/// What the terms and conditions form chooses from.
class TermsOptions extends ErpOptionSource {
  TermsOptions(TermsAndConditionsRepository repository, {super.companyId})
    : super(repository, ApiEndpoints.termsUtils);

  /// The company's suppliers a template can be meant for.
  late final suppliers = picker<ErpOption>(
    'suppliers',
    (json) => ErpOption(
      id: erpText(json['id']),
      label: erpText(json['supplier_name']),
    ),
  );
}
