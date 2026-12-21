import '../../models/permission_models.dart';
import '../../models/procurementManagement/rfq_models.dart';
import '../../repositories/procurementManagementRepositories/rfq_repository.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../common/erp_feature_provider.dart';

class RfqDetailsProvider extends ErpFeatureProvider {
  final String id;

  RfqDetailsProvider({
    required RfqRepository repository,
    required this.id,
    this.companyId,
  }) : super(repository);

  @override
  RfqRepository get repository => super.repository as RfqRepository;

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in [
      PermissionAction.view,
      PermissionAction.update,
      PermissionAction.publish,
      PermissionAction.cancel,
      PermissionAction.auditView,
      PermissionAction.auditViewModel,
    ])
      PermissionCheckRequest(PermissionFeature.requestForQuotation, action),
    PermissionCheckRequest(
      PermissionFeature.raisedRequisitionsForPurchase,
      PermissionAction.view,
    ),
    PermissionCheckRequest(
      PermissionFeature.requisitionList,
      PermissionAction.view,
    ),
  ];

  bool _may(String action) =>
      can(PermissionFeature.requestForQuotation, action);

  bool get canView => _may(PermissionAction.view);
  bool get canViewHistory => _may(PermissionAction.auditView);
  bool get canViewAllLineHistory => _may(PermissionAction.auditViewModel);

  // Each needs both the server's go-ahead and the permission.
  bool get canEdit =>
      _may(PermissionAction.update) && (record?.isDraft ?? false);
  bool get canPublish =>
      _may(PermissionAction.publish) && (record?.canPublish ?? false);
  bool get canCancel =>
      _may(PermissionAction.cancel) && (record?.canCancel ?? false);

  // The source documents have pages and permissions of their own.
  bool get canOpenRaised =>
      can(
        PermissionFeature.raisedRequisitionsForPurchase,
        PermissionAction.view,
      ) &&
      (record?.raisedId.isNotEmpty ?? false);
  bool get canOpenRequisition =>
      can(PermissionFeature.requisitionList, PermissionAction.view) &&
      (record?.requisitionId.isNotEmpty ?? false);

  /// The company whose suppliers can be picked. The record does not say, so it
  /// comes from the page that led here, else it is the user's own.
  String? companyId;

  Future<String?> resolveCompany() async {
    if (companyId != null) return companyId;
    try {
      final companies = (await repository.fetchStatic(
        ApiEndpoints.rfqUtils,
      )).companies;
      companyId =
          (companies
                      .where((c) => c.referenceId == ownCompanyReference)
                      .firstOrNull ??
                  companies.firstOrNull)
              ?.id;
    } catch (_) {
      // The caller says so.
    }
    return companyId;
  }

  DataUiStatus status = DataUiStatus.initial;
  String? error;
  RfqRecord? record;

  Future<void> load() async {
    status = DataUiStatus.loading;
    error = null;
    notifyListeners();
    try {
      record = await repository.fetchRecord(id);
      status = DataUiStatus.loaded;
    } catch (e) {
      status = DataUiStatus.error;
      error = erpErrorText(e, 'Failed to load the request for quotation');
    }
    notifyListeners();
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

  Future<bool> publish() => _change(
    () => repository.publish(id),
    done: 'RFQ published',
    failed: 'Failed to publish the RFQ',
  );

  Future<bool> cancel() => _change(
    () => repository.cancel(id),
    done: 'RFQ cancelled',
    failed: 'Failed to cancel the RFQ',
  );

  Future<bool> update({
    required List<String> supplierIds,
    required String deadline,
    required String deliveryLocation,
    required String notes,
    String? itemRequiredBy,
    String? termsId,
  }) => _change(
    () => repository.updateRfq(
      id,
      supplierIds: supplierIds,
      deadline: deadline,
      deliveryLocation: deliveryLocation,
      notes: notes,
      itemRequiredBy: itemRequiredBy,
      termsId: termsId,
    ),
    done: 'RFQ updated',
    failed: 'Failed to update the RFQ',
  );

  Future<bool> updateLine(
    String lineId, {
    required double quantity,
    required String description,
  }) => _change(
    () => repository.updateLine(
      lineId,
      quantity: quantity,
      description: description,
    ),
    done: 'Line item updated',
    failed: 'Failed to update the line item',
  );
}
