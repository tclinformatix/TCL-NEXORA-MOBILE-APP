import '../../models/permission_models.dart';
import '../../models/procurementManagement/raised_requisition_models.dart';
import '../../repositories/procurementManagementRepositories/raised_requisition_repository.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../common/erp_feature_provider.dart';

class RaisedRequisitionDetailsProvider extends ErpFeatureProvider {
  final String id;

  RaisedRequisitionDetailsProvider({
    required RaisedRequisitionRepository repository,
    required this.id,
    this.companyId,
  }) : super(repository);

  /// Whose suppliers a new RFQ picks from. The record does not say, so it comes
  /// from the page that led here, else it is the user's own.
  String? companyId;

  @override
  RaisedRequisitionRepository get repository =>
      super.repository as RaisedRequisitionRepository;

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in [
      PermissionAction.view,
      PermissionAction.update,
      PermissionAction.delete,
      PermissionAction.auditView,
    ])
      PermissionCheckRequest(
        PermissionFeature.raisedRequisitionsForPurchase,
        action,
      ),
    PermissionCheckRequest(
      PermissionFeature.requisitionList,
      PermissionAction.view,
    ),
    PermissionCheckRequest(
      PermissionFeature.requestForQuotation,
      PermissionAction.create,
    ),
  ];

  bool _may(String action) =>
      can(PermissionFeature.raisedRequisitionsForPurchase, action);

  bool get canView => _may(PermissionAction.view);
  bool get canViewHistory => _may(PermissionAction.auditView);

  /// The requisition's own page is a different permission.
  bool get canOpenRequisition =>
      can(PermissionFeature.requisitionList, PermissionAction.view) &&
      (record?.requisitionId.isNotEmpty ?? false);

  // Both need the server's go-ahead as well as the permission: only a pending
  // raise can be changed.
  bool get canEdit =>
      _may(PermissionAction.update) && (record?.canEdit ?? false);
  bool get canDelete =>
      _may(PermissionAction.delete) && (record?.canDelete ?? false);

  /// A pending raise's first RFQ is made from here.
  bool get canRaiseRfq =>
      can(PermissionFeature.requestForQuotation, PermissionAction.create) &&
      (record?.canRaiseForRfq ?? false) &&
      record?.status == RaisedStatus.pending;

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
  RaisedRequisitionRecord? record;

  Future<void> load() async {
    status = DataUiStatus.loading;
    error = null;
    notifyListeners();
    try {
      record = await repository.fetchRecord(id);
      status = DataUiStatus.loaded;
    } catch (e) {
      status = DataUiStatus.error;
      error = erpErrorText(e, 'Failed to load the raised requisition');
    }
    notifyListeners();
  }

  Future<bool> updateRemarks(String remarks) async {
    final saved = await save(
      () => repository.updateRemarks(id, remarks),
      done: 'Remarks updated',
      failed: 'Failed to update the remarks',
    );
    if (saved) await load();
    return saved;
  }

  /// Whether it was deleted; the page then has nothing left to show.
  Future<bool> delete() => save(
    () => repository.deleteRaised(id),
    done: 'Raised requisition deleted',
    failed: 'Failed to delete the raised requisition',
  );
}
