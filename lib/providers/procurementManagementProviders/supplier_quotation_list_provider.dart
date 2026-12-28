import '../../models/permission_models.dart';
import '../../models/procurementManagement/supplier_quotation_models.dart';
import '../../repositories/procurementManagementRepositories/supplier_quotation_repository.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../common/erp_paged_list_provider.dart';
import 'supplier_quotation_options.dart';

class SupplierQuotationListProvider
    extends ErpPagedListProvider<SupplierQuotationRow> {
  SupplierQuotationListProvider(SupplierQuotationRepository super.repository);

  @override
  SupplierQuotationRepository get repository =>
      super.repository as SupplierQuotationRepository;

  @override
  late final SupplierQuotationOptions options = SupplierQuotationOptions(
    repository,
  );

  static const rfqFilter = 'rfq';
  static const supplierFilter = 'supplier';
  static const statusFilter = 'status';
  static const fromFilter = 'date_from';
  static const toFilter = 'date_to';

  @override
  String get utilsEndpoint => ApiEndpoints.supplierQuotationUtils;

  @override
  String get listFailure => 'Failed to load the supplier quotations';

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in [
      PermissionAction.view,
      PermissionAction.auditView,
      PermissionAction.auditViewModel,
    ])
      PermissionCheckRequest(PermissionFeature.supplierQuotation, action),
  ];

  bool _may(String action) => can(PermissionFeature.supplierQuotation, action);

  bool get canView => _may(PermissionAction.view);
  bool get canViewHistory => _may(PermissionAction.auditView);
  bool get canViewAllHistory => _may(PermissionAction.auditViewModel);

  @override
  Future<void> loadOptions() =>
      Future.wait([options.suppliers.load(), options.rfqs.load()]);

  @override
  Object idOf(SupplierQuotationRow row) => row.id;

  @override
  Future<ErpPage<SupplierQuotationRow>> fetchPage({
    required String companyId,
    required Map<String, String> filters,
    String? search,
    required int page,
    required int pageSize,
    required CancelToken cancel,
  }) => repository.fetchQuotations(
    companyId: companyId,
    filters: filters,
    search: search,
    page: page,
    pageSize: pageSize,
    cancelToken: cancel,
  );
}
