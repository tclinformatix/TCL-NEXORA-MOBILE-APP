import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/employee/employee_common_models.dart';
import 'package:nexora/models/employee/employee_hierarchy_models.dart';
import 'package:nexora/repositories/employeeRepositories/employee_hierarchy_repository.dart';
import 'package:nexora/utils/api_exception.dart';

Map<String, dynamic> lineJson({
  int id = 1,
  String employee = 'EMP-001',
  String? manager = 'EMP-010',
  int level = 1,
  bool primary = true,
  bool active = true,
  String name = 'Jane Doe',
  String? managerName = 'Sam Boss',
}) => {
  'id': id,
  'employee': employee,
  'manager': manager,
  'hierarchy_level': level,
  'is_active': active,
  'is_primary': primary,
  'effective_from': '2026-01-01',
  'effective_to': null,
  'employee_full_name': name,
  'manager_full_name': managerName,
  'employee_designation': 'Cook',
  'manager_designation': 'Head Chef',
  'department_name': 'Kitchen',
};

Map<String, dynamic> nodeJson(
  String id,
  String name, {
  String relation = 'report',
  int depth = 0,
  int direct = 0,
  int total = 0,
  bool focus = false,
  String status = 'Active',
}) => {
  'id': id,
  'name': name,
  'photo': null,
  'status': status,
  'designation': 'Cook',
  'department': 'Kitchen',
  'company': 'Acme',
  'working_location': 'Factory',
  'depth': depth,
  'relation': relation,
  'is_focus': focus,
  'direct_reports': direct,
  'total_reports': total,
};

Map<String, dynamic> edgeJson(String from, String to, {bool primary = true}) =>
    {
      'id': '$from->$to',
      'source': from,
      'target': to,
      'hierarchy_level': 1,
      'is_primary': primary,
      'record_id': 1,
    };

/// Jane (EMP-001) reports to Sam Boss (EMP-010) and, secondarily, to Dana
/// (EMP-020); Pat (EMP-002) reports to Jane.
HierarchyGraph sampleGraph() => HierarchyGraph.fromJson({
  'stats': {'max_depth': 1, 'primary_edges': 2},
  'nodes': [
    nodeJson(
      'EMP-010',
      'Sam Boss',
      relation: 'manager',
      depth: -1,
      direct: 1,
      total: 2,
    ),
    nodeJson(
      'EMP-020',
      'Dana Lead',
      relation: 'manager',
      depth: -1,
      direct: 1,
      total: 2,
    ),
    nodeJson(
      'EMP-001',
      'Jane Doe',
      relation: 'self',
      focus: true,
      direct: 1,
      total: 1,
    ),
    nodeJson('EMP-002', 'Pat Roe', depth: 1),
  ],
  'edges': [
    edgeJson('EMP-010', 'EMP-001'),
    edgeJson('EMP-020', 'EMP-001', primary: false),
    edgeJson('EMP-001', 'EMP-002'),
  ],
});

Map<String, dynamic> _paged(List<Map<String, dynamic>> results) => {
  'count': results.length,
  'next': null,
  'results': results,
};

HierarchyUtils sampleUtils() => HierarchyUtils.fromJson({
  'companies': [
    {'id': 1, 'name': 'Acme'},
  ],
  'locations': _paged([
    {'id': 5, 'name': 'Factory', 'location_code': 'F1'},
  ]),
  'departments': _paged([
    {
      'id': 7,
      'name': 'Kitchen',
      'department_code': 'K',
      'location__name': 'Factory',
    },
  ]),
  'designations': _paged([
    {'id': 9, 'title': 'Cook', 'designation_code': 'CK'},
  ]),
  'employees': _paged([
    {
      'employee_id': 'EMP-001',
      'employee_first_name': 'Jane',
      'employee_middle_name': '',
      'employee_last_name': 'Doe',
      'employee_department__name': 'Kitchen',
      'employee_designation__title': 'Cook',
    },
    {
      'employee_id': 'EMP-010',
      'employee_first_name': 'Sam',
      'employee_middle_name': '',
      'employee_last_name': 'Boss',
      'employee_department__name': 'Kitchen',
      'employee_designation__title': 'Head Chef',
    },
  ]),
});

HierarchyAnalytics sampleAnalytics() => HierarchyAnalytics.fromJson({
  'total_reporting_lines': 12,
  'total_employees': 10,
  'total_managers': 3,
  'hierarchy_levels': {'1': 9, '2': 3},
  'employees_without_manager': 1,
  'employees_without_any_reporting_line': 4,
  'managers_with_most_subordinates': [
    {
      'manager__employee_id': 'EMP-010',
      'manager__employee_first_name': 'Sam',
      'manager__employee_last_name': 'Boss',
      'subordinate_count': 5,
    },
  ],
  'average_span_of_control': 3.5,
  'max_span_of_control': 5,
  'min_span_of_control': 2,
  'max_hierarchy_level': 2,
  'min_hierarchy_level': 1,
  'primary_lines': 9,
  'secondary_lines': 3,
});

Map<String, dynamic> _section(
  List<Object> rows, {
  int? count,
  int page = 1,
  int pageSize = 10,
  int? totalPages,
}) => {
  'count': count ?? rows.length,
  'page': page,
  'page_size': pageSize,
  'total_pages': totalPages ?? (rows.isEmpty ? 0 : 1),
  'results': rows,
};

/// 25 people with no line (three pages of ten), one line under a leaver, nothing
/// else; no loops.
HierarchyIntegrity sampleIntegrity({
  int unassignedPage = 1,
  int pageSize = 10,
}) {
  final start = (unassignedPage - 1) * pageSize;
  final rows = [
    for (var i = start; i < start + pageSize && i < 45; i++)
      {
        'employee_id': 'EMP-${100 + i}',
        'employee_name': 'Person ${100 + i}',
        'department': 'Kitchen',
        'designation': 'Cook',
      },
  ];
  return HierarchyIntegrity.fromJson({
    'issue_count': 46,
    'employees_without_reporting_line': _section(
      rows,
      count: 45,
      page: unassignedPage,
      pageSize: pageSize,
      totalPages: (45 / pageSize).ceil(),
    ),
    'lines_managed_by_inactive_employees': _section([
      {
        'employee_id': 'EMP-001',
        'employee_name': 'Jane Doe',
        'manager_id': 'EMP-030',
        'manager_name': 'Lee Gone',
        'manager_status': 'Resigned',
      },
    ]),
    'managers_without_reporting_lines': _section(const []),
    'duplicate_active_levels': _section(const []),
    'self_reporting': _section(const []),
    'cycles': const [],
  });
}

/// An in-memory `employee-hierarchy` backend that records what it was asked.
class FakeEmployeeHierarchyRepository extends Fake
    implements EmployeeHierarchyRepository {
  List<HierarchyLine> lines = [
    HierarchyLine.fromJson(lineJson()),
    HierarchyLine.fromJson(
      lineJson(
        id: 2,
        employee: 'EMP-002',
        name: 'Pat Roe',
        manager: 'EMP-001',
        managerName: 'Jane Doe',
      ),
    ),
  ];
  HierarchyGraph graph = sampleGraph();
  HierarchyAnalytics analytics = sampleAnalytics();
  Object? failure;

  final List<Map<String, dynamic>> lineRequests = [];
  final List<Map<String, dynamic>> graphRequests = [];
  final List<Map<String, dynamic>> integrityRequests = [];
  final List<Map<String, dynamic>> scopedRequests = [];
  final List<Map<String, dynamic>> created = [];
  final List<({int id, Map<String, dynamic> data})> updated = [];
  final List<int> deleted = [];
  final List<int> deactivated = [];
  final List<List<Map<String, dynamic>>> bulk = [];
  final List<({String from, String? to})> reassigned = [];

  void _maybeFail() {
    final error = failure;
    if (error != null) throw error;
  }

  @override
  Future<HierarchyUtils> fetchStaticUtils() async =>
      HierarchyUtils(companies: sampleUtils().companies);

  @override
  Future<HierarchyUtils> fetchScopedUtils({
    required int companyId,
    List<int> locationIds = const [],
    List<int> departmentIds = const [],
    String? locationSearch,
    String? departmentSearch,
    String? designationSearch,
    String? employeeSearch,
    Map<String, dynamic>? pageParams,
  }) async {
    scopedRequests.add({
      'company': companyId,
      'locations': locationIds,
      'departments': departmentIds,
      'employeeSearch': employeeSearch,
    });
    return sampleUtils();
  }

  @override
  Future<HierarchyLinesPage> fetchLines({
    required int companyId,
    int? locationId,
    int? departmentId,
    int? designationId,
    String? employeeId,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) async {
    lineRequests.add({
      'company': companyId,
      'location': locationId,
      'department': departmentId,
      'designation': designationId,
      'employee': employeeId,
      'search': search,
      'page': page,
      'pageSize': pageSize,
    });
    _maybeFail();
    return EmployeePage(
      results: lines,
      page: EmployeePageInfo(
        count: lines.length,
        totalPages: 1,
        currentPage: page ?? 1,
        pageSize: pageSize,
      ),
    );
  }

  @override
  Future<HierarchyLine> createLine(Map<String, dynamic> data) async {
    _maybeFail();
    created.add(data);
    return lines.first;
  }

  @override
  Future<HierarchyLine> updateLine(int id, Map<String, dynamic> data) async {
    _maybeFail();
    updated.add((id: id, data: data));
    return lines.first;
  }

  @override
  Future<void> deleteLine(int id) async {
    _maybeFail();
    deleted.add(id);
  }

  @override
  Future<String?> deactivateLine(int id) async {
    _maybeFail();
    deactivated.add(id);
    return 'Reporting line deactivated successfully.';
  }

  @override
  Future<String?> bulkAssign(List<Map<String, dynamic>> assignments) async {
    _maybeFail();
    bulk.add(assignments);
    return '${assignments.length} reporting line(s) created, 0 updated.';
  }

  @override
  Future<String?> reassignManager({
    required String fromManagerId,
    String? toManagerId,
  }) async {
    _maybeFail();
    reassigned.add((from: fromManagerId, to: toManagerId));
    return '1 reporting line(s) moved.';
  }

  @override
  Future<HierarchyGraph> fetchGraph({
    required int companyId,
    int? locationId,
    int? departmentId,
    String? employeeId,
    HierarchyDirection direction = HierarchyDirection.both,
    int? depth,
    bool includeInactive = false,
  }) async {
    graphRequests.add({
      'company': companyId,
      'location': locationId,
      'department': departmentId,
      'employee': employeeId,
      'direction': direction.apiValue,
      'depth': depth,
      'inactive': includeInactive,
    });
    _maybeFail();
    return graph;
  }

  @override
  Future<HierarchyAnalytics> fetchAnalytics({required int companyId}) async {
    _maybeFail();
    return analytics;
  }

  @override
  Future<HierarchyIntegrity> fetchIntegrity({
    required int companyId,
    int pageSize = 20,
    Map<HierarchyIssueKind, int> pages = const {},
    CancelToken? cancelToken,
  }) async {
    integrityRequests.add({
      'pageSize': pageSize,
      'pages': {for (final e in pages.entries) e.key.key: e.value},
    });
    _maybeFail();
    return sampleIntegrity(
      unassignedPage: pages[HierarchyIssueKind.employeesWithoutLine] ?? 1,
      pageSize: pageSize,
    );
  }

  @override
  Future<AuditHistoryByIdResponse<EmployeeHistoryByIdData>> fetchHistoryById(
    String id,
  ) async => throw ApiException(statusCode: 404, message: 'No history');
}
