import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

class HolidayProvider extends SafeChangeNotifier {
  DataUiStatus _permissionStatus = DataUiStatus.initial;
  bool _hasViewPermission = false;
  bool _hasCompanyHolidayViewPermission = false;
  bool _hasEmployeeHolidayViewPermission = false;

  DataUiStatus get permissionStatus => _permissionStatus;
  bool get hasViewPermission => _hasViewPermission;
  bool get hasCompanyHolidayViewPermission => _hasCompanyHolidayViewPermission;
  bool get hasEmployeeHolidayViewPermission =>
      _hasEmployeeHolidayViewPermission;

  Future<void> checkPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();

    final permissionProvider = context.read<PermissionsProvider>();
    final requests = [
      PermissionCheckRequest(PermissionFeature.holiday, PermissionAction.view),
      PermissionCheckRequest(
        PermissionFeature.companyHoliday,
        PermissionAction.view,
      ),
      PermissionCheckRequest(
        PermissionFeature.employeeSpecificHoliday,
        PermissionAction.view,
      ),
    ];
    final results = await permissionProvider.bulkCheckPermissions(
      requests: requests,
      userId:
          permissionProvider.loadedUserId ??
          context.read<AuthProvider>().currentUser!.username,
      forceRefresh: forceRefresh,
    );

    for (final result in results) {
      if (result.action != PermissionAction.view) continue;
      switch (result.feature) {
        case PermissionFeature.holiday:
          _hasViewPermission = result.allowed;
        case PermissionFeature.companyHoliday:
          _hasCompanyHolidayViewPermission = result.allowed;
        case PermissionFeature.employeeSpecificHoliday:
          _hasEmployeeHolidayViewPermission = result.allowed;
      }
    }
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  void resetState() {
    _permissionStatus = DataUiStatus.initial;
    _hasViewPermission = false;
    _hasCompanyHolidayViewPermission = false;
    _hasEmployeeHolidayViewPermission = false;
    notifyListeners();
  }
}
