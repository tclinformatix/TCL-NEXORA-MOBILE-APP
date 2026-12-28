import '../../models/permission_models.dart';
import '../../models/procurementManagement/vendor_adjustment_models.dart';
import '../../repositories/procurementManagementRepositories/vendor_adjustment_repository.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../common/erp_paged_list_provider.dart';
import 'vendor_adjustment_options.dart';

/// The vendor adjustments of the chosen company.
class VendorAdjustmentListProvider
    extends ErpPagedListProvider<VendorAdjustmentRow> {
  VendorAdjustmentListProvider(VendorAdjustmentRepository super.repository);

  @override
  VendorAdjustmentRepository get repository =>
      super.repository as VendorAdjustmentRepository;

  @override
  late final VendorAdjustmentOptions options = VendorAdjustmentOptions(
    repository,
  );

  static const statusFilter = 'status';
  static const supplierFilter = 'supplier';
  static const fromFilter = 'date_from';
  static const toFilter = 'date_to';

  /// The company's lookup, which stands in for the utils call.
  @override
  String get utilsEndpoint => ApiEndpoints.vendorAdjustmentLookupCompanies;

  @override
  String get listFailure => 'Failed to load the vendor adjustments';

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in [
      PermissionAction.view,
      PermissionAction.create,
      PermissionAction.auditView,
    ])
      PermissionCheckRequest(PermissionFeature.vendorAdjustment, action),
  ];

  bool _may(String action) => can(PermissionFeature.vendorAdjustment, action);

  bool get canView => _may(PermissionAction.view);
  bool get canCreate => _may(PermissionAction.create);
  bool get canViewHistory => _may(PermissionAction.auditView);

  @override
  Future<void> loadOptions() => options.suppliers.load();

  @override
  Object idOf(VendorAdjustmentRow row) => row.id;

  @override
  Future<ErpPage<VendorAdjustmentRow>> fetchPage({
    required String companyId,
    required Map<String, String> filters,
    String? search,
    required int page,
    required int pageSize,
    required CancelToken cancel,
  }) => repository.fetchAdjustments(
    companyId: companyId,
    filters: filters,
    search: search,
    page: page,
    pageSize: pageSize,
    cancelToken: cancel,
  );
}
