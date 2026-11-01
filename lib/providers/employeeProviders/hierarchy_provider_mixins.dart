import 'package:material_ui/material_ui.dart';

import '../../models/employee/employee_hierarchy_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/employeeRepositories/employee_hierarchy_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import 'employee_provider_mixins.dart';

/// The `employee-hierarchy` grants every screen of the feature asks for. Each
/// provider checks the same set; the screens read the ones they gate on.
mixin HierarchyPermissionsMixin on ChangeNotifier, EmployeePermissionsMixin {
  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in const [
      PermissionAction.view,
      PermissionAction.create,
      PermissionAction.update,
      PermissionAction.delete,
      PermissionAction.analysis,
      PermissionAction.auditView,
      PermissionAction.auditViewModel,
    ])
      PermissionCheckRequest(PermissionFeature.employeeHierarchy, action),
  ];

  @override
  bool hasPermission(String action) =>
      isGranted(PermissionFeature.employeeHierarchy, action);

  bool get hasViewPermission => hasPermission(PermissionAction.view);
  bool get hasCreatePermission => hasPermission(PermissionAction.create);
  bool get hasUpdatePermission => hasPermission(PermissionAction.update);
  bool get hasDeletePermission => hasPermission(PermissionAction.delete);

  /// Analytics and the integrity check.
  bool get hasAnalysisPermission => hasPermission(PermissionAction.analysis);
  bool get hasAuditViewPermission => hasPermission(PermissionAction.auditView);
  bool get hasAuditViewModelPermission =>
      hasPermission(PermissionAction.auditViewModel);

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) => checkPermissions(context: context, forceRefresh: forceRefresh);
}

/// The state of an org chart: the graph and its fetch, the focused employee and
/// the options that shape the chart around them (direction, depth, people who
/// have left), and how it is drawn (orientation, collapsed branches). Shared by
/// the Org Chart screen and an employee's Reporting tab, which differ only in who
/// supplies the company and the focus.
mixin HierarchyGraphMixin on ChangeNotifier {
  EmployeeHierarchyRepository get graphRepository;

  /// The company the chart is drawn for; null draws nothing.
  int? get graphCompanyId;

  /// The location / department the whole-company chart is sliced to. An
  /// employee's own chart ignores them: the managers above someone are not in
  /// their department.
  int? get graphLocationId => null;
  int? get graphDepartmentId => null;

  HierarchyGraph _graph = HierarchyGraph.empty;
  DataUiStatus _graphStatus = DataUiStatus.initial;
  String? _graphError;
  String? _focusId;
  HierarchyDirection _direction = HierarchyDirection.both;
  int? _depth;
  bool _includeInactive = false;
  HierarchyChartOrientation _orientation = HierarchyChartOrientation.vertical;
  Set<String> _collapsed = const {};
  int _graphSerial = 0;

  /// The chart's state as something a widget can listen to.
  Listenable get graphListenable => this;

  HierarchyGraph get graph => _graph;
  DataUiStatus get graphStatus => _graphStatus;
  String? get graphError => _graphError;

  /// The employee the chart is drawn around, or null for the whole company.
  String? get focusId => _focusId;
  bool get isFocused => _focusId != null;
  HierarchyDirection get direction => _direction;

  /// How many levels each way an employee's chart reaches; null is all of them.
  int? get depth => _depth;
  bool get includeInactive => _includeInactive;
  HierarchyChartOrientation get orientation => _orientation;

  /// The people whose reports are hidden under them.
  Set<String> get collapsed => _collapsed;

  /// Whether the chart is anything but the default view of its scope.
  bool get graphOptionsChanged =>
      _includeInactive ||
      (_focusId != null &&
          (_direction != HierarchyDirection.both || _depth != null));

  Future<void> loadGraph() async {
    final companyId = graphCompanyId;
    if (companyId == null) {
      _graphSerial++;
      _graph = HierarchyGraph.empty;
      _graphStatus = DataUiStatus.initial;
      _graphError = null;
      notifyListeners();
      return;
    }

    final serial = ++_graphSerial;
    _graphStatus = DataUiStatus.loading;
    _graphError = null;
    notifyListeners();

    final focused = _focusId != null;
    try {
      final result = await graphRepository.fetchGraph(
        companyId: companyId,
        locationId: focused ? null : graphLocationId,
        departmentId: focused ? null : graphDepartmentId,
        employeeId: _focusId,
        direction: _direction,
        depth: _depth,
        includeInactive: _includeInactive,
      );
      if (serial != _graphSerial) return;
      _graph = result;
      // A new graph invalidates which branches were collapsed: the people may
      // not even be on it any more.
      _collapsed = const {};
      _graphStatus = result.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (serial != _graphSerial) return;
      _graph = HierarchyGraph.empty;
      _graphStatus = DataUiStatus.error;
      _graphError = e.message ?? 'Failed to load the org chart';
    } catch (_) {
      if (serial != _graphSerial) return;
      _graph = HierarchyGraph.empty;
      _graphStatus = DataUiStatus.error;
      _graphError = employeeNetworkError;
    }
    notifyListeners();
  }

  /// Draws the chart around [employeeId]; null goes back to the company.
  Future<void> setFocus(String? employeeId) async {
    final next = employeeId == null || employeeId.isEmpty ? null : employeeId;
    if (next == _focusId) return;
    _focusId = next;
    onFocusChanged(next);
    await loadGraph();
  }

  /// Hook for a provider that mirrors the focus in a picker.
  void onFocusChanged(String? employeeId) {}

  Future<void> setDirection(HierarchyDirection value) async {
    if (value == _direction) return;
    _direction = value;
    if (_focusId != null) {
      await loadGraph();
    } else {
      notifyListeners();
    }
  }

  Future<void> setDepth(int? value) async {
    if (value == _depth) return;
    _depth = value;
    if (_focusId != null) {
      await loadGraph();
    } else {
      notifyListeners();
    }
  }

  Future<void> setIncludeInactive(bool value) async {
    if (value == _includeInactive) return;
    _includeInactive = value;
    await loadGraph();
  }

  void setOrientation(HierarchyChartOrientation value) {
    if (value == _orientation) return;
    _orientation = value;
    notifyListeners();
  }

  void toggleCollapse(String id) {
    _collapsed = _collapsed.contains(id)
        ? ({..._collapsed}..remove(id))
        : {..._collapsed, id};
    notifyListeners();
  }

  void expandAll() {
    if (_collapsed.isEmpty) return;
    _collapsed = const {};
    notifyListeners();
  }

  /// Drops the focused employee and the direction and depth that went with them.
  /// The caller loads.
  void resetFocus() {
    _focusId = null;
    _direction = HierarchyDirection.both;
    _depth = null;
  }

  /// Back to the default view of the scope: no focus, every level, people who
  /// have left hidden. The caller loads.
  void resetGraphOptions() {
    resetFocus();
    _includeInactive = false;
  }

  /// Forgets the graph. The caller notifies.
  void resetGraphState() {
    _graphSerial++;
    _graph = HierarchyGraph.empty;
    _graphStatus = DataUiStatus.initial;
    _graphError = null;
    _collapsed = const {};
    _orientation = HierarchyChartOrientation.vertical;
    resetGraphOptions();
  }
}
