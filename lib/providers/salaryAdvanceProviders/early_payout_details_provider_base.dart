import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../models/salaryAdvance/my_early_payout_models.dart';
import '../../repositories/salaryAdvanceRepositories/early_payout_repository_base.dart';
import '../../services/download_manager.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// State shared by the two early-payout details pages (My Early Payouts and
/// Employee Early Payouts): its own permission check, the record and the
/// actions the docs reserve for the details page — update, submit, delete and
/// the application PDF (each also gated on the response's `can_*` flag).
///
/// A subclass names the permission feature and may ask for extra permission
/// actions (read them with [hasPermission]) and add actions of its own, run
/// through [runMutation].
abstract class EarlyPayoutDetailsProviderBase extends SafeChangeNotifier {
  final EarlyPayoutRepositoryBase _repository;
  final String permissionFeature;
  final List<String> _permissionActions;

  EarlyPayoutDetailsProviderBase({
    required EarlyPayoutRepositoryBase repository,
    required this.permissionFeature,
    List<String> extraPermissionActions = const [],
  }) : _repository = repository,
       _permissionActions = [
         PermissionAction.view,
         PermissionAction.update,
         PermissionAction.delete,
         PermissionAction.submit,
         PermissionAction.export,
         ...extraPermissionActions,
       ];

  // ── Permissions ───────────────────────────────────────────────────────────

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  final Map<String, bool> _permissions = {};

  DataUiStatus get permissionStatus => _permissionStatus;

  bool hasPermission(String action) => _permissions[action] ?? false;
  bool get hasViewPermission => hasPermission(PermissionAction.view);
  bool get hasUpdatePermission => hasPermission(PermissionAction.update);
  bool get hasDeletePermission => hasPermission(PermissionAction.delete);
  bool get hasSubmitPermission => hasPermission(PermissionAction.submit);
  bool get hasExportPermission => hasPermission(PermissionAction.export);

  Future<void> checkPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();

    final permissionsProvider = context.read<PermissionsProvider>();
    final results = await permissionsProvider.bulkCheckPermissions(
      requests: [
        for (final action in _permissionActions)
          PermissionCheckRequest(permissionFeature, action),
      ],
      userId:
          permissionsProvider.loadedUserId ??
          context.read<AuthProvider>().currentUser!.username,
      forceRefresh: forceRefresh,
    );

    for (final result in results) {
      _permissions[result.action] = result.allowed;
    }
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  // ── Details ───────────────────────────────────────────────────────────────

  DataUiStatus _detailsStatus = DataUiStatus.initial;
  String? _detailsError;
  MyEarlyPayoutDetailModel? _details;

  DataUiStatus get detailsStatus => _detailsStatus;
  String? get detailsError => _detailsError;
  MyEarlyPayoutDetailModel? get details => _details;

  Future<void> fetchDetails(int id, {bool force = false}) async {
    if (!force && _detailsStatus == DataUiStatus.loading) return;

    _detailsStatus = DataUiStatus.loading;
    _detailsError = null;
    notifyListeners();

    try {
      _details = await _repository.fetchDetail(id);
      _detailsStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _detailsStatus = DataUiStatus.error;
      _detailsError = e.message ?? 'Failed to load early payout details';
    } catch (_) {
      _detailsStatus = DataUiStatus.error;
      _detailsError =
          'Network error. Please check your connection and try again.';
    } finally {
      notifyListeners();
    }
  }

  // ── Mutations ─────────────────────────────────────────────────────────────

  Future<bool> updateRequest(
    int id, {
    required String reason,
    String remarks = '',
  }) {
    return runMutation(
      id,
      () => _repository.updateRequest(id, reason: reason, remarks: remarks),
      successMessage: 'Early payout request updated successfully',
      failureMessage: 'Failed to update early payout request',
    );
  }

  Future<bool> submitRequest(int id) {
    return runMutation(
      id,
      () => _repository.submitRequest(id),
      successMessage: 'Early payout request submitted for approval',
      failureMessage: 'Failed to submit early payout request',
    );
  }

  /// Deletes the request. Unlike the other actions there is nothing left to
  /// re-fetch, so the caller leaves the page on success.
  Future<bool> deleteRequest(int id) {
    return runMutation(
      id,
      () => _repository.deleteRequest(id),
      successMessage: 'Early payout request deleted successfully',
      failureMessage: 'Failed to delete early payout request',
      refetch: false,
    );
  }

  /// Runs [action], toasts the outcome and, on success, re-fetches the record
  /// (unless [refetch] is false) so the page never assumes what the server did.
  @protected
  Future<bool> runMutation(
    int id,
    Future<void> Function() action, {
    required String successMessage,
    required String failureMessage,
    bool refetch = true,
  }) async {
    var success = false;
    try {
      await action();
      CustomToast.showToast(successMessage, type: ToastType.success);
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(e.message ?? failureMessage, type: ToastType.error);
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    if (success && refetch) await fetchDetails(id, force: true);
    return success;
  }

  // ── Application PDF ───────────────────────────────────────────────────────

  DataUiStatus _downloadStatus = DataUiStatus.initial;
  DataUiStatus get downloadStatus => _downloadStatus;

  Future<DownloadResult?> downloadApplicationPdf(int id) async {
    if (_downloadStatus == DataUiStatus.loading) return null;
    _downloadStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      final result = await _repository.downloadApplicationPdf(id);
      _downloadStatus = DataUiStatus.loaded;
      CustomToast.showToast(
        'Early payout application downloaded successfully',
        type: ToastType.success,
      );
      notifyListeners();
      return result;
    } on ApiException catch (e) {
      _downloadStatus = DataUiStatus.error;
      CustomToast.showToast(
        e.message ?? 'Failed to download early payout application',
        type: ToastType.error,
      );
    } catch (_) {
      _downloadStatus = DataUiStatus.error;
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    notifyListeners();
    return null;
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  /// Clears every field. A subclass resets its own state first, then calls this
  /// so listeners are notified once.
  void resetState() {
    _permissionStatus = DataUiStatus.initial;
    _permissions.clear();

    _detailsStatus = DataUiStatus.initial;
    _detailsError = null;
    _details = null;

    _downloadStatus = DataUiStatus.initial;
    notifyListeners();
  }
}
