import '../../models/permission_models.dart';
import '../../models/procurementManagement/vendor_bill_models.dart';
import '../../repositories/procurementManagementRepositories/vendor_bill_repository.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../common/erp_feature_provider.dart';

class VendorBillDetailsProvider extends ErpFeatureProvider {
  final String id;

  VendorBillDetailsProvider({
    required VendorBillRepository repository,
    required this.id,
  }) : super(repository);

  @override
  VendorBillRepository get repository =>
      super.repository as VendorBillRepository;

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in [
      PermissionAction.view,
      PermissionAction.update,
      PermissionAction.submit,
      PermissionAction.reject,
      PermissionAction.reverse,
      PermissionAction.hold,
      PermissionAction.auditView,
      PermissionAction.auditViewModel,
    ])
      PermissionCheckRequest(PermissionFeature.vendorBill, action),
    PermissionCheckRequest(
      PermissionFeature.purchaseOrder,
      PermissionAction.view,
    ),
    PermissionCheckRequest(
      PermissionFeature.vendorAdjustment,
      PermissionAction.view,
    ),
    PermissionCheckRequest(
      PermissionFeature.voucherManagement,
      PermissionAction.view,
    ),
  ];

  bool _may(String action) => can(PermissionFeature.vendorBill, action);

  bool get canView => _may(PermissionAction.view);
  bool get canViewHistory => _may(PermissionAction.auditView);
  bool get canViewAllHistory => _may(PermissionAction.auditViewModel);

  /// Only a draft can be changed, sent for approval or turned down by hand.
  bool get canEdit =>
      _may(PermissionAction.update) && (record?.isDraft ?? false);
  bool get canSubmit =>
      _may(PermissionAction.submit) && (record?.isDraft ?? false);
  bool get canReject =>
      _may(PermissionAction.reject) && (record?.isRejectable ?? false);
  bool get canReverse =>
      _may(PermissionAction.reverse) && (record?.isPosted ?? false);
  bool get canHold =>
      _may(PermissionAction.hold) && (record?.isPosted ?? false);

  bool get canOpenPurchaseOrder =>
      can(PermissionFeature.purchaseOrder, PermissionAction.view) &&
      (record?.purchaseOrderId.isNotEmpty ?? false);

  bool get canOpenAdjustment =>
      can(PermissionFeature.vendorAdjustment, PermissionAction.view);

  bool get canOpenVoucher =>
      can(PermissionFeature.voucherManagement, PermissionAction.view) &&
      (record?.journalEntryId.isNotEmpty ?? false);

  DataUiStatus status = DataUiStatus.initial;
  String? error;
  VendorBillRecord? record;

  Future<void> load() async {
    status = DataUiStatus.loading;
    error = null;
    notifyListeners();
    try {
      record = await repository.fetchRecord(id);
      status = DataUiStatus.loaded;
    } catch (e) {
      status = DataUiStatus.error;
      error = erpErrorText(e, 'Failed to load the vendor bill');
    }
    notifyListeners();
  }

  /// A signatory decided on the bill from the signatory modal.
  Future<void> refreshAfterDecision() => load();

  // ── Three-way match ───────────────────────────────────────────────────────

  VendorBillMatchResult? match;
  bool _matching = false;
  bool get isMatching => _matching;

  /// Asks the server how the bill matches the PO and the receipts as it
  /// stands. It saves nothing.
  Future<void> runMatch() async {
    if (_matching) return;
    _matching = true;
    notifyListeners();
    final done = await save(
      () async {
        match = await repository.fetchMatch(id);
      },
      done: null,
      failed: 'Failed to compute the three-way match',
    );
    _matching = false;
    if (!done) match = null;
    notifyListeners();
  }

  // ── Changes ───────────────────────────────────────────────────────────────

  Future<bool> _change(
    Future<void> Function() write, {
    required String done,
    required String failed,
  }) async {
    final saved = await save(write, done: done, failed: failed);
    if (saved) {
      // What the match said is about the bill as it was.
      match = null;
      await load();
    }
    return saved;
  }

  /// Saves what changed on the draft; [body] holds only that.
  Future<bool> update(Map<String, dynamic> body) => _change(
    () => repository.update(id, body),
    done: 'Vendor Bill updated',
    failed: 'Failed to update the vendor bill',
  );

  Future<bool> submit() => _change(
    () => repository.submit(id),
    done: 'Vendor Bill submitted for approval.',
    failed: 'Failed to submit the vendor bill for approval',
  );

  Future<bool> reject(String reason) => _change(
    () => repository.reject(id, reason: reason),
    done: 'Vendor Bill rejected',
    failed: 'Failed to reject the vendor bill',
  );

  Future<bool> reverse({required String date, String reason = ''}) => _change(
    () => repository.reverse(id, reversalDate: date, reason: reason),
    done: 'Vendor Bill reversed',
    failed: 'Failed to reverse the vendor bill',
  );

  Future<bool> setPaymentHold({required bool hold, String reason = ''}) =>
      _change(
        () => repository.setPaymentHold(id, hold: hold, reason: reason),
        done: hold ? 'Bill put on payment hold.' : 'Payment hold released.',
        failed: hold
            ? 'Failed to put the bill on payment hold'
            : 'Failed to release the payment hold',
      );
}
