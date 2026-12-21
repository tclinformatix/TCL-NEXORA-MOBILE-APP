import '../../models/permission_models.dart';
import '../../models/procurementManagement/rfq_models.dart';
import '../../repositories/procurementManagementRepositories/rfq_repository.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../common/erp_paged_list_provider.dart';
import 'rfq_options.dart';

class RfqListProvider extends ErpPagedListProvider<RfqRow> {
  RfqListProvider(RfqRepository super.repository);

  @override
  RfqRepository get repository => super.repository as RfqRepository;

  @override
  late final RfqOptions options = RfqOptions(repository);

  static const statusFilter = 'status';
  static const supplierFilter = 'supplier';
  static const raisedFilter = 'raised_requisition_for_po';
  static const poFilter = 'po';
  static const fromFilter = 'date_from';
  static const toFilter = 'date_to';

  @override
  String get utilsEndpoint => ApiEndpoints.rfqUtils;

  @override
  String get listFailure => 'Failed to load the requests for quotation';

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in [
      PermissionAction.view,
      PermissionAction.create,
      PermissionAction.auditView,
      PermissionAction.auditViewModel,
    ])
      PermissionCheckRequest(PermissionFeature.requestForQuotation, action),
  ];

  bool _may(String action) =>
      can(PermissionFeature.requestForQuotation, action);

  bool get canView => _may(PermissionAction.view);
  bool get canCreate => _may(PermissionAction.create);
  bool get canViewHistory => _may(PermissionAction.auditView);
  bool get canViewAllHistory => _may(PermissionAction.auditViewModel);

  @override
  Future<void> loadOptions() => Future.wait([
    options.suppliers.load(),
    options.raisedRequisitions.load(),
    options.purchaseOrders.load(),
  ]);

  @override
  Object idOf(RfqRow row) => row.id;

  @override
  Future<ErpPage<RfqRow>> fetchPage({
    required String companyId,
    required Map<String, String> filters,
    String? search,
    required int page,
    required int pageSize,
    required CancelToken cancel,
  }) => repository.fetchRfqs(
    companyId: companyId,
    filters: filters,
    search: search,
    page: page,
    pageSize: pageSize,
    cancelToken: cancel,
  );
}
