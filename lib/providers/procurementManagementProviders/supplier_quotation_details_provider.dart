import '../../models/permission_models.dart';
import '../../models/procurementManagement/rfq_models.dart';
import '../../models/procurementManagement/supplier_quotation_models.dart';
import '../../repositories/procurementManagementRepositories/supplier_quotation_repository.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../common/erp_feature_provider.dart';
import '../common/erp_record_company.dart';

class SupplierQuotationDetailsProvider extends ErpFeatureProvider
    with ErpRecordCompany {
  final String id;

  SupplierQuotationDetailsProvider({
    required SupplierQuotationRepository repository,
    required this.id,
    String? companyId,
  }) : super(repository) {
    this.companyId = companyId;
  }

  @override
  SupplierQuotationRepository get repository =>
      super.repository as SupplierQuotationRepository;

  @override
  String get companyUtilsEndpoint => ApiEndpoints.supplierQuotationUtils;

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in [
      PermissionAction.view,
      PermissionAction.update,
      PermissionAction.submit,
      PermissionAction.cancel,
      PermissionAction.auditView,
      PermissionAction.auditViewModel,
    ])
      PermissionCheckRequest(PermissionFeature.supplierQuotation, action),
    PermissionCheckRequest(
      PermissionFeature.requestForQuotation,
      PermissionAction.view,
    ),
  ];

  bool _may(String action) => can(PermissionFeature.supplierQuotation, action);

  bool get canView => _may(PermissionAction.view);
  bool get canViewHistory => _may(PermissionAction.auditView);
  bool get canViewAllLineHistory => _may(PermissionAction.auditViewModel);

  /// The figures and the items: as on the web, one permission covers changing,
  /// adding and removing them.
  bool get canEdit =>
      _may(PermissionAction.update) && (record?.isOpen ?? false);

  // Both need the server's go-ahead as well as the permission.
  bool get canSubmit =>
      _may(PermissionAction.submit) && (record?.canSubmit ?? false);
  bool get canCancel =>
      _may(PermissionAction.cancel) && (record?.canCancel ?? false);

  bool get canOpenRfq =>
      can(PermissionFeature.requestForQuotation, PermissionAction.view) &&
      (record?.rfqId.isNotEmpty ?? false);

  DataUiStatus status = DataUiStatus.initial;
  String? error;
  SupplierQuotationRecord? record;

  Future<void> load() async {
    status = DataUiStatus.loading;
    error = null;
    notifyListeners();
    try {
      record = await repository.fetchRecord(id);
      status = DataUiStatus.loaded;
    } catch (e) {
      status = DataUiStatus.error;
      error = erpErrorText(e, 'Failed to load the supplier quotation');
    }
    notifyListeners();
  }

  /// The RFQ items a new line can price. As on the web, a failure just leaves
  /// none to choose.
  Future<List<RfqLine>> unquotedLines() async {
    final rfqId = record?.rfqId ?? '';
    final company = await resolveCompany();
    if (company == null || rfqId.isEmpty) return const [];
    try {
      return await repository.fetchUnquotedLines(
        companyId: company,
        rfqId: rfqId,
        quotationId: id,
      );
    } catch (_) {
      return const [];
    }
  }

  Future<bool> _change(
    Future<void> Function() write, {
    required String done,
    required String failed,
  }) async {
    final saved = await save(write, done: done, failed: failed);
    if (saved) await load();
    return saved;
  }

  Future<bool> updateTaxes({
    required double vatPercentage,
    required double aitPercentage,
    required double discount,
  }) => _change(
    () => repository.updateTaxes(
      id,
      vatPercentage: vatPercentage,
      aitPercentage: aitPercentage,
      discount: discount,
    ),
    done: 'Supplier quotation updated',
    failed: 'Failed to update the supplier quotation',
  );

  Future<bool> submit() => _change(
    () => repository.submit(id),
    done: 'Supplier quotation submitted for approval',
    failed: 'Failed to submit the supplier quotation',
  );

  Future<bool> cancel() => _change(
    () => repository.cancel(id),
    done: 'Supplier quotation cancelled',
    failed: 'Failed to cancel the supplier quotation',
  );

  Future<bool> addLine(String rfqLineId, QuotationPrices prices) => _change(
    () => repository.createLine(id, rfqLineId: rfqLineId, prices: prices),
    done: 'Line item added',
    failed: 'Failed to add the line item',
  );

  Future<bool> updateLine(String lineId, QuotationPrices prices) => _change(
    () => repository.updateLine(lineId, prices),
    done: 'Line item updated',
    failed: 'Failed to update the line item',
  );

  Future<bool> deleteLine(String lineId) => _change(
    () => repository.deleteLine(lineId),
    done: 'Line item deleted',
    failed: 'Failed to delete the line item',
  );
}
