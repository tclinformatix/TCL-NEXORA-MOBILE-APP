import '../../models/procurementManagement/procurement_accounting_config_models.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../common/erp_api_repository.dart';

export '../common/erp_api_repository.dart';

/// The accounts and journals procurement posts to, one record per company.
class ProcurementAccountingConfigRepository extends ErpApiRepository {
  ProcurementAccountingConfigRepository({
    required super.apiService,
    super.backend,
  });

  /// The company's configuration, or null when it has none. The server says
  /// so with a 400 (it raises a validation error before the 404 it also
  /// has), and the web takes both as "not set up yet".
  Future<AccountingConfigRecord?> fetchConfig(String companyId) async {
    try {
      return AccountingConfigRecord.fromJson(
        await getJson(ApiEndpoints.procurementConfigGet, {
          'company_id': companyId,
        }),
      );
    } on ApiException catch (e) {
      if (e.statusCode == 400 || e.statusCode == 404) return null;
      rethrow;
    }
  }

  /// Creates the configuration, or changes it when the company has one: the
  /// server decides, and answers with the record.
  Future<AccountingConfigRecord> save({
    required String companyId,
    required AccountingConfigDraft draft,
  }) async => AccountingConfigRecord.fromJson(
    await postJson(ApiEndpoints.procurementConfigSet, draft.toBody(companyId)),
  );
}
