import '../../models/common/bulk_upload_models.dart';
import '../../models/inventoryManagement/uom_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/common/report_file_repository.dart';
import '../../repositories/inventoryManagementRepositories/uom_repository.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../common/erp_paged_list_provider.dart';
import '../common/erp_pickers.dart';
import '../common/erp_report_export.dart';

class UomListProvider extends ErpPagedListProvider<UomRow>
    with ErpReportExport {
  @override
  final ReportFileRepository reports;

  UomListProvider(UomRepository super.repository, {required this.reports});

  @override
  UomRepository get repository => super.repository as UomRepository;

  /// The company is the list's only filter.
  @override
  late final ErpNoOptions options = ErpNoOptions(repository, utilsEndpoint);

  @override
  String get utilsEndpoint => ApiEndpoints.uomUtils;

  @override
  String get listFailure => 'Failed to fetch UOMs';

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in [
      PermissionAction.view,
      PermissionAction.create,
      PermissionAction.delete,
      PermissionAction.auditView,
      PermissionAction.auditViewModel,
      for (final format in BulkUploadFormat.values) format.permissionAction,
    ])
      PermissionCheckRequest(PermissionFeature.unitOfMeasurement, action),
    PermissionCheckRequest(
      PermissionFeature.inventoryReports,
      PermissionAction.export,
    ),
  ];

  bool _may(String action) => can(PermissionFeature.unitOfMeasurement, action);

  bool get canView => _may(PermissionAction.view);
  bool get canCreate => _may(PermissionAction.create);
  bool get canDelete => _may(PermissionAction.delete);
  bool get canViewHistory => _may(PermissionAction.auditView);
  bool get canViewAllHistory => _may(PermissionAction.auditViewModel);
  bool get canExport =>
      can(PermissionFeature.inventoryReports, PermissionAction.export);

  /// The formats the user may upload in; each has its own action.
  List<BulkUploadFormat> get bulkFormats => [
    for (final format in BulkUploadFormat.values)
      if (_may(format.permissionAction)) format,
  ];

  @override
  Future<void> loadOptions() async {}

  @override
  Object idOf(UomRow row) => row.id;

  @override
  Future<ErpPage<UomRow>> fetchPage({
    required String companyId,
    required Map<String, String> filters,
    String? search,
    required int page,
    required int pageSize,
    required CancelToken cancel,
  }) => repository.fetchUoms(
    companyId: companyId,
    search: search,
    page: page,
    pageSize: pageSize,
    cancelToken: cancel,
  );

  /// Makes a unit for the chosen company; the new one, or null when the server
  /// refused (it is said so).
  Future<UomRow?> create(UomDraft draft) async {
    UomRow? created;
    final saved = await save(
      () async => created = await repository.create(
        companyId: companyId!,
        draft: draft,
      ),
      done: 'UOM created successfully',
      failed: 'Failed to create UOM',
    );
    if (saved) await fetch(silent: true);
    return created;
  }

  Future<bool> delete(String id) async {
    final deleted = await save(
      () => repository.deleteUom(id),
      done: 'UOM deleted successfully',
      failed: 'Failed to delete UOM',
    );
    if (deleted) await fetch(silent: true);
    return deleted;
  }

  /// The company's units report, as a PDF or an Excel workbook.
  Future<void> export(ReportFileFormat format) async {
    final company = companyId;
    if (company == null) return;
    await saveReport(
      reportsUrl: ApiEndpoints.inventoryReportsBaseUrl,
      slug: 'uom',
      format: format,
      companyId: company,
      fileName: 'UnitsOfMeasurement_${DateTime.now().millisecondsSinceEpoch}',
    );
  }
}
