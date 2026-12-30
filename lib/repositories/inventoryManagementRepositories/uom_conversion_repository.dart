import '../../models/inventoryManagement/uom_conversion_models.dart';
import '../../utils/api_endpoints.dart';
import '../common/erp_api_repository.dart';

export '../common/erp_api_repository.dart';

/// The rules for turning a quantity in one unit of measurement into another.
class UomConversionRepository extends ErpApiRepository {
  UomConversionRepository({required super.apiService, super.backend});

  Future<ErpPage<UomConversion>> fetchConversions({
    required String companyId,
    String? fromId,
    String? toId,
    int? page,
    int? pageSize,
    CancelToken? cancelToken,
  }) async => ErpPage.fromJson(
    await getJson(ApiEndpoints.uomConversionList, {
      'company_id': companyId,
      'from_uom': ?fromId,
      'to_uom': ?toId,
      'page': ?page,
      'page_size': ?pageSize,
    }, cancelToken),
    UomConversion.fromJson,
  );

  Future<UomConversion> fetchConversion(String id) async =>
      UomConversion.fromJson(
        await getJson(ApiEndpoints.uomConversionDetails(id)),
      );

  /// The new rule, as the server saved it.
  Future<UomConversion> create({
    required String companyId,
    required String fromId,
    required String toId,
    required UomConversionDraft draft,
  }) async => UomConversion.fromJson(
    await postJson(
      ApiEndpoints.uomConversionCreate,
      draft.toCreateBody(companyId: companyId, fromId: fromId, toId: toId),
    ),
  );

  Future<void> update(String id, UomConversionDraft draft) =>
      patchJson(ApiEndpoints.uomConversionUpdate(id), draft.toBody());

  Future<void> deleteConversion(String id) =>
      deleteAt(ApiEndpoints.uomConversionDelete(id));
}
