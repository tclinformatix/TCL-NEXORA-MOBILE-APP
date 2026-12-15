import 'package:dio/dio.dart' show CancelToken;
import '../../models/audit_history_models.dart';
import '../../models/messFooding/mess_fooding_common_models.dart';
import '../../models/messFooding/mess_fooding_config_models.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/pagination_utils.dart';
import 'mess_fooding_repository_base.dart';

/// Mess Fooding Config (`mess-fooding-config`): the company + location pairs a
/// mess is set up for.
class MessFoodingConfigRepository extends MessFoodingRepositoryBase {
  MessFoodingConfigRepository({required super.apiService, super.backend});

  /// `GET …/util/?static=true` — the companies the user may use.
  Future<MessFoodingConfigUtilsResponse> fetchCompanies() async {
    return MessFoodingConfigUtilsResponse.fromJson(
      await getJson(
        ApiEndpoints.messFoodingConfigUtils,
        queryParams: {'static': true},
        failureMessage: 'Failed to fetch mess fooding filters',
      ),
    );
  }

  /// `GET …/util/?company_id=X&location=true` — the company's locations, paged
  /// and searchable with `location_search`. [pageParams] is a previous page's
  /// `nextPageQueryParams`, passed through verbatim.
  Future<MessFoodingConfigUtilsResponse> fetchLocations({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    return MessFoodingConfigUtilsResponse.fromJson(
      await getJson(
        ApiEndpoints.messFoodingConfigUtils,
        queryParams: {
          'company_id': companyId,
          'location': true,
          if (search != null && search.isNotEmpty) 'location_search': search,
          ...?pageParams,
        },
        failureMessage: 'Failed to fetch locations',
      ),
    );
  }

  /// `GET …/list/`. `company_id` is mandatory server-side; [search] matches the
  /// location name.
  Future<MessFoodingConfigListResponseModel> fetchConfigs({
    required int companyId,
    int? locationId,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    return MessFoodingConfigListResponseModel.fromJson(
      await getJson(
        ApiEndpoints.messFoodingConfigFetch,
        queryParams: {
          'company_id': companyId,
          if (locationId != null) 'location_id': locationId,
          if (search != null && search.isNotEmpty) 'search': search,
          if (page != null) 'page': page,
          'page_size': pageSize,
        },
        failureMessage: 'Failed to fetch mess fooding configs',
        cancelToken: cancelToken,
      ),
    );
  }

  /// `POST …/create/` with `company` and `location`. The backend refuses a
  /// location outside the company and a second config for the same pair.
  ///
  /// There is no update call on purpose: the web's edit form locks both fields,
  /// so it can never change anything (see the case study in the feature guide).
  Future<MessFoodingConfigDetailModel> createConfig(
    Map<String, dynamic> data,
  ) async {
    return MessFoodingConfigDetailModel.fromJson(
      await postJson(
        ApiEndpoints.messFoodingConfigCreate,
        data: data,
        failureMessage: 'Failed to create mess fooding config',
      ),
    );
  }

  /// Fails while a header (or anything else) still points at the config.
  Future<void> deleteConfig(int pk) {
    return deleteRecord(
      ApiEndpoints.messFoodingConfigDelete(pk.toString()),
      failureMessage: 'Failed to delete mess fooding config',
    );
  }

  Future<AuditHistoryByIdResponse<MessFoodingHistoryByIdData>> fetchHistoryById(
    int pk,
  ) {
    return getHistory(
      ApiEndpoints.messFoodingConfigHistoryById(pk.toString()),
      failureMessage: 'Failed to fetch mess fooding config history',
    );
  }
}
