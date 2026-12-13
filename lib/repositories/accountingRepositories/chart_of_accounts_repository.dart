import '../../models/accounting/chart_of_accounts_models.dart';
import '../../models/accounting/configuration/accounting_config_company_model.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';

class ChartOfAccountsRepository {
  final ApiService _apiService;
  final BackendSource backend;

  ChartOfAccountsRepository({
    required ApiService apiService,
    this.backend = BackendSource.erp,
  }) : _apiService = apiService;

  Future<dynamic> _get(
    String endpoint,
    Map<String, dynamic> query,
    String fallback,
  ) async {
    final response = await _apiService.get(
      endpoint,
      queryParams: query,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    final code = response.statusCode;
    if (code != null && code >= 200 && code < 300) return decoded;
    throw ApiException(
      statusCode: code,
      message: _apiService.extractMessage(decoded) ?? fallback,
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  static List<AccountTreeNode> _list(dynamic decoded) => [
    if (decoded is List)
      for (final e in decoded)
        AccountTreeNode.fromJson((e as Map).cast<String, dynamic>()),
  ];

  /// The companies the user can see the chart of accounts of.
  Future<List<AccountingConfigCompanyModel>> fetchCompanies() async {
    final decoded = await _get(
      ApiEndpoints.accountingAccountUtils,
      const {},
      'Failed to load companies',
    );
    final list =
        (decoded is Map ? decoded['companies'] : null) as List? ?? const [];
    return [
      for (final e in list)
        AccountingConfigCompanyModel.fromJson(
          (e as Map).cast<String, dynamic>(),
        ),
    ];
  }

  /// The root accounts of every tree in the company.
  Future<AccountTreeRoots> fetchRoots({required String companyUuid}) async {
    final decoded = await _get(ApiEndpoints.accountingAccountGetAccounts, {
      'lazy': 'true',
      'company_uuid': companyUuid,
    }, 'Failed to load the chart of accounts');
    return AccountTreeRoots.fromJson(
      (decoded as Map? ?? const {}).cast<String, dynamic>(),
    );
  }

  /// The direct children of [parentId].
  Future<List<AccountTreeNode>> fetchChildren({
    required String companyUuid,
    required String parentId,
  }) async {
    final decoded = await _get(ApiEndpoints.accountingAccountGetAccounts, {
      'lazy': 'true',
      'company_uuid': companyUuid,
      'parent_id': parentId,
    }, 'Failed to load the sub-accounts');
    return _list(decoded);
  }

  /// Accounts whose name or code contains [query], with every ancestor, as a
  /// flat list; matches carry `isMatch`.
  Future<List<AccountTreeNode>> searchAccounts({
    required String companyUuid,
    required String query,
  }) async {
    final decoded = await _get(ApiEndpoints.accountingAccountSearchAccounts, {
      'q': query,
      'company_uuid': companyUuid,
    }, 'Failed to search accounts');
    return _list(decoded);
  }
}
