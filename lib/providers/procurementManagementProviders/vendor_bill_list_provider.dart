import '../../models/permission_models.dart';
import '../../models/procurementManagement/vendor_bill_models.dart';
import '../../repositories/procurementManagementRepositories/vendor_bill_repository.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../common/erp_paged_list_provider.dart';
import 'vendor_bill_options.dart';

/// The vendor bills the user may see. The server lists those of every company
/// the user has; the company chosen here scopes the supplier filter and the
/// new-bill form.
class VendorBillListProvider extends ErpPagedListProvider<VendorBillRow> {
  VendorBillListProvider(VendorBillRepository super.repository);

  @override
  VendorBillRepository get repository =>
      super.repository as VendorBillRepository;

  @override
  late final VendorBillOptions options = VendorBillOptions(repository);

  static const statusFilter = 'status';
  static const matchFilter = 'match_status';
  static const supplierFilter = 'supplier';
  static const fromFilter = 'date_from';
  static const toFilter = 'date_to';

  /// The company's lookup, which stands in for the utils call.
  @override
  String get utilsEndpoint => ApiEndpoints.vendorBillLookupCompanies;

  @override
  String get listFailure => 'Failed to load the vendor bills';

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in [
      PermissionAction.view,
      PermissionAction.create,
      PermissionAction.update,
      PermissionAction.submit,
      PermissionAction.auditView,
      PermissionAction.auditViewModel,
    ])
      PermissionCheckRequest(PermissionFeature.vendorBill, action),
  ];

  bool _may(String action) => can(PermissionFeature.vendorBill, action);

  bool get canView => _may(PermissionAction.view);
  bool get canCreate => _may(PermissionAction.create);
  bool get canEdit => _may(PermissionAction.update);
  bool get canSubmit => _may(PermissionAction.submit);
  bool get canViewHistory => _may(PermissionAction.auditView);
  bool get canViewAllHistory => _may(PermissionAction.auditViewModel);

  @override
  Future<void> loadOptions() => options.suppliers.load();

  @override
  Object idOf(VendorBillRow row) => row.id;

  @override
  Future<ErpPage<VendorBillRow>> fetchPage({
    required String companyId,
    required Map<String, String> filters,
    String? search,
    required int page,
    required int pageSize,
    required CancelToken cancel,
  }) => repository.fetchBills(
    filters: filters,
    search: search,
    page: page,
    pageSize: pageSize,
    cancelToken: cancel,
  );
}
