import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The Tax Management hub: which of its three lists the user may open. The
/// hub itself is gated on `tax-management`; each list is gated on its own
/// feature (`tax-summary`, `tax-brackets`, `manual-tax`), exactly as the web's
/// tabs are, and a list the user cannot view is not offered.
class TaxManagementProvider extends SafeChangeNotifier {
  DataUiStatus _permissionStatus = DataUiStatus.initial;
  bool _hasViewPermission = false;
  bool _canViewSummary = false;
  bool _canViewBrackets = false;
  bool _canViewManualTax = false;

  /// `loading` until the (forced) permission check has answered, so the screen
  /// shows a spinner instead of flashing the no-permission view.
  DataUiStatus get permissionStatus => _permissionStatus;
  bool get hasViewPermission => _hasViewPermission;
  bool get canViewSummary => _canViewSummary;
  bool get canViewBrackets => _canViewBrackets;
  bool get canViewManualTax => _canViewManualTax;

  /// Whether at least one list can be opened.
  bool get hasAnyList =>
      _canViewSummary || _canViewBrackets || _canViewManualTax;

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();

    final permissionProvider = context.read<PermissionsProvider>();

    final results = await permissionProvider.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(
          PermissionFeature.taxManagement,
          PermissionAction.view,
        ),
        PermissionCheckRequest(
          PermissionFeature.taxSummary,
          PermissionAction.view,
        ),
        PermissionCheckRequest(
          PermissionFeature.taxBrackets,
          PermissionAction.view,
        ),
        PermissionCheckRequest(
          PermissionFeature.manualTax,
          PermissionAction.view,
        ),
      ],
      userId:
          permissionProvider.loadedUserId ??
          context.read<AuthProvider>().currentUser!.username,
      forceRefresh: forceRefresh,
    );

    for (final result in results) {
      if (result.action != PermissionAction.view) continue;
      switch (result.feature) {
        case PermissionFeature.taxManagement:
          _hasViewPermission = result.allowed;
          break;
        case PermissionFeature.taxSummary:
          _canViewSummary = result.allowed;
          break;
        case PermissionFeature.taxBrackets:
          _canViewBrackets = result.allowed;
          break;
        case PermissionFeature.manualTax:
          _canViewManualTax = result.allowed;
          break;
      }
    }
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  void resetState() {
    _permissionStatus = DataUiStatus.initial;
    _hasViewPermission = false;
    _canViewSummary = false;
    _canViewBrackets = false;
    _canViewManualTax = false;
    notifyListeners();
  }
}
