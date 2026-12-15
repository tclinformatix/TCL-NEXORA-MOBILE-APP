import 'package:dio/dio.dart' show CancelToken;
import '../../models/audit_history_models.dart';
import '../../models/messFooding/mess_fooding_common_models.dart';
import '../../models/messFooding/mess_fooding_entry_models.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/pagination_utils.dart';
import 'mess_fooding_repository_base.dart';

/// Collections (`mess-fooding-collection`, the backend's `debited`): what each
/// employee owes the mess for a day, withheld from their salary by payroll. The
/// bulk upload is the shared job-based one, `MessFoodingCollectionBulkRepository`.
class MessFoodingCollectionRepository extends MessFoodingRepositoryBase {
  MessFoodingCollectionRepository({required super.apiService, super.backend});

  /// `GET …/mess-fooding-debited-util/?company_id=X&employee=true` — the
  /// company's active employees, paged and searchable with `employee_search`.
  /// With [payPeriodId] those who left during that period are offered too (they
  /// still ate); without one the server uses every open period.
  /// [pageParams] is a previous page's `nextPageQueryParams`.
  Future<MessFoodingCollectionUtilsResponse> fetchEmployees({
    required int companyId,
    int? payPeriodId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    return MessFoodingCollectionUtilsResponse.fromJson(
      await getJson(
        ApiEndpoints.messFoodingCollectionUtils,
        queryParams: {
          'company_id': companyId,
          'employee': true,
          'pay_period_id': ?payPeriodId,
          if (search != null && search.isNotEmpty) 'employee_search': search,
          ...?pageParams,
        },
        failureMessage: 'Failed to fetch employees',
      ),
    );
  }

  /// `GET …/list/`. `company_id` is mandatory server-side; [headerId] narrows it
  /// to one header and the dates to a range inside its pay period. The answer
  /// also carries the header's totals, which the details page's summary reads.
  Future<MessFoodingCollectionListResponseModel> fetchCollections({
    required int companyId,
    required int headerId,
    String? startDate,
    String? endDate,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    return MessFoodingCollectionListResponseModel.fromJson(
      await getJson(
        ApiEndpoints.messFoodingCollectionFetch,
        queryParams: {
          'company_id': companyId,
          'mess_fooding_header_id': headerId,
          if (startDate != null && startDate.isNotEmpty)
            'start_date': startDate,
          if (endDate != null && endDate.isNotEmpty) 'end_date': endDate,
          if (search != null && search.isNotEmpty) 'search': search,
          if (page != null) 'page': page,
          'page_size': pageSize,
        },
        failureMessage: 'Failed to fetch collection records',
        cancelToken: cancelToken,
      ),
    );
  }

  /// `POST …/create/` with `mess_fooding_header`, `employee` (the employee's
  /// code), `date` (`yyyy-MM-dd`) and `amount`.
  Future<void> createCollection(Map<String, dynamic> data) async {
    await postJson(
      ApiEndpoints.messFoodingCollectionCreate,
      data: data,
      failureMessage: 'Failed to create collection record',
    );
  }

  /// `PATCH …/{pk}/update/` with `date` and `amount`.
  Future<void> updateCollection(int pk, Map<String, dynamic> data) async {
    await patchJson(
      ApiEndpoints.messFoodingCollectionUpdate(pk.toString()),
      data: data,
      failureMessage: 'Failed to update collection record',
    );
  }

  Future<void> deleteCollection(int pk) {
    return deleteRecord(
      ApiEndpoints.messFoodingCollectionDelete(pk.toString()),
      failureMessage: 'Failed to delete collection record',
    );
  }

  Future<AuditHistoryByIdResponse<MessFoodingHistoryByIdData>> fetchHistoryById(
    int pk,
  ) {
    return getHistory(
      ApiEndpoints.messFoodingCollectionHistoryById(pk.toString()),
      failureMessage: 'Failed to fetch collection record history',
    );
  }
}
