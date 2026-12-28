import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../models/salaryAppraisal/salary_increment_models.dart';
import '../../repositories/salaryAppraisalRepositories/salary_increment_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// State shared by the two salary increment details pages (My Salary Increment
/// Requests and Employee Salary Increment Management): its own permission
/// check, the record and the three actions the details page offers — update,
/// submit and cancel, each also gated on the response's `can_*` flag.
///
/// A subclass names the permission feature and may ask for extra permission
/// actions (read them with [hasPermission]).
abstract class SalaryIncrementDetailsProviderBase extends SafeChangeNotifier {
  final SalaryIncrementRepositoryBase _repository;
  final String _permissionFeature;
  final List<String> _permissionActions;

  SalaryIncrementDetailsProviderBase({
    required SalaryIncrementRepositoryBase repository,
    required String permissionFeature,
    List<String> extraPermissionActions = const [],
  }) : _repository = repository,
       _permissionFeature = permissionFeature,
       _permissionActions = [
         PermissionAction.view,
         PermissionAction.update,
         PermissionAction.cancel,
         PermissionAction.submit,
         ...extraPermissionActions,
       ];

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  // ── Permissions ───────────────────────────────────────────────────────────

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  final Map<String, bool> _permissions = {};

  /// `loading` until the (forced) permission check has answered, so the screen
  /// shows a spinner instead of flashing the no-permission view.
  DataUiStatus get permissionStatus => _permissionStatus;
  String get permissionFeature => _permissionFeature;

  bool hasPermission(String action) => _permissions[action] ?? false;
  bool get hasViewPermission => hasPermission(PermissionAction.view);
  bool get hasUpdatePermission => hasPermission(PermissionAction.update);
  bool get hasCancelPermission => hasPermission(PermissionAction.cancel);
  bool get hasSubmitPermission => hasPermission(PermissionAction.submit);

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
          PermissionCheckRequest(_permissionFeature, action),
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
  SalaryIncrementDetailModel? _details;

  DataUiStatus get detailsStatus => _detailsStatus;
  String? get detailsError => _detailsError;
  SalaryIncrementDetailModel? get details => _details;

  /// [silent] refreshes the record in place without flipping the page to its
  /// skeleton (after an action, or a decision made in the signatory modal).
  Future<void> fetchDetails(
    int id, {
    bool force = false,
    bool silent = false,
  }) async {
    if (!force && _detailsStatus == DataUiStatus.loading) return;

    if (!silent) {
      _detailsStatus = DataUiStatus.loading;
      _detailsError = null;
      notifyListeners();
    }

    try {
      _details = await _repository.fetchDetail(id);
      _detailsStatus = DataUiStatus.loaded;
      _detailsError = null;
    } on ApiException catch (e) {
      if (silent && _details != null) return;
      _detailsStatus = DataUiStatus.error;
      _detailsError = e.message ?? 'Failed to load salary increment request';
    } catch (_) {
      if (silent && _details != null) return;
      _detailsStatus = DataUiStatus.error;
      _detailsError = _networkError;
    } finally {
      notifyListeners();
    }
  }

  // ── Mutations ─────────────────────────────────────────────────────────────

  Future<bool> updateRequest(int id, Map<String, dynamic> data) {
    return _runMutation(
      id,
      () => _repository.updateRequest(id, data),
      successMessage: 'Salary increment request updated successfully',
      failureMessage: 'Failed to update salary increment request',
    );
  }

  Future<bool> submitRequest(int id) {
    return _runMutation(
      id,
      () => _repository.submitRequest(id),
      successMessage: 'Salary increment request submitted for approval',
      failureMessage: 'Failed to submit salary increment request',
    );
  }

  Future<bool> cancelRequest(int id) {
    return _runMutation(
      id,
      () => _repository.cancelRequest(id),
      successMessage: 'Salary increment request cancelled successfully',
      failureMessage: 'Failed to cancel salary increment request',
    );
  }

  /// Runs [action], toasts the outcome and, on success, re-fetches the record
  /// so the page never assumes what the server did.
  Future<bool> _runMutation(
    int id,
    Future<void> Function() action, {
    required String successMessage,
    required String failureMessage,
  }) async {
    bool success = false;
    try {
      await action();
      CustomToast.showToast(successMessage, type: ToastType.success);
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(e.message ?? failureMessage, type: ToastType.error);
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    if (success) await fetchDetails(id, force: true, silent: true);
    return success;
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

    notifyListeners();
  }
}
