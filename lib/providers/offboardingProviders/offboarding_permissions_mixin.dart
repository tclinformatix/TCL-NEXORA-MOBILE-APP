import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../utils/common_primitives.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';

/// The permission bookkeeping every offboarding provider repeats: one
/// `bulkCheckPermissions` call for the actions its screen needs on its one
/// permission feature, kept as a set of grants, and the `permissionStatus` the
/// screen waits on so it never flashes the no-permission view before the
/// (forced) check has answered.
mixin OffboardingPermissionsMixin on ChangeNotifier {
  /// The permission feature the screen is gated on (`PermissionFeature.…`).
  String get permissionFeature;

  /// The actions to check on [permissionFeature].
  List<String> get permissionActions;

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  final Set<String> _grants = <String>{};

  /// `loading` until the check has answered.
  DataUiStatus get permissionStatus => _permissionStatus;

  bool hasPermission(String action) => _grants.contains(action);

  Future<void> checkPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();

    final permissions = context.read<PermissionsProvider>();
    final results = await permissions.bulkCheckPermissions(
      requests: [
        for (final action in permissionActions)
          PermissionCheckRequest(permissionFeature, action),
      ],
      userId:
          permissions.loadedUserId ??
          context.read<AuthProvider>().currentUser!.username,
      forceRefresh: forceRefresh,
    );

    _grants
      ..clear()
      ..addAll(results.where((r) => r.allowed).map((r) => r.action));
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  /// Forgets every grant and puts the status back to `initial`. The caller
  /// notifies.
  void resetPermissions() {
    _permissionStatus = DataUiStatus.initial;
    _grants.clear();
  }
}
