import '../../models/permission_models.dart';
import '../../models/procurementManagement/vendor_adjustment_models.dart';
import '../../repositories/procurementManagementRepositories/vendor_adjustment_repository.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../common/erp_feature_provider.dart';

class VendorAdjustmentDetailsProvider extends ErpFeatureProvider {
  final String id;

  VendorAdjustmentDetailsProvider({
    required VendorAdjustmentRepository repository,
    required this.id,
  }) : super(repository);

  @override
  VendorAdjustmentRepository get repository =>
      super.repository as VendorAdjustmentRepository;

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in [
      PermissionAction.view,
      PermissionAction.create,
      PermissionAction.submit,
      PermissionAction.approve,
      PermissionAction.reject,
      PermissionAction.cancel,
      PermissionAction.post,
      PermissionAction.reverse,
      PermissionAction.auditView,
    ])
      PermissionCheckRequest(PermissionFeature.vendorAdjustment, action),
    PermissionCheckRequest(
      PermissionFeature.voucherManagement,
      PermissionAction.view,
    ),
  ];

  bool _may(String action) => can(PermissionFeature.vendorAdjustment, action);

  bool get canOpenVoucher =>
      can(PermissionFeature.voucherManagement, PermissionAction.view) &&
      (record?.journalEntryId.isNotEmpty ?? false);

  bool get canView => _may(PermissionAction.view);
  bool get canViewHistory => _may(PermissionAction.auditView);

  /// Saving a draft is the create permission's: the server has no other.
  bool get canEdit =>
      _may(PermissionAction.create) && (record?.isDraft ?? false);

  /// While signatories are set up, they decide: no checker's buttons.
  bool get _byOneChecker => !(record?.hasSignatoryChain ?? false);

  bool get canSubmit =>
      _may(PermissionAction.submit) &&
      (record?.isDraft ?? false) &&
      _byOneChecker;
  bool get canApprove =>
      _may(PermissionAction.approve) &&
      (record?.isSubmitted ?? false) &&
      _byOneChecker;
  bool get canReject =>
      _may(PermissionAction.reject) &&
      ((record?.isSubmitted ?? false) || (record?.isApproved ?? false)) &&
      _byOneChecker;
  bool get canPost =>
      _may(PermissionAction.post) && (record?.isApproved ?? false);
  bool get canCancel =>
      _may(PermissionAction.cancel) && (record?.isCancellable ?? false);
  bool get canReverse =>
      _may(PermissionAction.reverse) && (record?.isPosted ?? false);

  DataUiStatus status = DataUiStatus.initial;
  String? error;
  VendorAdjustmentRecord? record;

  Future<void> load() async {
    status = DataUiStatus.loading;
    error = null;
    notifyListeners();
    try {
      record = await repository.fetchRecord(id);
      status = DataUiStatus.loaded;
    } catch (e) {
      status = DataUiStatus.error;
      error = erpErrorText(e, 'Failed to load the vendor adjustment');
    }
    notifyListeners();
  }

  /// A signatory decided on it from the signatory modal.
  Future<void> refreshAfterDecision() => load();

  Future<bool> _change(
    Future<void> Function() write, {
    required String done,
    required String failed,
  }) async {
    final saved = await save(write, done: done, failed: failed);
    if (saved) await load();
    return saved;
  }

  Future<bool> update(VendorAdjustmentDraft draft) => _change(
    () => repository.update(id, draft),
    done: 'Vendor Adjustment updated.',
    failed: 'Failed to update the vendor adjustment',
  );

  Future<bool> submit() => _change(
    () => repository.submit(id),
    done: 'Vendor Adjustment submitted.',
    failed: 'Failed to submit the vendor adjustment',
  );

  Future<bool> approve() => _change(
    () => repository.approve(id),
    done: 'Vendor Adjustment approved.',
    failed: 'Failed to approve the vendor adjustment',
  );

  Future<bool> reject(String reason) => _change(
    () => repository.reject(id, reason: reason),
    done: 'Vendor Adjustment rejected.',
    failed: 'Failed to reject the vendor adjustment',
  );

  Future<bool> cancel(String reason) => _change(
    () => repository.cancel(id, reason: reason),
    done: 'Vendor Adjustment cancelled.',
    failed: 'Failed to cancel the vendor adjustment',
  );

  Future<bool> post() => _change(
    () => repository.post(id),
    done: 'Vendor Adjustment posted.',
    failed: 'Failed to post the vendor adjustment',
  );

  Future<bool> reverse({required String date, required String reason}) =>
      _change(
        () => repository.reverse(id, reversalDate: date, reason: reason),
        done: 'Vendor Adjustment reversed.',
        failed: 'Failed to reverse the vendor adjustment',
      );
}
