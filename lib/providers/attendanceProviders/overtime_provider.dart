import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// Owns only the outer Overtime screen's `overtime`/`view` gate — whether the
/// screen with its two tabs is reachable at all. Each tab manages its own
/// `overtime_type`/`overtime_record` permissions independently via
/// [OvertimeTypeProvider]/[OvertimeRecordProvider], per the API doc's
/// "act like standalone list screens with their own permissions" note.
class OvertimeProvider extends SafeChangeNotifier {
  DataUiStatus _permissionStatus = DataUiStatus.initial;
  DataUiStatus get permissionStatus => _permissionStatus;

  bool _hasViewPermission = false;
  bool get hasViewPermission => _hasViewPermission;

  Future<void> checkPermission({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();

    final permissionProvider = context.read<PermissionsProvider>();

    final results = await permissionProvider.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(
          PermissionFeature.overtime,
          PermissionAction.view,
        ),
      ],
      userId:
          permissionProvider.loadedUserId ??
          context.read<AuthProvider>().currentUser!.username,
      forceRefresh: forceRefresh,
    );

    for (final result in results) {
      if (result.action == PermissionAction.view) {
        _hasViewPermission = result.allowed;
      }
    }
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  void resetState() {
    _permissionStatus = DataUiStatus.initial;
    _hasViewPermission = false;
    notifyListeners();
  }
}
