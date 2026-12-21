import '../../models/assetManagement/asset_assignment_models.dart';
import '../../utils/api_endpoints.dart';
import '../common/erp_api_repository.dart';

export '../common/erp_api_repository.dart';

class AssetAssignmentRepository extends ErpApiRepository {
  AssetAssignmentRepository({required super.apiService, super.backend});

  /// [filters] are the API's own query parameters, such as `status`.
  Future<ErpPage<AssetAssignmentRow>> fetchAssignments({
    required String companyId,
    Map<String, String> filters = const {},
    String? search,
    int? page,
    int? pageSize,
    CancelToken? cancelToken,
  }) async => ErpPage.fromJson(
    await getJson(ApiEndpoints.assetAssignmentList, {
      'company_id': companyId,
      ...filters,
      'search': ?search,
      'page': ?page,
      'page_size': ?pageSize,
    }, cancelToken),
    AssetAssignmentRow.fromJson,
  );

  Future<AssetAssignmentRecord> fetchAssignment(String id) async =>
      AssetAssignmentRecord.fromJson(
        await getJson(ApiEndpoints.assetAssignmentDetails(id)),
      );

  /// Returns the new assignment's id.
  Future<String> createAssignment(Map<String, dynamic> data) async =>
      (await postJson(
        ApiEndpoints.assetAssignmentCreate,
        data,
      ))['pk']?.toString() ??
      '';

  Future<void> updateAssignment(String id, Map<String, dynamic> data) =>
      patchJson(ApiEndpoints.assetAssignmentUpdate(id), data);

  /// Ends the assignment today and frees the asset.
  Future<void> removeAssignment(String id) =>
      patchJson(ApiEndpoints.assetAssignmentRemove(id), const {});

  /// The company an asset belongs to, which an assignment does not say.
  Future<String?> fetchAssetCompany(String assetId) async {
    final company = (await getJson(
      ApiEndpoints.assetFetchById(assetId),
    ))['company']?.toString();
    return company == null || company.isEmpty ? null : company;
  }
}
