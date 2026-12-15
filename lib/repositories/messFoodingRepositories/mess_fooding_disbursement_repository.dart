import 'package:dio/dio.dart' show CancelToken;
import '../../models/audit_history_models.dart';
import '../../models/messFooding/mess_fooding_common_models.dart';
import '../../models/messFooding/mess_fooding_entry_models.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/pagination_utils.dart';
import 'mess_fooding_repository_base.dart';

/// Disbursements (`mess-fooding-disbursement`, the backend's `credited`): the
/// money advanced to a mess on a date, under one header.
class MessFoodingDisbursementRepository extends MessFoodingRepositoryBase {
  MessFoodingDisbursementRepository({required super.apiService, super.backend});

  /// `GET …/list/`. `company_id` is mandatory server-side; [headerId] narrows it
  /// to one header and the dates to a range inside its pay period.
  Future<MessFoodingDisbursementListResponseModel> fetchDisbursements({
    required int companyId,
    required int headerId,
    String? startDate,
    String? endDate,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    return MessFoodingDisbursementListResponseModel.fromJson(
      await getJson(
        ApiEndpoints.messFoodingDisbursementFetch,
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
        failureMessage: 'Failed to fetch disbursements',
        cancelToken: cancelToken,
      ),
    );
  }

  /// `POST …/create/` with `mess_fooding_header`, `date` (`yyyy-MM-dd`) and
  /// `amount`. One disbursement per header and date.
  Future<MessFoodingDisbursementModel> createDisbursement(
    Map<String, dynamic> data,
  ) async {
    return MessFoodingDisbursementModel.fromJson(
      await postJson(
        ApiEndpoints.messFoodingDisbursementCreate,
        data: data,
        failureMessage: 'Failed to create disbursement',
      ),
    );
  }

  /// `PATCH …/{pk}/update/` with `date` and `amount`.
  Future<MessFoodingDisbursementModel> updateDisbursement(
    int pk,
    Map<String, dynamic> data,
  ) async {
    return MessFoodingDisbursementModel.fromJson(
      await patchJson(
        ApiEndpoints.messFoodingDisbursementUpdate(pk.toString()),
        data: data,
        failureMessage: 'Failed to update disbursement',
      ),
    );
  }

  Future<void> deleteDisbursement(int pk) {
    return deleteRecord(
      ApiEndpoints.messFoodingDisbursementDelete(pk.toString()),
      failureMessage: 'Failed to delete disbursement',
    );
  }

  Future<AuditHistoryByIdResponse<MessFoodingHistoryByIdData>> fetchHistoryById(
    int pk,
  ) {
    return getHistory(
      ApiEndpoints.messFoodingDisbursementHistoryById(pk.toString()),
      failureMessage: 'Failed to fetch disbursement history',
    );
  }
}
