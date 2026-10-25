import 'package:dio/dio.dart';
import 'package:file_saver/file_saver.dart';

import '../../models/audit_history_models.dart';
import '../../models/messFooding/mess_fooding_common_models.dart';
import '../../models/messFooding/mess_fooding_entry_models.dart';
import '../../services/download_manager.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';
import 'mess_fooding_repository_base.dart';

/// Collections (`mess-fooding-collection`, the backend's `debited`): what each
/// employee owes the mess for a day, withheld from their salary by payroll.
class MessFoodingCollectionRepository
    extends MessFoodingDownloadingRepositoryBase {
  MessFoodingCollectionRepository({
    required super.apiService,
    required super.downloadManager,
    super.backend,
  });

  /// `GET …/mess-fooding-debited-util/?company_id=X&employee=true` — the
  /// company's active employees, paged and searchable with `employee_search`.
  /// [pageParams] is a previous page's `nextPageQueryParams`.
  Future<MessFoodingCollectionUtilsResponse> fetchEmployees({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    return MessFoodingCollectionUtilsResponse.fromJson(
      await getJson(
        ApiEndpoints.messFoodingCollectionUtils,
        queryParams: {
          'company_id': companyId,
          'employee': true,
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

  /// `GET …/bulk-download-template/` — a workbook for this header, pre-filled
  /// with its existing records.
  Future<DownloadResult> downloadTemplate({
    required int companyId,
    required int payPeriodId,
    required int headerId,
  }) {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    return download(
      endpoint: ApiEndpoints.messFoodingCollectionBulkTemplate,
      queryParams: {
        'company_id': companyId.toString(),
        'pay_period_id': payPeriodId.toString(),
        'mess_fooding_header_id': headerId.toString(),
      },
      fileName: 'mess_fooding_collection_template_$timestamp.xlsx',
      mimeType: MimeType.microsoftExcel,
      failureMessage: 'Failed to download the template',
    );
  }

  /// `POST …/bulk-upload/` (multipart). All-or-nothing: a bad row refuses the
  /// whole file, and the refusal lists the rows (see
  /// [parseMessFoodingBulkRowErrors]). An existing employee + date has its
  /// amount updated instead of being duplicated.
  Future<MessFoodingBulkUploadResult> bulkUpload({
    required int companyId,
    required int payPeriodId,
    required int headerId,
    required MultipartFile file,
  }) async {
    final url = apiService.absoluteUrl(
      backend: backend,
      endpoint: ApiEndpoints.messFoodingCollectionBulkUpload,
    );
    final form = FormData.fromMap({
      'company_id': companyId.toString(),
      'pay_period_id': payPeriodId.toString(),
      'mess_fooding_header_id': headerId.toString(),
      'file': file,
    });

    final response = await apiService.dio.post<dynamic>(
      url,
      data: form,
      options: Options(
        contentType: 'multipart/form-data',
        extra: const {'requiresAuth': true},
      ),
    );
    final decoded = apiService.safeDecode(response.data);
    final status = response.statusCode;
    if (status != null && status >= 200 && status < 300) {
      return MessFoodingBulkUploadResult.fromJson(
        decoded is Map<String, dynamic> ? decoded : const {},
      );
    }
    throw ApiException(
      statusCode: status,
      message: apiService.extractMessage(decoded) ?? 'Bulk upload failed',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }
}
