import '../../models/procurementManagement/terms_and_conditions_models.dart';
import '../../utils/api_endpoints.dart';
import '../common/erp_api_repository.dart';

export '../common/erp_api_repository.dart';

/// The reusable terms and conditions a purchase order starts from.
class TermsAndConditionsRepository extends ErpApiRepository {
  TermsAndConditionsRepository({required super.apiService, super.backend});

  /// [filters] are the API's own query parameters: `is_active`.
  Future<ErpPage<TermsRow>> fetchTerms({
    required String companyId,
    Map<String, String> filters = const {},
    String? search,
    int? page,
    int? pageSize,
    CancelToken? cancelToken,
  }) async => ErpPage.fromJson(
    await getJson(ApiEndpoints.termsList, {
      'company_id': companyId,
      ...filters,
      'search': ?search,
      'page': ?page,
      'page_size': ?pageSize,
    }, cancelToken),
    TermsRow.fromJson,
  );

  Future<TermsRecord> fetchRecord(String id) async =>
      TermsRecord.fromJson(await getJson(ApiEndpoints.termsDetails(id)));

  /// The new template, as the server saved it.
  Future<TermsRecord> create({
    required String companyId,
    required TermsDraft draft,
  }) async => TermsRecord.fromJson(
    await postJson(ApiEndpoints.termsCreate, draft.toCreateBody(companyId)),
  );

  Future<void> update(String id, TermsDraft draft) =>
      patchJson(ApiEndpoints.termsUpdate(id), draft.toBody());

  /// A template a purchase order was made from cannot be deleted: the server
  /// refuses, and says so.
  Future<void> deleteTerms(String id) => deleteAt(ApiEndpoints.termsDelete(id));
}
