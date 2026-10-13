import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../repositories/salaryAdvanceRepositories/my_advance_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';

/// What the My Advances list and the My Advance details page both do: check the
/// employee's `my-advances` permissions and update / submit / delete one of
/// their own Draft advances. Each of those toasts its outcome and returns
/// whether it worked; what to refetch afterwards is the caller's call, since
/// the list and the details page hold different slices.
mixin MyAdvanceActionsMixin on ChangeNotifier {
  MyAdvanceRepository get myAdvanceRepository;

  // ── Permissions ───────────────────────────────────────────────────────────

  static const _permissionActions = [
    PermissionAction.view,
    PermissionAction.create,
    PermissionAction.update,
    PermissionAction.delete,
    PermissionAction.submit,
  ];

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  final Map<String, bool> _permissions = {};

  DataUiStatus get permissionStatus => _permissionStatus;
  bool _can(String action) => _permissions[action] ?? false;
  bool get hasViewPermission => _can(PermissionAction.view);
  bool get hasCreatePermission => _can(PermissionAction.create);
  bool get hasUpdatePermission => _can(PermissionAction.update);
  bool get hasDeletePermission => _can(PermissionAction.delete);
  bool get hasSubmitPermission => _can(PermissionAction.submit);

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
          PermissionCheckRequest(PermissionFeature.myAdvances, action),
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

  @protected
  void resetPermissions() {
    _permissionStatus = DataUiStatus.initial;
    _permissions.clear();
  }

  // ── Mutations ─────────────────────────────────────────────────────────────

  /// Runs [action] and toasts how it went. Returns whether it succeeded.
  @protected
  Future<bool> runMyAdvanceMutation(
    Future<void> Function() action, {
    required String successMessage,
    required String failureMessage,
  }) async {
    try {
      await action();
      CustomToast.showToast(successMessage, type: ToastType.success);
      return true;
    } on ApiException catch (e) {
      CustomToast.showToast(e.message ?? failureMessage, type: ToastType.error);
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    return false;
  }

  Future<bool> updateAdvance(int id, Map<String, dynamic> payload) {
    return runMyAdvanceMutation(
      () => myAdvanceRepository.updateAdvance(id, payload),
      successMessage: 'Advance request updated',
      failureMessage: 'Failed to update the advance request',
    );
  }

  Future<bool> submitAdvance(int id) {
    return runMyAdvanceMutation(
      () => myAdvanceRepository.submitAdvance(id),
      successMessage: 'Advance request submitted for approval',
      failureMessage: 'Failed to submit the advance request',
    );
  }

  Future<bool> deleteAdvance(int id) {
    return runMyAdvanceMutation(
      () => myAdvanceRepository.deleteAdvance(id),
      successMessage: 'Advance request deleted',
      failureMessage: 'Failed to delete the advance request',
    );
  }
}
