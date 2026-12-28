
import 'employee_provider_mixins.dart';
import 'hierarchy_provider_mixins.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// State of the Employee Hierarchy landing page: only the permissions, which
/// decide whether the page is shown and which of its tiles (Analytics & Integrity
/// needs `analysis`). Each tile opens a screen with state of its own.
class EmployeeHierarchyHomeProvider extends SafeChangeNotifier
    with EmployeePermissionsMixin, HierarchyPermissionsMixin {
  void resetDataAndState() {
    resetPermissions();
    notifyListeners();
  }
}
