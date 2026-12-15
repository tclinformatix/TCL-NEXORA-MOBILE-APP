import 'package:dio/dio.dart' show CancelToken;
import '../../models/leaveManagement/my_encashment_request_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';
import 'encashment_request_repository_base.dart';

/// HTTP client for the self-service My Encashment Requests endpoints
/// (`/api/service_leave_management/leave-encashment-requests/`, HRM backend).
///
/// Loading a request and the update / cancel / submit actions come from
/// [EncashmentRequestRepositoryBase]; this class adds the list, the create and
/// the utils lookups, which are specific to the signed-in employee.
class MyEncashmentRequestRepository extends EncashmentRequestRepositoryBase {
  MyEncashmentRequestRepository({
    required ApiService apiService,
    BackendSource backend = BackendSource.hrm,
  }) : super(
         apiService: apiService,
         endpoints: EncashmentEndpoints.self,
         backend: backend,
       );

  /// `utils/?static=true` — the status choices for the list filter.
  Future<MyEncashmentUtilsResponse> fetchStaticUtils() async {
    return MyEncashmentUtilsResponse.fromJson(
      await fetchUtilsJson(
        params: const {'static': true},
        failureMessage: 'Failed to fetch encashment filters',
      ),
    );
  }

  /// `utils/?encashable=true` — the encashment summary for [year] (the backend
  /// default, the current year, when null). [encashmentId] is passed while
  /// editing so the request being edited isn't counted against itself.
  Future<MyEncashableModel> fetchEncashable({
    int? year,
    int? encashmentId,
  }) async {
    final result = MyEncashmentUtilsResponse.fromJson(
      await fetchUtilsJson(
        params: {
          'encashable': true,
          if (year != null) 'year': year,
          if (encashmentId != null) 'encashment_id': encashmentId,
        },
        failureMessage: 'Failed to fetch encashment summary',
      ),
    );
    final encashable = result.encashable;
    if (encashable == null) {
      throw ApiException(message: 'Encashment summary is not available');
    }
    return encashable;
  }

  Future<MyEncashmentListResponse> fetchRequests({
    String? status,
    int? year,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    final response = await apiService.get(
      endpoints.fetch,
      queryParams: {
        if (status != null && status.isNotEmpty) 'status': status,
        if (year != null) 'year': year,
        if (page != null) 'page': page,
        'page_size': pageSize,
      },
      requiresAuth: true,
      backend: backend,
      cancelToken: cancelToken,
    );
    final decoded = apiService.safeDecode(response.data);

    if (isSuccessful(response.statusCode)) {
      return MyEncashmentListResponse.fromJson(asMap(decoded));
    }
    throw error(
      response.statusCode,
      decoded,
      'Failed to fetch your encashment requests',
    );
  }

  Future<MyEncashmentDetailModel> createRequest({
    required int numberOfDays,
    required String employeeComments,
  }) async {
    final response = await apiService.post(
      endpoints.create,
      data: {
        'number_of_days_requested': numberOfDays,
        'employee_comments': employeeComments,
      },
      requiresAuth: true,
      backend: backend,
    );
    final decoded = apiService.safeDecode(response.data);

    if (isSuccessful(response.statusCode)) {
      return MyEncashmentDetailModel.fromJson(asMap(decoded));
    }
    throw error(
      response.statusCode,
      decoded,
      'Failed to create encashment request',
    );
  }
}
