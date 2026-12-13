
import '../../models/employee/employee_hierarchy_models.dart';
import '../../repositories/dashboardRepositories/workspace_repository.dart';
import '../../repositories/employeeRepositories/employee_hierarchy_repository.dart';
import '../../services/api_service.dart';
import '../employeeProviders/hierarchy_provider_mixins.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The org chart's repository, pointed at `me/org-graph/`: the caller's own
/// reporting line, which needs no `employee-hierarchy` grant. The server forces
/// the subject, so the company and employee asked for are not sent.
class _OwnLineRepository extends EmployeeHierarchyRepository {
  _OwnLineRepository({required super.apiService, required this.workspace});

  final WorkspaceRepository workspace;

  @override
  Future<HierarchyGraph> fetchGraph({
    required int companyId,
    int? locationId,
    int? departmentId,
    String? employeeId,
    HierarchyDirection direction = HierarchyDirection.both,
    int? depth,
    bool includeInactive = false,
  }) async => (await workspace.fetchOrgGraph(depth: depth)).graph;
}

/// "My reporting line": the shared org chart state, around the signed-in
/// employee.
class WorkspaceOrgChartProvider extends SafeChangeNotifier
    with HierarchyGraphMixin {
  WorkspaceOrgChartProvider({
    required ApiService apiService,
    required WorkspaceRepository workspaceRepository,
  }) : _repository = _OwnLineRepository(
         apiService: apiService,
         workspace: workspaceRepository,
       );

  final EmployeeHierarchyRepository _repository;

  /// One level each way answers "who do I go to"; more needs panning.
  static const int defaultDepth = 1;
  static const List<int> depths = [1, 2, 3, 4];

  @override
  EmployeeHierarchyRepository get graphRepository => _repository;

  /// Any non-null value: the server takes the caller's own company.
  @override
  int? get graphCompanyId => 0;

  /// Draws the chart around [employeeId], again if it was drawn before.
  Future<void> load(String employeeId) async {
    if (focusId == employeeId) return loadGraph();
    await setDepth(defaultDepth);
    await setFocus(employeeId);
  }

  void reset() {
    resetGraphState();
    notifyListeners();
  }

  bool _disposed = false;

  /// Signing out disposes this while the graph may still be on its way.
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
