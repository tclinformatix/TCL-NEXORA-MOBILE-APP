import '../utils_paginated_list_model.dart';
import 'employee_common_models.dart';
import 'employee_list_models.dart';
import 'employee_salary_structure_models.dart';

// Employee Hierarchy (`/api/employee/employee-hierarchy/…`): who reports to
// whom. An employee can have several reporting lines, one per level, and one of
// them is the primary line manager; the org chart is a graph, not a tree.

// ── Utils ───────────────────────────────────────────────────────────────────

/// An employee of the company's picker (the utils `employees` list), the same
/// shape Employee Salary Structures use.
typedef HierarchyEmployeeOption = EmployeeSalaryStructureEmployeeOption;

/// A department as the hierarchy utils send it. A department belongs to a
/// location, so one company has "Store" many times over: the location is part of
/// the label.
class HierarchyDepartmentOption {
  final int id;
  final String name;
  final String? locationName;

  const HierarchyDepartmentOption({
    required this.id,
    required this.name,
    this.locationName,
  });

  factory HierarchyDepartmentOption.fromJson(Map<String, dynamic> json) {
    return HierarchyDepartmentOption(
      id: employeeInt(json['id']),
      name: employeeString(json['name']),
      locationName: employeeNullableString(json['location__name']),
    );
  }

  /// `"Store · Ashulia Plant"`.
  String get label => locationName == null ? name : '$name · $locationName';
}

/// Response of `GET utils/`. `?static=true` brings only the [companies];
/// `?company_id=X` brings the four paged lists together (the endpoint has no
/// per-list flag), each narrowed by the `location_id` / `department_id` that was
/// sent and searched by its own `<list>_search`.
class HierarchyUtils {
  final List<EmployeeCompanyOption> companies;
  final UtilsPaginatedList<EmployeeLocationOption>? locations;
  final UtilsPaginatedList<HierarchyDepartmentOption>? departments;
  final UtilsPaginatedList<EmployeeDesignationOption>? designations;
  final UtilsPaginatedList<HierarchyEmployeeOption>? employees;

  const HierarchyUtils({
    this.companies = const [],
    this.locations,
    this.departments,
    this.designations,
    this.employees,
  });

  factory HierarchyUtils.fromJson(Map<String, dynamic> json) {
    UtilsPaginatedList<T>? paged<T>(
      String key,
      T Function(Map<String, dynamic>) parse,
    ) => json[key] == null
        ? null
        : UtilsPaginatedList.fromJson(json[key], parse);

    return HierarchyUtils(
      companies: employeeCompanies(json['companies']),
      locations: paged('locations', EmployeeLocationOption.fromJson),
      departments: paged('departments', HierarchyDepartmentOption.fromJson),
      designations: paged('designations', EmployeeDesignationOption.fromJson),
      employees: paged('employees', HierarchyEmployeeOption.fromJson),
    );
  }
}

// ── Reporting lines ─────────────────────────────────────────────────────────

/// One reporting line as `fetch-all/` sends it: [employeeId] reports to
/// [managerId] at [hierarchyLevel] (1 is the direct line manager).
class HierarchyLine {
  final int id;
  final String employeeId;
  final String? managerId;
  final int hierarchyLevel;
  final bool isActive;
  final bool isPrimary;
  final DateTime? effectiveFrom;
  final DateTime? effectiveTo;
  final String employeeName;
  final String? managerName;
  final String? employeeDesignation;
  final String? managerDesignation;
  final String? departmentName;

  const HierarchyLine({
    required this.id,
    required this.employeeId,
    this.managerId,
    this.hierarchyLevel = 1,
    this.isActive = true,
    this.isPrimary = false,
    this.effectiveFrom,
    this.effectiveTo,
    this.employeeName = '',
    this.managerName,
    this.employeeDesignation,
    this.managerDesignation,
    this.departmentName,
  });

  factory HierarchyLine.fromJson(Map<String, dynamic> json) {
    return HierarchyLine(
      id: employeeInt(json['id']),
      employeeId: employeeString(json['employee']),
      managerId: employeeNullableString(json['manager']),
      hierarchyLevel: employeeInt(json['hierarchy_level'], 1),
      isActive: json['is_active'] == null
          ? true
          : employeeBool(json['is_active']),
      isPrimary: employeeBool(json['is_primary']),
      effectiveFrom: employeeDate(json['effective_from']),
      effectiveTo: employeeDate(json['effective_to']),
      employeeName: employeeString(json['employee_full_name']),
      managerName: employeeNullableString(json['manager_full_name']),
      employeeDesignation: employeeNullableString(json['employee_designation']),
      managerDesignation: employeeNullableString(json['manager_designation']),
      departmentName: employeeNullableString(json['department_name']),
    );
  }

  bool get hasManager => managerId != null;

  /// The name, or the ID when the backend sent none.
  String get displayName => employeeName.isEmpty ? employeeId : employeeName;

  String get managerDisplayName {
    final name = managerName;
    if (name != null && name.isNotEmpty) return name;
    return managerId ?? '';
  }

  /// `"Jane Doe → John Roe"`, for a history header or a confirmation.
  String get summary =>
      '$displayName → ${hasManager ? managerDisplayName : 'no manager'}';
}

typedef HierarchyLinesPage = EmployeePage<HierarchyLine>;

// ── Graph ───────────────────────────────────────────────────────────────────

/// Which way the org chart grows: managers on top and reports below, or
/// managers on the left and reports to the right.
enum HierarchyChartOrientation {
  vertical,
  horizontal;

  HierarchyChartOrientation get flipped =>
      this == vertical ? horizontal : vertical;
}

/// Which way an employee's chart reaches from the focused employee.
enum HierarchyDirection {
  both('both', 'Managers and reports'),
  up('up', 'Managers only'),
  down('down', 'Reports only');

  final String apiValue;
  final String label;

  const HierarchyDirection(this.apiValue, this.label);
}

/// How a node relates to the focused employee (`self` only in an employee's
/// own chart).
enum HierarchyRelation {
  self,
  manager,
  report;

  static HierarchyRelation parse(dynamic value) => switch (value?.toString()) {
    'self' => HierarchyRelation.self,
    'manager' => HierarchyRelation.manager,
    _ => HierarchyRelation.report,
  };
}

/// One employee of the org graph. [depth] is signed in an employee's own chart
/// (negative above them) and the distance from a root in a company chart.
class HierarchyGraphNode {
  final String id;
  final String name;
  final String? photo;
  final String status;
  final String? designation;
  final String? department;
  final String? company;
  final String? workingLocation;
  final int depth;
  final HierarchyRelation relation;
  final bool isFocus;
  final int directReports;
  final int totalReports;

  const HierarchyGraphNode({
    required this.id,
    this.name = '',
    this.photo,
    this.status = '',
    this.designation,
    this.department,
    this.company,
    this.workingLocation,
    this.depth = 0,
    this.relation = HierarchyRelation.report,
    this.isFocus = false,
    this.directReports = 0,
    this.totalReports = 0,
  });

  factory HierarchyGraphNode.fromJson(Map<String, dynamic> json) {
    return HierarchyGraphNode(
      id: employeeString(json['id']),
      name: employeeString(json['name']),
      photo: employeeNullableString(json['photo']),
      status: employeeString(json['status']),
      designation: employeeNullableString(json['designation']),
      department: employeeNullableString(json['department']),
      company: employeeNullableString(json['company']),
      workingLocation: employeeNullableString(json['working_location']),
      depth: employeeInt(json['depth']),
      relation: HierarchyRelation.parse(json['relation']),
      isFocus: employeeBool(json['is_focus']),
      directReports: employeeInt(json['direct_reports']),
      totalReports: employeeInt(json['total_reports']),
    );
  }

  String get displayName => name.isEmpty ? id : name;

  /// A person who has left (or is away for good) is drawn muted; someone on
  /// leave is still employed here.
  bool get isInactive => status.isNotEmpty && status != 'Active';

  String get initials => employeeInitials(displayName);

  /// `designation · department`, leaving out what is missing.
  String get placement => [
    designation,
    department,
  ].whereType<String>().where((part) => part.trim().isNotEmpty).join(' · ');
}

/// One reporting line of the graph: [source] (the manager) → [target] (the
/// report).
class HierarchyGraphEdge {
  final String id;
  final String source;
  final String target;
  final int hierarchyLevel;
  final bool isPrimary;
  final int recordId;

  const HierarchyGraphEdge({
    required this.id,
    required this.source,
    required this.target,
    this.hierarchyLevel = 1,
    this.isPrimary = true,
    this.recordId = 0,
  });

  factory HierarchyGraphEdge.fromJson(Map<String, dynamic> json) {
    final source = employeeString(json['source']);
    final target = employeeString(json['target']);
    return HierarchyGraphEdge(
      id: employeeNullableString(json['id']) ?? '$source->$target',
      source: source,
      target: target,
      hierarchyLevel: employeeInt(json['hierarchy_level'], 1),
      isPrimary: json['is_primary'] == null
          ? true
          : employeeBool(json['is_primary']),
      recordId: employeeInt(json['record_id']),
    );
  }
}

/// The `{nodes, edges, stats}` payload of `graph/`, flat because an employee with
/// two managers is one node with two incoming edges.
class HierarchyGraph {
  final List<HierarchyGraphNode> nodes;
  final List<HierarchyGraphEdge> edges;
  final int maxDepth;
  final int primaryEdges;

  const HierarchyGraph({
    this.nodes = const [],
    this.edges = const [],
    this.maxDepth = 0,
    this.primaryEdges = 0,
  });

  static const empty = HierarchyGraph();

  factory HierarchyGraph.fromJson(Map<String, dynamic> json) {
    List<T> list<T>(String key, T Function(Map<String, dynamic>) parse) {
      final raw = json[key];
      return raw is List
          ? raw
                .whereType<Map<String, dynamic>>()
                .map(parse)
                .toList(growable: false)
          : const [];
    }

    final stats = employeeMap(json['stats']);
    return HierarchyGraph(
      nodes: list('nodes', HierarchyGraphNode.fromJson),
      edges: list('edges', HierarchyGraphEdge.fromJson),
      maxDepth: employeeInt(stats['max_depth']),
      primaryEdges: employeeInt(stats['primary_edges']),
    );
  }

  bool get isEmpty => nodes.isEmpty;
  int get nodeCount => nodes.length;
  int get edgeCount => edges.length;

  HierarchyGraphNode? nodeById(String id) {
    for (final node in nodes) {
      if (node.id == id) return node;
    }
    return null;
  }

  /// The managers above the focused employee, nearest first: the order their
  /// approvals run in.
  List<HierarchyGraphNode> get managers =>
      nodes.where((n) => n.relation == HierarchyRelation.manager).toList()
        ..sort((a, b) => b.depth.compareTo(a.depth));

  /// The people directly under the focused employee.
  List<HierarchyGraphNode> get directReportsOfFocus => nodes
      .where((n) => n.relation == HierarchyRelation.report && n.depth == 1)
      .toList(growable: false);
}

// ── Analytics ───────────────────────────────────────────────────────────────

/// A manager and how many people report to them directly.
class HierarchyTeam {
  final String managerId;
  final String name;
  final int directReports;

  const HierarchyTeam({
    required this.managerId,
    required this.name,
    required this.directReports,
  });

  factory HierarchyTeam.fromJson(Map<String, dynamic> json) {
    final name = [
      employeeString(json['manager__employee_first_name']),
      employeeString(json['manager__employee_last_name']),
    ].where((part) => part.isNotEmpty).join(' ');
    final id = employeeString(json['manager__employee_id']);
    return HierarchyTeam(
      managerId: id,
      name: name.isEmpty ? id : name,
      directReports: employeeInt(json['subordinate_count']),
    );
  }
}

/// `analytics/`: the company's headline reporting figures.
class HierarchyAnalytics {
  final int totalLines;
  final int totalEmployees;
  final int totalManagers;

  /// Hierarchy level → how many active reporting lines sit at it.
  final Map<int, int> levels;
  final int employeesWithoutManager;
  final int employeesWithoutAnyLine;
  final List<HierarchyTeam> largestTeams;
  final double averageSpan;
  final int maxSpan;
  final int minSpan;
  final int maxLevel;
  final int minLevel;
  final int primaryLines;
  final int secondaryLines;

  const HierarchyAnalytics({
    this.totalLines = 0,
    this.totalEmployees = 0,
    this.totalManagers = 0,
    this.levels = const {},
    this.employeesWithoutManager = 0,
    this.employeesWithoutAnyLine = 0,
    this.largestTeams = const [],
    this.averageSpan = 0,
    this.maxSpan = 0,
    this.minSpan = 0,
    this.maxLevel = 0,
    this.minLevel = 0,
    this.primaryLines = 0,
    this.secondaryLines = 0,
  });

  factory HierarchyAnalytics.fromJson(Map<String, dynamic> json) {
    final levels = <int, int>{};
    final rawLevels = json['hierarchy_levels'];
    if (rawLevels is Map) {
      rawLevels.forEach((key, count) {
        final level = int.tryParse(key.toString());
        if (level != null) levels[level] = employeeInt(count);
      });
    }
    final teams = json['managers_with_most_subordinates'];
    return HierarchyAnalytics(
      totalLines: employeeInt(json['total_reporting_lines']),
      totalEmployees: employeeInt(json['total_employees']),
      totalManagers: employeeInt(json['total_managers']),
      levels: Map.unmodifiable(
        Map.fromEntries(
          levels.entries.toList()..sort((a, b) => a.key.compareTo(b.key)),
        ),
      ),
      employeesWithoutManager: employeeInt(json['employees_without_manager']),
      employeesWithoutAnyLine: employeeInt(
        json['employees_without_any_reporting_line'],
      ),
      largestTeams: teams is List
          ? teams
                .whereType<Map<String, dynamic>>()
                .map(HierarchyTeam.fromJson)
                .toList(growable: false)
          : const [],
      averageSpan: employeeNumber(json['average_span_of_control']) ?? 0,
      maxSpan: employeeInt(json['max_span_of_control']),
      minSpan: employeeInt(json['min_span_of_control']),
      maxLevel: employeeInt(json['max_hierarchy_level']),
      minLevel: employeeInt(json['min_hierarchy_level']),
      primaryLines: employeeInt(json['primary_lines']),
      secondaryLines: employeeInt(json['secondary_lines']),
    );
  }
}

// ── Integrity ───────────────────────────────────────────────────────────────

/// How urgent a kind of problem is; the screen colours by it.
enum HierarchyIssueSeverity { info, warning, danger }

/// The kinds of problem `integrity/` reports, in the order the screen lists
/// them. [key] is the response key and the stem of its `<key>_page` parameter.
enum HierarchyIssueKind {
  employeesWithoutLine(
    'employees_without_reporting_line',
    'No Reporting Line',
    'Employees with no reporting line',
    'Their leave and loan requests have no line-manager approver.',
    HierarchyIssueSeverity.warning,
  ),
  inactiveManagers(
    'lines_managed_by_inactive_employees',
    'Inactive Managers',
    'Lines managed by an inactive employee',
    'Approvals routed here will never be actioned. Reassign the manager.',
    HierarchyIssueSeverity.danger,
  ),
  managersWithoutLines(
    'managers_without_reporting_lines',
    'Chain Stops',
    'Managers with no reporting line of their own',
    'The chain stops here, so nothing escalates above this manager.',
    HierarchyIssueSeverity.info,
  ),
  duplicateLevels(
    'duplicate_active_levels',
    'Duplicate Levels',
    'Duplicate active levels',
    'Prevented by a database constraint since the hierarchy migration.',
    HierarchyIssueSeverity.danger,
  ),
  selfReporting(
    'self_reporting',
    'Self-Reporting',
    'Employees recorded as their own manager',
    'Prevented by a database constraint since the hierarchy migration.',
    HierarchyIssueSeverity.danger,
  );

  final String key;
  final String tabLabel;
  final String title;
  final String hint;
  final HierarchyIssueSeverity severity;

  const HierarchyIssueKind(
    this.key,
    this.tabLabel,
    this.title,
    this.hint,
    this.severity,
  );
}

/// One row of an integrity section. The sections do not share a shape, so every
/// field is optional: a row of `self_reporting` is a bare employee ID.
class HierarchyIssueRow {
  final String employeeId;
  final String? employeeName;
  final String? department;
  final String? designation;
  final String? managerId;
  final String? managerName;
  final String? managerStatus;
  final int? hierarchyLevel;
  final int? count;

  const HierarchyIssueRow({
    required this.employeeId,
    this.employeeName,
    this.department,
    this.designation,
    this.managerId,
    this.managerName,
    this.managerStatus,
    this.hierarchyLevel,
    this.count,
  });

  factory HierarchyIssueRow.fromJson(dynamic json) {
    if (json is! Map<String, dynamic>) {
      return HierarchyIssueRow(employeeId: employeeString(json));
    }
    return HierarchyIssueRow(
      employeeId: employeeString(json['employee_id']),
      employeeName: employeeNullableString(json['employee_name']),
      department: employeeNullableString(json['department']),
      designation: employeeNullableString(json['designation']),
      managerId: employeeNullableString(json['manager_id']),
      managerName: employeeNullableString(json['manager_name']),
      managerStatus: employeeNullableString(json['manager_status']),
      hierarchyLevel: json['hierarchy_level'] == null
          ? null
          : employeeInt(json['hierarchy_level']),
      count: json['count'] == null ? null : employeeInt(json['count']),
    );
  }

  String get displayName {
    final name = employeeName;
    return name == null || name.isEmpty ? employeeId : name;
  }
}

/// One page of an integrity section. [count] is the section's full size, not the
/// page's.
class HierarchyIssueSection {
  final int count;
  final int page;
  final int pageSize;
  final int totalPages;
  final List<HierarchyIssueRow> rows;

  const HierarchyIssueSection({
    this.count = 0,
    this.page = 1,
    this.pageSize = 10,
    this.totalPages = 0,
    this.rows = const [],
  });

  factory HierarchyIssueSection.fromJson(dynamic json) {
    if (json is! Map<String, dynamic>) return const HierarchyIssueSection();
    final raw = json['results'];
    return HierarchyIssueSection(
      count: employeeInt(json['count']),
      page: employeeInt(json['page'], 1),
      pageSize: employeeInt(json['page_size'], 10),
      totalPages: employeeInt(json['total_pages']),
      rows: raw is List
          ? raw.map(HierarchyIssueRow.fromJson).toList(growable: false)
          : const [],
    );
  }
}

/// `integrity/`: the problems in the company's reporting structure. Every
/// section pages on its own `<key>_page`.
class HierarchyIntegrity {
  final int issueCount;
  final Map<HierarchyIssueKind, HierarchyIssueSection> sections;

  /// Loops in the chain, each a list of employee IDs that ends where it began.
  final List<List<String>> cycles;

  const HierarchyIntegrity({
    this.issueCount = 0,
    this.sections = const {},
    this.cycles = const [],
  });

  factory HierarchyIntegrity.fromJson(Map<String, dynamic> json) {
    final rawCycles = json['cycles'];
    return HierarchyIntegrity(
      issueCount: employeeInt(json['issue_count']),
      sections: {
        for (final kind in HierarchyIssueKind.values)
          kind: HierarchyIssueSection.fromJson(json[kind.key]),
      },
      cycles: rawCycles is List
          ? [
              for (final cycle in rawCycles)
                if (cycle is List) [for (final id in cycle) employeeString(id)],
            ]
          : const [],
    );
  }

  HierarchyIssueSection section(HierarchyIssueKind kind) =>
      sections[kind] ?? const HierarchyIssueSection();
}
