import '../../models/assetManagement/asset_request_models.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../common/erp_api_repository.dart';

export '../common/erp_api_repository.dart';

/// Whose requests a page shows.
enum AssetRequestScope {
  /// The signed-in employee's, which they write and submit.
  mine,

  /// Everyone's, where an approved one is given an asset.
  all;

  bool get isMine => this == mine;

  String get title => isMine ? 'My Asset Requests' : 'All Asset Requests';

  String get feature => isMine
      ? PermissionFeature.myAssetRequests
      : PermissionFeature.allAssetRequests;

  String get baseUrl => isMine
      ? ApiEndpoints.myAssetRequestBaseUrl
      : ApiEndpoints.allAssetRequestBaseUrl;

  String get utilsEndpoint => isMine
      ? ApiEndpoints.myAssetRequestUtils
      : ApiEndpoints.allAssetRequestUtils;
}

class AssetRequestRepository extends ErpApiRepository {
  AssetRequestRepository({required super.apiService, super.backend});

  /// [filters] are the API's own query parameters, such as `status`.
  Future<ErpPage<AssetRequestRow>> fetchRequests(
    AssetRequestScope scope, {
    required String companyId,
    Map<String, String> filters = const {},
    String? search,
    int? page,
    int? pageSize,
    CancelToken? cancelToken,
  }) async => ErpPage.fromJson(
    await getJson(ApiEndpoints.assetRequestList(scope.baseUrl), {
      'company_id': companyId,
      ...filters,
      'search': ?search,
      'page': ?page,
      'page_size': ?pageSize,
    }, cancelToken),
    AssetRequestRow.fromJson,
  );

  Future<AssetRequestRecord> fetchRequest(
    AssetRequestScope scope,
    String id,
  ) async => AssetRequestRecord.fromJson(
    await getJson(ApiEndpoints.assetRequestDetails(scope.baseUrl, id)),
  );

  /// Returns the new request's id.
  Future<String> createRequest(Map<String, dynamic> data) async =>
      (await postJson(
        ApiEndpoints.assetRequestCreate,
        data,
      ))['id']?.toString() ??
      '';

  Future<void> updateRequest(String id, Map<String, dynamic> data) =>
      patchJson(ApiEndpoints.assetRequestUpdate(id), data);

  Future<void> deleteRequest(String id) =>
      deleteAt(ApiEndpoints.assetRequestDelete(id));

  Future<void> submitRequest(String id) =>
      postJson(ApiEndpoints.assetRequestSubmit(id), const {});

  Future<void> resubmitRequest(String id) =>
      postJson(ApiEndpoints.assetRequestResubmit(id), const {});

  Future<void> assignAsset(String id, Map<String, dynamic> data) =>
      postJson(ApiEndpoints.assetRequestAssign(id), data);

  Future<void> removeAssignment(String assignmentId) => postJson(
    ApiEndpoints.assetRequestRemoveAssignment(assignmentId),
    const {},
  );
}
