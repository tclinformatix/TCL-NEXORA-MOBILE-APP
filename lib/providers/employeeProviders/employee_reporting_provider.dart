
import '../../repositories/employeeRepositories/employee_hierarchy_repository.dart';
import 'hierarchy_provider_mixins.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The org chart of one employee: who manages them and who they manage. Owned by
/// the widget that shows it (an employee's Reporting tab, the full-screen chart
/// of a reporting line) rather than registered app-wide, because an employee's
/// page can open another employee's and each needs a chart of its own.
///
/// The company comes from the employee's own record, so the chart needs nothing
/// from the Org Chart screen.
class EmployeeReportingProvider extends SafeChangeNotifier
    with HierarchyGraphMixin {
  final EmployeeHierarchyRepository repository;
  final int companyId;
  final String employeeId;

  EmployeeReportingProvider({
    required this.repository,
    required this.companyId,
    required this.employeeId,
  });

  @override
  EmployeeHierarchyRepository get graphRepository => repository;

  @override
  int? get graphCompanyId => companyId;

  /// Reads the chart around [employeeId] (again when it was read before).
  Future<void> load() {
    if (focusId != employeeId) return setFocus(employeeId);
    return loadGraph();
  }

  // The chart can be closed while a read is still on its way.
  bool _disposed = false;

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
