import 'package:material_ui/material_ui.dart';

import '../../models/audit_history_models.dart';
import '../../models/messFooding/mess_fooding_common_models.dart';
import '../../models/messFooding/mess_fooding_entry_models.dart';
import '../../models/messFooding/mess_fooding_header_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/messFoodingRepositories/mess_fooding_collection_repository.dart';
import '../../repositories/messFoodingRepositories/mess_fooding_header_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import 'mess_fooding_history_mixin.dart';
import 'mess_fooding_messages.dart';
import 'mess_fooding_permissions_mixin.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// One header's details page: the record, its summary figures and the workflow
/// (edit, delete, submit, finalize, PDF). Separate from the list's provider, so
/// opening a header never disturbs what the list is filtered to.
///
/// The disbursements and collections have their own providers (one per tab);
/// this one only reads whether the user may see them, and asks the collection
/// list for the totals the summary shows.
class MessFoodingHeaderDetailsProvider extends SafeChangeNotifier
    with MessFoodingPermissionsMixin, MessFoodingHistoryMixin {
  final MessFoodingHeaderRepository _repository;
  final MessFoodingCollectionRepository _collectionRepository;

  MessFoodingHeaderDetailsProvider({
    required MessFoodingHeaderRepository repository,
    required MessFoodingCollectionRepository collectionRepository,
  }) : _repository = repository,
       _collectionRepository = collectionRepository;

  // ── Permissions ───────────────────────────────────────────────────────────

  static const String _feature = PermissionFeature.messFoodingManagement;

  bool get hasViewPermission => hasPermission(_feature, PermissionAction.view);
  bool get hasUpdatePermission =>
      hasPermission(_feature, PermissionAction.update);
  bool get hasDeletePermission =>
      hasPermission(_feature, PermissionAction.delete);
  bool get hasAuditViewPermission =>
      hasPermission(_feature, PermissionAction.auditView);
  bool get hasSubmitPermission =>
      hasPermission(_feature, PermissionAction.submit);
  bool get hasFinalizePermission =>
      hasPermission(_feature, PermissionAction.finalize);
  bool get hasExportPermission =>
      hasPermission(_feature, PermissionAction.export);

  /// The tabs: a header's collections and disbursements are separate features
  /// with their own `view` permission.
  bool get canViewCollections => hasPermission(
    PermissionFeature.messFoodingCollection,
    PermissionAction.view,
  );
  bool get canViewDisbursements => hasPermission(
    PermissionFeature.messFoodingDisbursement,
    PermissionAction.view,
  );

  Future<void> checkPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) {
    return loadPermissions(
      context: context,
      requests: [
        for (final action in const [
          PermissionAction.view,
          PermissionAction.update,
          PermissionAction.delete,
          PermissionAction.auditView,
          PermissionAction.submit,
          PermissionAction.finalize,
          PermissionAction.export,
        ])
          PermissionCheckRequest(_feature, action),
        PermissionCheckRequest(
          PermissionFeature.messFoodingCollection,
          PermissionAction.view,
        ),
        PermissionCheckRequest(
          PermissionFeature.messFoodingDisbursement,
          PermissionAction.view,
        ),
      ],
      forceRefresh: forceRefresh,
    );
  }

  // ── Details ───────────────────────────────────────────────────────────────

  DataUiStatus _detailsStatus = DataUiStatus.initial;
  String? _detailsError;
  MessFoodingHeaderDetailModel? _details;

  DataUiStatus get detailsStatus => _detailsStatus;
  String? get detailsError => _detailsError;
  MessFoodingHeaderDetailModel? get details => _details;

  /// [quiet] reloads without flipping the page back to its skeleton — for a
  /// refresh after a change made on a tab.
  Future<void> fetchDetails(
    int id, {
    bool force = false,
    bool quiet = false,
  }) async {
    if (!force && _detailsStatus == DataUiStatus.loading) return;

    if (!quiet || _details == null) {
      _detailsStatus = DataUiStatus.loading;
      _detailsError = null;
      notifyListeners();
    }

    try {
      _details = await _repository.fetchDetails(id);
      _detailsStatus = DataUiStatus.loaded;
      _detailsError = null;
    } on ApiException catch (e) {
      if (!quiet || _details == null) {
        _detailsStatus = DataUiStatus.error;
        _detailsError = e.message ?? 'Failed to load mess fooding header';
      }
    } catch (_) {
      if (!quiet || _details == null) {
        _detailsStatus = DataUiStatus.error;
        _detailsError = messFoodingNetworkError;
      }
    }
    notifyListeners();
  }

  // ── Summary ───────────────────────────────────────────────────────────────

  DataUiStatus _totalsStatus = DataUiStatus.initial;
  MessFoodingTotals _totals = const MessFoodingTotals();

  DataUiStatus get totalsStatus => _totalsStatus;
  MessFoodingTotals get totals => _totals;

  /// The three figures come with every page of the collection list, so a page
  /// of one is the cheapest way to ask. A failure leaves the summary at what it
  /// last showed: it is a convenience, not the page.
  Future<void> fetchTotals(int id) async {
    final companyId = _details?.payPeriod?.companyId;
    if (!canViewCollections || companyId == null) return;

    if (_totalsStatus != DataUiStatus.loaded) {
      _totalsStatus = DataUiStatus.loading;
      notifyListeners();
    }
    try {
      final response = await _collectionRepository.fetchCollections(
        companyId: companyId,
        headerId: id,
        pageSize: 1,
      );
      _totals = response.totals;
      _totalsStatus = DataUiStatus.loaded;
    } catch (_) {
      _totalsStatus = _totalsStatus == DataUiStatus.loading
          ? DataUiStatus.error
          : _totalsStatus;
    }
    notifyListeners();
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  bool _actionInFlight = false;
  bool _exporting = false;

  /// A workflow request (submit / finalize) or update is running: the page's
  /// actions are disabled meanwhile so none is sent twice.
  bool get actionInFlight => _actionInFlight;
  bool get exporting => _exporting;

  Future<bool> updateHeader(int id, Map<String, dynamic> data) async {
    return _run(
      id,
      () => _repository.updateHeader(id, data),
      successMessage: 'Mess fooding header updated successfully',
      failureMessage: 'Failed to update mess fooding header',
    );
  }

  Future<bool> submitHeader(int id) async {
    return _run(
      id,
      () => _repository.submitHeader(id),
      successMessage: 'Mess fooding header submitted successfully',
      failureMessage: 'Failed to submit mess fooding header',
    );
  }

  Future<bool> finalizeHeader(int id) async {
    return _run(
      id,
      () => _repository.finalizeHeader(id),
      successMessage: 'Mess fooding header finalized successfully',
      failureMessage: 'Failed to finalize mess fooding header',
    );
  }

  /// Runs a request that answers the updated header. The page reloads either
  /// way: a refusal ("is already in 'Submitted' status") usually means someone
  /// else got there first.
  Future<bool> _run(
    int id,
    Future<MessFoodingHeaderDetailModel> Function() request, {
    required String successMessage,
    required String failureMessage,
  }) async {
    _actionInFlight = true;
    notifyListeners();
    var success = false;
    try {
      _details = await request();
      CustomToast.showToast(successMessage, type: ToastType.success);
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(e.message ?? failureMessage, type: ToastType.error);
    } catch (_) {
      CustomToast.showToast(messFoodingNetworkError, type: ToastType.error);
    }
    _actionInFlight = false;
    notifyListeners();
    await fetchDetails(id, force: true, quiet: true);
    return success;
  }

  Future<bool> deleteHeader(int id) async {
    _actionInFlight = true;
    notifyListeners();
    var success = false;
    try {
      await _repository.deleteHeader(id);
      CustomToast.showToast(
        'Mess fooding header deleted successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to delete mess fooding header',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(messFoodingNetworkError, type: ToastType.error);
    }
    _actionInFlight = false;
    notifyListeners();
    return success;
  }

  /// Downloads the header's adjustment sheet; toasts the outcome.
  Future<void> exportPdf() async {
    final header = _details;
    final payPeriodId = header?.payPeriod?.id;
    if (header == null || payPeriodId == null || _exporting) return;

    _exporting = true;
    notifyListeners();
    try {
      final result = await _repository.exportPdf(
        payPeriodId: payPeriodId,
        headerId: header.id,
      );
      CustomToast.showToast(
        'Downloaded: ${result.fileName}',
        type: ToastType.success,
      );
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to export the mess fooding header',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(messFoodingNetworkError, type: ToastType.error);
    }
    _exporting = false;
    notifyListeners();
  }

  // ── History ───────────────────────────────────────────────────────────────

  @override
  Future<AuditHistoryByIdResponse<MessFoodingHistoryByIdData>>
  requestHistoryById(int id) => _repository.fetchHistoryById(id);

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetState() {
    resetPermissions();
    clearHistoryById();

    _detailsStatus = DataUiStatus.initial;
    _detailsError = null;
    _details = null;

    _totalsStatus = DataUiStatus.initial;
    _totals = const MessFoodingTotals();

    _actionInFlight = false;
    _exporting = false;

    notifyListeners();
  }
}
