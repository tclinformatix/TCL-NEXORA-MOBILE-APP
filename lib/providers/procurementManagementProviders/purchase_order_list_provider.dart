import '../../models/permission_models.dart';
import '../../models/procurementManagement/purchase_order_models.dart';
import '../../repositories/procurementManagementRepositories/purchase_order_repository.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../common/erp_paged_list_provider.dart';
import 'purchase_order_options.dart';

class PurchaseOrderListProvider extends ErpPagedListProvider<PurchaseOrderRow> {
  PurchaseOrderListProvider(PurchaseOrderRepository super.repository);

  @override
  PurchaseOrderRepository get repository =>
      super.repository as PurchaseOrderRepository;

  @override
  late final PurchaseOrderOptions options = PurchaseOrderOptions(repository);

  static const statusFilter = 'status';
  static const supplierFilter = 'supplier';
  static const rfqFilter = 'rfq';
  static const raisedFilter = 'raised_for_po';
  static const modeFilter = 'po_creation_type';
  static const fromFilter = 'date_from';
  static const toFilter = 'date_to';

  @override
  String get utilsEndpoint => ApiEndpoints.purchaseOrderUtils;

  @override
  String get listFailure => 'Failed to load the purchase orders';

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in [
      PermissionAction.view,
      PermissionAction.create,
      PermissionAction.auditView,
      PermissionAction.auditViewModel,
    ])
      PermissionCheckRequest(PermissionFeature.purchaseOrder, action),
  ];

  bool _may(String action) => can(PermissionFeature.purchaseOrder, action);

  bool get canView => _may(PermissionAction.view);
  bool get canCreate => _may(PermissionAction.create);
  bool get canViewHistory => _may(PermissionAction.auditView);
  bool get canViewAllHistory => _may(PermissionAction.auditViewModel);

  /// How an order can come to be.
  Map<String, String> get modes => choices.choice('po_creation_type');

  @override
  Future<void> loadOptions() => Future.wait([
    options.suppliers.load(),
    options.rfqs.load(),
    options.raisedForOrders.load(),
  ]);

  @override
  Object idOf(PurchaseOrderRow row) => row.id;

  @override
  Future<ErpPage<PurchaseOrderRow>> fetchPage({
    required String companyId,
    required Map<String, String> filters,
    String? search,
    required int page,
    required int pageSize,
    required CancelToken cancel,
  }) => repository.fetchOrders(
    companyId: companyId,
    filters: filters,
    search: search,
    page: page,
    pageSize: pageSize,
    cancelToken: cancel,
  );
}
