import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/permission_models.dart';
import '../../../providers/authProviders/auth_provider.dart';
import '../../../providers/permissions_provider.dart';
import '../../../utils/permission_registry.dart';

/// Whether the signed-in person may use Nexora AI (`nexora-ai` / `view`).
///
/// Asked through `permission-check/bulk-check/`, like every other screen:
/// `check-permission/` (`PermissionsProvider.checkPermission`) only answers
/// sibling services, so a user's token always gets a refusal there. No
/// company is named, as elsewhere: a different one would reset the shared
/// permission cache.
///
/// This only hides the way in; the AI service asks HRM the same question on
/// every request it serves.
Future<bool> checkNexoraAiAccess(
  BuildContext context, {
  bool forceRefresh = false,
}) async {
  final user = context.read<AuthProvider?>()?.currentUser;
  final permissions = context.read<PermissionsProvider?>();
  if (user == null || user.username.isEmpty || permissions == null) {
    return false;
  }
  if (user.isSuperUser == true) return true;
  try {
    final results = await permissions.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(
          PermissionFeature.nexoraAi,
          PermissionAction.view,
        ),
      ],
      userId: permissions.loadedUserId ?? user.username,
      forceRefresh: forceRefresh,
    );
    return results.any((result) => result.allowed);
  } catch (_) {
    return false;
  }
}

/// The answer [checkNexoraAiAccess] would give, if it is already known.
bool? cachedNexoraAiAccess(BuildContext context) {
  final user = context.read<AuthProvider?>()?.currentUser;
  if (user == null) return false;
  if (user.isSuperUser == true) return true;
  return context.read<PermissionsProvider?>()?.cachedPermission(
    feature: PermissionFeature.nexoraAi,
    action: PermissionAction.view,
  );
}
