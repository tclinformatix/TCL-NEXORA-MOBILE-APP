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

  /// The companies the user can see the chart of accounts of, and the account
  /// types to filter it by.
  Future<
    ({List<AccountingConfigCompanyModel> companies, List<String> accountTypes})
  >
  fetchUtils() async {
    final decoded = await _get(
      ApiEndpoints.accountingAccountUtils,
      const {},
      'Failed to load companies',
    );
    final utils = decoded is Map ? decoded : const {};
    return (
      companies: [
        for (final e in utils['companies'] as List? ?? const [])
          AccountingConfigCompanyModel.fromJson(
            (e as Map).cast<String, dynamic>(),
          ),
      ],
      accountTypes: [
        for (final e in utils['account_types'] as List? ?? const [])
          e.toString(),
      ],
    );
  }

  /// The tree's filters, applied to every level: one [accountType] (`ASSET`),
  /// and active accounts only unless [showInactive].
  static Map<String, String> _levelFilters(
    String? accountType,
    bool showInactive,
  ) => {'account_type': ?accountType, if (!showInactive) 'is_active': 'true'};

  /// The root accounts of every tree in the company.
  Future<AccountTreeRoots> fetchRoots({
    required String companyUuid,
    String? accountType,
    bool showInactive = false,
  }) async {
    final decoded = await _get(ApiEndpoints.accountingAccountGetAccounts, {
      'lazy': 'true',
      'company_uuid': companyUuid,
      ..._levelFilters(accountType, showInactive),
    }, 'Failed to load the chart of accounts');
    return AccountTreeRoots.fromJson(
      (decoded as Map? ?? const {}).cast<String, dynamic>(),
    );
  }

  /// The direct children of [parentId].
  Future<List<AccountTreeNode>> fetchChildren({
    required String companyUuid,
    required String parentId,
    String? accountType,
    bool showInactive = false,
  }) async {
    final decoded = await _get(ApiEndpoints.accountingAccountGetAccounts, {
      'lazy': 'true',
      'company_uuid': companyUuid,
      'parent_id': parentId,
      ..._levelFilters(accountType, showInactive),
    }, 'Failed to load the sub-accounts');
    return _list(decoded);
  }

  /// The file of the whole tree as filtered, whatever is open on screen. The
  /// server applies the filters together and keeps the parents of a match.
  String exportUrl({
    required ChartOfAccountsExportFormat format,
    required String companyUuid,
    String? accountType,
    bool showInactive = false,
    String search = '',
  }) => _apiService.absoluteUrl(
    backend: backend,
    endpoint: Uri(
      path: ApiEndpoints.accountingAccountExport(format.name),
      queryParameters: {
        'company_id': companyUuid,
        'account_type': ?accountType,
        if (showInactive) 'show_inactive': 'true',
        if (search.trim().isNotEmpty) 'search': search.trim(),
      },
    ).toString(),
  );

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
