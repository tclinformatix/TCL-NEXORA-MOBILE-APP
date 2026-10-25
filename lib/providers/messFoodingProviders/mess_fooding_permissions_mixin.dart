import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';

/// The permission bookkeeping every mess fooding provider repeats: one
/// `bulkCheckPermissions` call for a set of `(feature, action)` pairs, kept as
/// a set of grants, and the `permissionStatus` the screen waits on so it never
/// flashes the no-permission view before the (forced) check has answered.
///
/// A provider says which pairs it needs when it calls [loadPermissions] and
/// exposes the ones its screen reads through [hasPermission].
mixin MessFoodingPermissionsMixin on ChangeNotifier {
  DataUiStatus _permissionStatus = DataUiStatus.initial;
  final Set<String> _grants = <String>{};

  /// `loading` until the check has answered.
  DataUiStatus get permissionStatus => _permissionStatus;

  bool hasPermission(String feature, String action) =>
      _grants.contains('$feature|$action');

  @protected
  Future<void> loadPermissions({
    required BuildContext context,
    required List<PermissionCheckRequest> requests,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();

    final permissions = context.read<PermissionsProvider>();
    final results = await permissions.bulkCheckPermissions(
      requests: requests,
      userId:
          permissions.loadedUserId ??
          context.read<AuthProvider>().currentUser!.username,
      forceRefresh: forceRefresh,
    );

    _grants
      ..clear()
      ..addAll(
        results.where((r) => r.allowed).map((r) => '${r.feature}|${r.action}'),
      );
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  @protected
  void resetPermissions() {
    _permissionStatus = DataUiStatus.initial;
    _grants.clear();
  }
}

/// The standard six (view, create, update, delete, audit-view,
/// audit-view-model) for [feature].
List<PermissionCheckRequest> messFoodingStandardRequests(String feature) => [
  for (final action in const [
    PermissionAction.view,
    PermissionAction.create,
    PermissionAction.update,
    PermissionAction.delete,
    PermissionAction.auditView,
    PermissionAction.auditViewModel,
  ])
    PermissionCheckRequest(feature, action),
];
