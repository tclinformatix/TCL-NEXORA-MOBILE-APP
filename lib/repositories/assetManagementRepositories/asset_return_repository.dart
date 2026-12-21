import '../../models/assetManagement/asset_return_models.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../common/erp_api_repository.dart';

export '../common/erp_api_repository.dart';

/// Whose return requests a page shows.
enum AssetReturnScope {
  /// The signed-in employee's, which they write.
  mine,

  /// Everyone's, which the signatories decide.
  all;

  bool get isMine => this == mine;

  String get title => isMine ? 'My Return Requests' : 'All Return Requests';

  String get feature => isMine
      ? PermissionFeature.myAssetReturnRequests
      : PermissionFeature.allAssetReturnRequests;

  String get baseUrl => isMine
      ? ApiEndpoints.myAssetReturnBaseUrl
      : ApiEndpoints.allAssetReturnBaseUrl;

  String get utilsEndpoint => isMine
      ? ApiEndpoints.myAssetReturnUtils
      : ApiEndpoints.allAssetReturnUtils;
}

class AssetReturnRepository extends ErpApiRepository {
  AssetReturnRepository({required super.apiService, super.backend});

  /// [filters] are the API's own query parameters, such as `status`.
  Future<ErpPage<AssetReturnRow>> fetchReturns(
    AssetReturnScope scope, {
    required String companyId,
    Map<String, String> filters = const {},
    String? search,
    int? page,
    int? pageSize,
    CancelToken? cancelToken,
  }) async => ErpPage.fromJson(
    await getJson(ApiEndpoints.assetReturnList(scope.baseUrl), {
      'company_id': companyId,
      ...filters,
      'search': ?search,
      'page': ?page,
      'page_size': ?pageSize,
    }, cancelToken),
    AssetReturnRow.fromJson,
  );

  Future<AssetReturnRecord> fetchReturn(
    AssetReturnScope scope,
    String id,
  ) async => AssetReturnRecord.fromJson(
    await getJson(ApiEndpoints.assetReturnDetails(scope.baseUrl, id)),
  );

  /// Returns the new return request's id.
  Future<String> createReturn(Map<String, dynamic> data) async =>
      (await postJson(
        ApiEndpoints.assetReturnCreate,
        data,
      ))['pk']?.toString() ??
      '';

  Future<void> updateReturn(String id, Map<String, dynamic> data) =>
      patchJson(ApiEndpoints.assetReturnUpdate(id), data);

  Future<void> deleteReturn(String id) =>
      deleteAt(ApiEndpoints.assetReturnDelete(id));
}
