import 'package:dio/dio.dart' show CancelToken;
import '../../models/audit_history_models.dart';
import '../../models/offboarding/offboarding_common_models.dart';
import '../../models/offboarding/offboarding_policy_models.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/pagination_utils.dart';
import 'offboarding_repository_base.dart';

/// The endpoint set of one notice-policy API family. Resignation Policy
/// (`company-resignation-policy-settings/`) and Termination Policy
/// (`company-termination-policy-settings/`) expose the same operations under
/// different base URLs.
class OffboardingPolicyEndpoints {
  final String utils;
  final String fetch;
  final String create;
  final String Function(String pk) detail;
  final String Function(String pk) update;
  final String Function(String pk) delete;
  final String Function(String pk) historyById;

  const OffboardingPolicyEndpoints({
    required this.utils,
    required this.fetch,
    required this.create,
    required this.detail,
    required this.update,
    required this.delete,
    required this.historyById,
  });

  static const resignation = OffboardingPolicyEndpoints(
    utils: ApiEndpoints.resignationPolicyUtils,
    fetch: ApiEndpoints.resignationPolicyFetch,
    create: ApiEndpoints.resignationPolicyCreate,
    detail: ApiEndpoints.resignationPolicyDetail,
    update: ApiEndpoints.resignationPolicyUpdate,
    delete: ApiEndpoints.resignationPolicyDelete,
    historyById: ApiEndpoints.resignationPolicyHistoryById,
  );

  static const termination = OffboardingPolicyEndpoints(
    utils: ApiEndpoints.terminationPolicyUtils,
    fetch: ApiEndpoints.terminationPolicyFetch,
    create: ApiEndpoints.terminationPolicyCreate,
    detail: ApiEndpoints.terminationPolicyDetail,
    update: ApiEndpoints.terminationPolicyUpdate,
    delete: ApiEndpoints.terminationPolicyDelete,
    historyById: ApiEndpoints.terminationPolicyHistoryById,
  );
}

/// The operations of both notice-policy repositories. A subclass only picks its
/// [OffboardingPolicyEndpoints]; the two are separate types so each can be
/// registered (and read) on its own.
abstract class OffboardingPolicyRepositoryBase
    extends OffboardingRepositoryBase {
  final OffboardingPolicyEndpoints endpoints;

  OffboardingPolicyRepositoryBase({
    required super.apiService,
    required this.endpoints,
    super.backend,
  });

  /// `utils/?static=true` — the companies.
  Future<OffboardingPolicyUtilsResponse> fetchStaticUtils() async {
    return OffboardingPolicyUtilsResponse.fromJson(
      await getJson(
        endpoints.utils,
        queryParams: const {'static': true},
        failureMessage: 'Failed to fetch policy filters',
      ),
    );
  }

  Future<OffboardingPolicyListResponse> fetchPolicies({
    required int companyId,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    return OffboardingPolicyListResponse.fromJson(
      await getJson(
        endpoints.fetch,
        queryParams: {
          'company_id': companyId,
          if (search != null && search.isNotEmpty) 'search': search,
          if (page != null) 'page': page,
          'page_size': pageSize,
        },
        failureMessage: 'Failed to fetch notice period policies',
        cancelToken: cancelToken,
      ),
    );
  }

  Future<OffboardingPolicyModel> fetchDetail(int id) async {
    return OffboardingPolicyModel.fromJson(
      await getJson(
        endpoints.detail(id.toString()),
        failureMessage: 'Failed to fetch notice period policy details',
      ),
    );
  }

  /// `POST create/` with `{company, notice_period_name, notice_period_days,
  /// description}`.
  Future<OffboardingPolicyModel> createPolicy(Map<String, dynamic> data) async {
    return OffboardingPolicyModel.fromJson(
      await postJson(
        endpoints.create,
        data: data,
        failureMessage: 'Failed to create notice period policy',
      ),
    );
  }

  /// `PATCH {id}/update/`. The company can't be changed, so it is never sent.
  Future<OffboardingPolicyModel> updatePolicy(
    int id,
    Map<String, dynamic> data,
  ) async {
    return OffboardingPolicyModel.fromJson(
      await patchJson(
        endpoints.update(id.toString()),
        data: data,
        failureMessage: 'Failed to update notice period policy',
      ),
    );
  }

  /// `DELETE {id}/delete/` — refused while resignations / terminations use it.
  Future<void> deletePolicy(int id) {
    return deleteRecord(
      endpoints.delete(id.toString()),
      failureMessage: 'Failed to delete notice period policy',
    );
  }

  Future<AuditHistoryByIdResponse<OffboardingHistoryByIdData>> fetchHistoryById(
    int id,
  ) {
    return getHistory(
      endpoints.historyById(id.toString()),
      failureMessage: 'Failed to fetch notice period policy history',
    );
  }
}

/// HTTP client for Resignation Policy
/// (`/api/employee/employee/company-resignation-policy-settings/`).
class ResignationPolicyRepository extends OffboardingPolicyRepositoryBase {
  ResignationPolicyRepository({required super.apiService, super.backend})
    : super(endpoints: OffboardingPolicyEndpoints.resignation);
}

/// HTTP client for Termination Policy
/// (`/api/employee/employee/company-termination-policy-settings/`).
class TerminationPolicyRepository extends OffboardingPolicyRepositoryBase {
  TerminationPolicyRepository({required super.apiService, super.backend})
    : super(endpoints: OffboardingPolicyEndpoints.termination);
}
