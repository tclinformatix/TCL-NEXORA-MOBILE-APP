import 'package:material_ui/material_ui.dart';

import '../../models/offboarding/resignation_models.dart';
import '../../repositories/offboardingRepositories/resignation_repository_base.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import 'offboarding_messages.dart';
import 'offboarding_permissions_mixin.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// State shared by the two resignation details pages (My Resignation Requests and
/// Employee Resignation Management): its own permission check, the record and the
/// actions the web reserves for the details page — update, cancel and submit
/// (each also gated on the response's `can_*` flag).
///
/// A subclass names the permission feature and may ask for extra permission
/// actions (read them with [hasPermission]) and add actions of its own, run
/// through [runMutation].
abstract class ResignationDetailsProviderBase extends SafeChangeNotifier
    with OffboardingPermissionsMixin {
  final ResignationRepositoryBase _repository;
  @override
  final String permissionFeature;
  final List<String> _permissionActions;

  ResignationDetailsProviderBase({
    required ResignationRepositoryBase repository,
    required this.permissionFeature,
    List<String> extraPermissionActions = const [],
  }) : _repository = repository,
       _permissionActions = [
         PermissionAction.view,
         PermissionAction.update,
         PermissionAction.cancel,
         PermissionAction.submit,
         ...extraPermissionActions,
       ];

  // ── Permissions ───────────────────────────────────────────────────────────

  @override
  List<String> get permissionActions => _permissionActions;

  bool get hasViewPermission => hasPermission(PermissionAction.view);
  bool get hasUpdatePermission => hasPermission(PermissionAction.update);
  bool get hasCancelPermission => hasPermission(PermissionAction.cancel);
  bool get hasSubmitPermission => hasPermission(PermissionAction.submit);

  // ── Details ───────────────────────────────────────────────────────────────

  DataUiStatus _detailsStatus = DataUiStatus.initial;

  /// Bumped by every load and by [resetState]: a reply for an older one (a
  /// row picked before the current one in a master-detail pane) is dropped.
  int _serial = 0;
  String? _detailsError;
  ResignationDetailModel? _details;

  DataUiStatus get detailsStatus => _detailsStatus;
  String? get detailsError => _detailsError;
  ResignationDetailModel? get details => _details;

  /// Loads the record. A [quiet] refetch (after a mutation or a signatory
  /// decision) keeps the page as it is while it runs and leaves the old record in
  /// place if it fails, instead of flipping to the skeleton / error.
  Future<void> fetchDetails(
    int id, {
    bool force = false,
    bool quiet = false,
  }) async {
    if (!force && _detailsStatus == DataUiStatus.loading) return;
    final serial = ++_serial;

    if (!quiet) {
      _detailsStatus = DataUiStatus.loading;
      _detailsError = null;
      notifyListeners();
    }

    try {
      final details = await _repository.fetchDetail(id);
      if (serial != _serial) return;
      _details = details;
      _detailsStatus = DataUiStatus.loaded;
      _detailsError = null;
    } on ApiException catch (e) {
      if (serial != _serial) return;
      if (!quiet) {
        _detailsStatus = DataUiStatus.error;
        _detailsError = e.message ?? 'Failed to load resignation details';
      }
    } catch (_) {
      if (serial != _serial) return;
      if (!quiet) {
        _detailsStatus = DataUiStatus.error;
        _detailsError = offboardingNetworkError;
      }
    } finally {
      notifyListeners();
    }
  }

  // ── Resignation reasons (for the edit form) ───────────────────────────────

  Map<String, String>? _reasons;

  /// The reason choices the edit form offers. The details endpoint has no utils
  /// of its own, so they are fetched on first use and kept. Null (after a toast)
  /// when they can't be loaded.
  Future<Map<String, String>?> loadReasons() async {
    final cached = _reasons;
    if (cached != null) return cached;
    try {
      final utils = await _repository.fetchStaticUtils();
      return _reasons = utils.reasons;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to load resignation reasons',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(offboardingNetworkError, type: ToastType.error);
    }
    return null;
  }

  // ── Mutations ─────────────────────────────────────────────────────────────

  Future<bool> updateResignation(int id, ResignationFormData data) {
    return runMutation(
      id,
      () => _repository.updateResignation(id, data),
      successMessage: 'Resignation request updated successfully',
      failureMessage: 'Failed to update resignation request',
    );
  }

  Future<bool> submitResignation(int id) {
    return runMutation(
      id,
      () => _repository.submitResignation(id),
      successMessage: 'Resignation request submitted for approval',
      failureMessage: 'Failed to submit resignation request',
    );
  }

  Future<bool> cancelResignation(int id) {
    return runMutation(
      id,
      () => _repository.cancelResignation(id),
      successMessage: 'Resignation request cancelled',
      failureMessage: 'Failed to cancel resignation request',
    );
  }

  /// Runs [action], toasts the outcome and, on success, re-fetches the record so
  /// the page never assumes what the server did.
  @protected
  Future<bool> runMutation(
    int id,
    Future<void> Function() action, {
    required String successMessage,
    required String failureMessage,
  }) async {
    var success = false;
    try {
      await action();
      CustomToast.showToast(successMessage, type: ToastType.success);
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(e.message ?? failureMessage, type: ToastType.error);
    } catch (_) {
      CustomToast.showToast(offboardingNetworkError, type: ToastType.error);
    }
    // A refusal usually means the request changed under the user (someone else
    // submitted or cancelled it), so the record is re-read either way.
    await fetchDetails(id, force: true, quiet: true);
    return success;
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  /// Clears every field. A subclass resets its own state first, then calls this
  /// so listeners are notified once.
  void resetState() {
    resetPermissions();
    _serial++;

    _detailsStatus = DataUiStatus.initial;
    _detailsError = null;
    _details = null;
    _reasons = null;

    notifyListeners();
  }
}
