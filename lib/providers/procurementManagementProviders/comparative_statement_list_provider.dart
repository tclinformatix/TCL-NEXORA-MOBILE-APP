import '../../models/permission_models.dart';
import '../../models/procurementManagement/comparative_statement_models.dart';
import '../../repositories/procurementManagementRepositories/comparative_statement_repository.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../common/erp_paged_list_provider.dart';
import 'comparative_statement_options.dart';

class ComparativeStatementListProvider
    extends ErpPagedListProvider<ComparisonRow> {
  ComparativeStatementListProvider(
    ComparativeStatementRepository super.repository,
  );

  @override
  ComparativeStatementRepository get repository =>
      super.repository as ComparativeStatementRepository;

  @override
  late final ComparativeStatementOptions options = ComparativeStatementOptions(
    repository,
  );

  static const rfqFilter = 'rfq';
  static const statusFilter = 'status';
  static const fromFilter = 'date_from';
  static const toFilter = 'date_to';

  @override
  String get utilsEndpoint => ApiEndpoints.comparisonUtils;

  @override
  String get listFailure => 'Failed to load the comparative statements';

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in [
      PermissionAction.view,
      PermissionAction.create,
      PermissionAction.auditView,
      PermissionAction.auditViewModel,
    ])
      PermissionCheckRequest(PermissionFeature.comparativeStatement, action),
  ];

  bool _may(String action) =>
      can(PermissionFeature.comparativeStatement, action);

  bool get canView => _may(PermissionAction.view);
  bool get canCreate => _may(PermissionAction.create);
  bool get canViewHistory => _may(PermissionAction.auditView);
  bool get canViewAllHistory => _may(PermissionAction.auditViewModel);

  @override
  Future<void> loadOptions() => options.rfqs.load();

  @override
  Object idOf(ComparisonRow row) => row.id;

  @override
  Future<ErpPage<ComparisonRow>> fetchPage({
    required String companyId,
    required Map<String, String> filters,
    String? search,
    required int page,
    required int pageSize,
    required CancelToken cancel,
  }) => repository.fetchComparisons(
    companyId: companyId,
    filters: filters,
    search: search,
    page: page,
    pageSize: pageSize,
    cancelToken: cancel,
  );
}
