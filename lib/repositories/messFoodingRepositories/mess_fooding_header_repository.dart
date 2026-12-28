import 'package:dio/dio.dart' show CancelToken;
import 'package:file_saver/file_saver.dart';

import '../../models/audit_history_models.dart';
import '../../models/messFooding/mess_fooding_common_models.dart';
import '../../models/messFooding/mess_fooding_header_models.dart';
import '../../services/download_manager.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/pagination_utils.dart';
import 'mess_fooding_repository_base.dart';

/// Mess Fooding Management (`mess-fooding-management`): a header is one mess
/// fooding (company + location) for one pay period, and the thing disbursements
/// and collections hang off.
class MessFoodingHeaderRepository extends MessFoodingDownloadingRepositoryBase {
  MessFoodingHeaderRepository({
    required super.apiService,
    required super.downloadManager,
    super.backend,
  });

  /// `GET …/mess-fooding-header-util/?static=true` — the companies and the
  /// status choices (`{DRAFT: "Draft", …}`).
  Future<MessFoodingHeaderUtilsResponse> fetchStaticUtils() async {
    return MessFoodingHeaderUtilsResponse.fromJson(
      await getJson(
        ApiEndpoints.messFoodingHeaderUtils,
        queryParams: {'static': true},
        failureMessage: 'Failed to fetch mess fooding management filters',
      ),
    );
  }

  /// `GET …/mess-fooding-header-util/?company_id=X&mess_fooding=true&pay_period=true`.
  /// Both lists can be asked for in one call; each is searched with its own
  /// param. [pageParams] is a previous page's `nextPageQueryParams`.
  Future<MessFoodingHeaderUtilsResponse> fetchScopedOptions({
    required int companyId,
    bool messFooding = false,
    bool payPeriods = false,
    String? messFoodingSearch,
    String? payPeriodSearch,
    Map<String, dynamic>? pageParams,
  }) async {
    return MessFoodingHeaderUtilsResponse.fromJson(
      await getJson(
        ApiEndpoints.messFoodingHeaderUtils,
        queryParams: {
          'company_id': companyId,
          if (messFooding) 'mess_fooding': true,
          if (payPeriods) 'pay_period': true,
          if (messFoodingSearch != null && messFoodingSearch.isNotEmpty)
            'mess_fooding_search': messFoodingSearch,
          if (payPeriodSearch != null && payPeriodSearch.isNotEmpty)
            'pay_period_search': payPeriodSearch,
          ...?pageParams,
        },
        failureMessage: 'Failed to fetch mess fooding options',
      ),
    );
  }

  /// `GET …/mess-fooding-header/list/`. `company_id` is mandatory server-side;
  /// [status] is the raw value (`DRAFT`), [search] matches the company,
  /// location and pay period names.
  Future<MessFoodingHeaderListResponseModel> fetchHeaders({
    required int companyId,
    int? messFoodingId,
    int? payPeriodId,
    String? status,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    return MessFoodingHeaderListResponseModel.fromJson(
      await getJson(
        ApiEndpoints.messFoodingHeaderFetch,
        queryParams: {
          'company_id': companyId,
          'mess_fooding_id': ?messFoodingId,
          'pay_period_id': ?payPeriodId,
          if (status != null && status.isNotEmpty) 'status': status,
          if (search != null && search.isNotEmpty) 'search': search,
          'page': ?page,
          'page_size': pageSize,
        },
        failureMessage: 'Failed to fetch mess fooding headers',
        cancelToken: cancelToken,
      ),
    );
  }

  Future<MessFoodingHeaderDetailModel> fetchDetails(int pk) async {
    return MessFoodingHeaderDetailModel.fromJson(
      await getJson(
        ApiEndpoints.messFoodingHeaderDetails(pk.toString()),
        failureMessage: 'Failed to fetch mess fooding header',
      ),
    );
  }

  /// `POST …/create/` with `mess_fooding` and `pay_period`.
  Future<MessFoodingHeaderDetailModel> createHeader(
    Map<String, dynamic> data,
  ) async {
    return MessFoodingHeaderDetailModel.fromJson(
      await postJson(
        ApiEndpoints.messFoodingHeaderCreate,
        data: data,
        failureMessage: 'Failed to create mess fooding header',
      ),
    );
  }

  /// `PATCH …/{pk}/update/`. Only a draft header can be edited.
  Future<MessFoodingHeaderDetailModel> updateHeader(
    int pk,
    Map<String, dynamic> data,
  ) async {
    return MessFoodingHeaderDetailModel.fromJson(
      await patchJson(
        ApiEndpoints.messFoodingHeaderUpdate(pk.toString()),
        data: data,
        failureMessage: 'Failed to update mess fooding header',
      ),
    );
  }

  /// Only a draft header can be deleted.
  Future<void> deleteHeader(int pk) {
    return deleteRecord(
      ApiEndpoints.messFoodingHeaderDelete(pk.toString()),
      failureMessage: 'Failed to delete mess fooding header',
    );
  }

  /// `POST …/{pk}/submit/` — DRAFT → SUBMITTED (needs at least one collection).
  Future<MessFoodingHeaderDetailModel> submitHeader(int pk) async {
    return MessFoodingHeaderDetailModel.fromJson(
      await postJson(
        ApiEndpoints.messFoodingHeaderSubmit(pk.toString()),
        failureMessage: 'Failed to submit mess fooding header',
      ),
    );
  }

  /// `POST …/{pk}/finalize/` — SUBMITTED → FINALIZED.
  Future<MessFoodingHeaderDetailModel> finalizeHeader(int pk) async {
    return MessFoodingHeaderDetailModel.fromJson(
      await postJson(
        ApiEndpoints.messFoodingHeaderFinalize(pk.toString()),
        failureMessage: 'Failed to finalize mess fooding header',
      ),
    );
  }

  /// `POST …/bulk-submit/` or `…/bulk-finalize/` with `{company_id, ids}` (at
  /// most 500). Each header is moved in its own transaction and reported, so a
  /// 200 can still hold failures — they are in the result, not thrown.
  Future<MessFoodingBulkActionResult> bulkAction({
    required MessFoodingBulkAction action,
    required int companyId,
    required List<int> ids,
  }) async {
    final endpoint = switch (action) {
      MessFoodingBulkAction.submit => ApiEndpoints.messFoodingHeaderBulkSubmit,
      MessFoodingBulkAction.finalize =>
        ApiEndpoints.messFoodingHeaderBulkFinalize,
    };
    return MessFoodingBulkActionResult.fromJson(
      await postJson(
        endpoint,
        data: {'company_id': companyId, 'ids': ids},
        failureMessage: 'Failed to ${action.verb} the selected headers',
      ),
    );
  }

  /// `GET …/export-pdf/?pay_period_id=…&mess_fooding_header_id=…` — the header's
  /// adjustment sheet. `pay_period_id` is mandatory; without a header id the
  /// whole pay period (every location the user can reach) is exported.
  Future<DownloadResult> exportPdf({
    required int payPeriodId,
    required int headerId,
  }) {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    return download(
      endpoint: ApiEndpoints.messFoodingHeaderExportPdf,
      queryParams: {
        'pay_period_id': payPeriodId.toString(),
        'mess_fooding_header_id': headerId.toString(),
      },
      fileName: 'mess_fooding_adjustment_$timestamp.pdf',
      mimeType: MimeType.pdf,
      failureMessage: 'Failed to export the mess fooding header',
    );
  }

  /// `GET …/export-summary-pdf/` — a pay period's disbursement summary, then
  /// each location's own report. [headerIds] picks the locations (at most 500);
  /// null takes every header of the period the user can see.
  Future<DownloadResult> exportSummaryPdf({
    required int companyId,
    required int payPeriodId,
    List<int>? headerIds,
  }) {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    return download(
      endpoint: ApiEndpoints.messFoodingHeaderExportSummaryPdf,
      queryParams: {
        'company_id': companyId.toString(),
        'pay_period_id': payPeriodId.toString(),
        if (headerIds != null) 'mess_fooding_header_ids': headerIds.join(','),
      },
      fileName: 'mess_fooding_summary_$timestamp.pdf',
      mimeType: MimeType.pdf,
      failureMessage: 'Failed to export summary PDF.',
    );
  }

  Future<AuditHistoryByIdResponse<MessFoodingHistoryByIdData>> fetchHistoryById(
    int pk,
  ) {
    return getHistory(
      ApiEndpoints.messFoodingHeaderHistoryById(pk.toString()),
      failureMessage: 'Failed to fetch mess fooding header history',
    );
  }
}
