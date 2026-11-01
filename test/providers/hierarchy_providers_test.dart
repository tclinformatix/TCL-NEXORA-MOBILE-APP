import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/employee/employee_hierarchy_models.dart';
import 'package:nexora/providers/employeeProviders/employee_reporting_provider.dart';
import 'package:nexora/providers/employeeProviders/hierarchy_insights_provider.dart';
import 'package:nexora/providers/employeeProviders/hierarchy_lines_provider.dart';
import 'package:nexora/providers/employeeProviders/hierarchy_org_chart_provider.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:toastification/toastification.dart';

import '../helpers/hierarchy_fixtures.dart';

Future<void> _withToasts(WidgetTester tester) => tester.pumpWidget(
  const ToastificationWrapper(child: MaterialApp(home: SizedBox())),
);

Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  group('HierarchyLinesProvider', () {
    late FakeEmployeeHierarchyRepository repo;
    late HierarchyLinesProvider provider;

    setUp(() {
      repo = FakeEmployeeHierarchyRepository();
      provider = HierarchyLinesProvider(repository: repo);
    });

    test('loads the first company\'s lines and the filter lists', () async {
      await provider.fetchUtils();
      expect(provider.selectedCompanyId, 1);
      expect(provider.lines.length, 2);
      expect(provider.listStatus, DataUiStatus.loaded);
      expect(repo.lineRequests.single['company'], 1);
      expect(provider.locations.single.name, 'Factory');
      expect(provider.employees.length, 2);
    });

    test('a location narrows the list and drops the department', () async {
      await provider.fetchUtils();
      await provider.selectDepartment(7);
      await provider.selectLocation(5);
      expect(provider.selectedDepartmentId, isNull);
      expect(repo.lineRequests.last['location'], 5);
      expect(repo.lineRequests.last['department'], isNull);
      expect(repo.lineRequests.last['page'], 1);
      expect(repo.scopedRequests.last['locations'], [5]);
    });

    test('searching goes back to the first page', () async {
      await provider.fetchUtils();
      await provider.handleSearch(' jane ');
      expect(repo.lineRequests.last['search'], 'jane');
      expect(repo.lineRequests.last['page'], 1);
      expect(provider.hasActiveFilters, isTrue);
    });

    test('an empty answer is the empty state', () async {
      repo.lines = [];
      await provider.fetchUtils();
      expect(provider.listStatus, DataUiStatus.empty);
    });

    test('a failed list is an error with the backend\'s words', () async {
      repo.failure = ApiException(
        statusCode: 400,
        message: 'Company is closed',
      );
      await provider.fetchUtils();
      expect(provider.listStatus, DataUiStatus.error);
      expect(provider.listError, 'Company is closed');
    });

    test('resetting the filters goes back to the first company', () async {
      await provider.fetchUtils();
      await provider.selectEmployee('EMP-001');
      await provider.resetFilters();
      expect(provider.selectedEmployeeId, isNull);
      expect(repo.lineRequests.last['employee'], isNull);
    });

    testWidgets('deactivating retires the line and reloads', (tester) async {
      await _withToasts(tester);
      await provider.fetchUtils();
      final before = repo.lineRequests.length;
      final ok = await provider.deactivateLine(provider.lines.first);
      expect(ok, isTrue);
      expect(repo.deactivated, [1]);
      expect(repo.lineRequests.length, before + 1);
      await _settleToasts(tester);
    });

    testWidgets('a refused create is reported and nothing reloads', (
      tester,
    ) async {
      await _withToasts(tester);
      await provider.fetchUtils();
      repo.failure = ApiException(
        statusCode: 400,
        message: 'Would create a loop',
      );
      final before = repo.lineRequests.length;
      final ok = await provider.createLine({'employee': 'EMP-001'});
      expect(ok, isFalse);
      expect(repo.lineRequests.length, before);
      await _settleToasts(tester);
    });

    testWidgets('bulk assign and reassign reach the backend', (tester) async {
      await _withToasts(tester);
      await provider.fetchUtils();
      await provider.bulkAssign([
        {
          'employee_id': 'EMP-001',
          'manager_id': 'EMP-010',
          'hierarchy_level': 1,
          'is_primary': true,
        },
      ]);
      await provider.reassignManager(
        fromManagerId: 'EMP-010',
        toManagerId: null,
      );
      expect(repo.bulk.single.single['employee_id'], 'EMP-001');
      expect(repo.reassigned.single, (from: 'EMP-010', to: null));
      await _settleToasts(tester);
    });
  });

  group('HierarchyOrgChartProvider', () {
    late FakeEmployeeHierarchyRepository repo;
    late HierarchyOrgChartProvider provider;

    setUp(() {
      repo = FakeEmployeeHierarchyRepository();
      provider = HierarchyOrgChartProvider(repository: repo);
    });

    test('draws the whole company on first load', () async {
      await provider.fetchUtils();
      expect(provider.graphStatus, DataUiStatus.loaded);
      expect(provider.graph.nodeCount, 4);
      expect(repo.graphRequests.single['employee'], isNull);
      expect(provider.scopeLabel, 'Whole company');
    });

    test('a department slices the whole-company chart', () async {
      await provider.fetchUtils();
      await provider.selectDepartment(7);
      expect(repo.graphRequests.last['department'], 7);
      expect(provider.scopeLabel, 'Kitchen department');
    });

    test('a focused chart ignores location and department', () async {
      await provider.fetchUtils();
      await provider.selectLocation(5);
      await provider.focusOn('EMP-001', name: 'Jane Doe');
      final request = repo.graphRequests.last;
      expect(request['employee'], 'EMP-001');
      expect(request['location'], isNull);
      expect(request['department'], isNull);
      expect(provider.employees.first.employeeId, 'EMP-001');
      expect(provider.scopeLabel, 'Focused on Jane Doe');
    });

    test('direction and depth only reload a focused chart', () async {
      await provider.fetchUtils();
      final before = repo.graphRequests.length;
      await provider.setDirection(HierarchyDirection.up);
      expect(repo.graphRequests.length, before);
      await provider.focusOn('EMP-001');
      await provider.setDirection(HierarchyDirection.down);
      await provider.setDepth(2);
      expect(repo.graphRequests.last['direction'], 'down');
      expect(repo.graphRequests.last['depth'], 2);
    });

    test('collapsing a branch is undone by a new graph', () async {
      await provider.fetchUtils();
      provider.toggleCollapse('EMP-010');
      expect(provider.collapsed, {'EMP-010'});
      await provider.setIncludeInactive(true);
      expect(provider.collapsed, isEmpty);
      expect(repo.graphRequests.last['inactive'], isTrue);
    });

    test('changing company clears the focus', () async {
      await provider.fetchUtils();
      await provider.focusOn('EMP-001');
      await provider.selectCompany(null);
      expect(provider.isFocused, isFalse);
      expect(provider.graphStatus, DataUiStatus.initial);
    });

    test('the orientation flips and is kept', () async {
      await provider.fetchUtils();
      provider.setOrientation(provider.orientation.flipped);
      expect(provider.orientation, HierarchyChartOrientation.horizontal);
    });

    test('an empty graph is the empty state; a failure is an error', () async {
      repo.graph = HierarchyGraph.empty;
      await provider.fetchUtils();
      expect(provider.graphStatus, DataUiStatus.empty);
      repo.failure = ApiException(statusCode: 400, message: 'Nope');
      await provider.loadGraph();
      expect(provider.graphStatus, DataUiStatus.error);
      expect(provider.graphError, 'Nope');
    });
  });

  group('EmployeeReportingProvider', () {
    test('reads the chart of its own employee', () async {
      final repo = FakeEmployeeHierarchyRepository();
      final provider = EmployeeReportingProvider(
        repository: repo,
        companyId: 3,
        employeeId: 'EMP-001',
      );
      await provider.load();
      expect(repo.graphRequests.single['company'], 3);
      expect(repo.graphRequests.single['employee'], 'EMP-001');
      await provider.load();
      expect(repo.graphRequests.length, 2);
      provider.dispose();
    });
  });

  group('HierarchyInsightsProvider', () {
    late FakeEmployeeHierarchyRepository repo;
    late HierarchyInsightsProvider provider;

    setUp(() {
      repo = FakeEmployeeHierarchyRepository();
      provider = HierarchyInsightsProvider(repository: repo);
    });

    // The permission check needs a context; the reports only ask for the
    // company, so bypass it by loading directly.
    Future<void> load() async {
      await provider.selectCompany(1);
      await provider.fetchAnalytics();
      await provider.fetchIntegrity();
    }

    test('reads the analytics and the integrity check', () async {
      await load();
      expect(provider.analytics?.totalLines, 12);
      expect(provider.issueCount, 26);
      expect(provider.totalPagesOf(HierarchyIssueKind.employeesWithoutLine), 2);
    });

    test('paging one section asks for its page and keeps the others', () async {
      await load();
      await provider.goToNextPage(HierarchyIssueKind.employeesWithoutLine);
      final request = repo.integrityRequests.last;
      expect((request['pages'] as Map)['employees_without_reporting_line'], 2);
      expect(provider.pageOf(HierarchyIssueKind.employeesWithoutLine), 2);
      expect(
        provider
            .sectionOf(HierarchyIssueKind.employeesWithoutLine)
            .rows
            .first
            .employeeId,
        'EMP-120',
      );
      expect(provider.loadingSection, isNull);
    });

    test('a page past the ends is refused without asking', () async {
      await load();
      final before = repo.integrityRequests.length;
      await provider.goToPage(HierarchyIssueKind.employeesWithoutLine, 9);
      await provider.goToPreviousPage(HierarchyIssueKind.employeesWithoutLine);
      expect(repo.integrityRequests.length, before);
    });

    test('a new page size puts every section on its first page', () async {
      await load();
      await provider.goToLastPage(HierarchyIssueKind.employeesWithoutLine);
      await provider.changePageSize(
        HierarchyIssueKind.employeesWithoutLine,
        50,
      );
      expect(provider.pageSize, 50);
      expect(repo.integrityRequests.last['pageSize'], 50);
      expect(provider.pageOf(HierarchyIssueKind.employeesWithoutLine), 1);
    });

    test('switching company clears the reports', () async {
      await load();
      await provider.selectCompany(null);
      expect(provider.analytics, isNull);
      expect(provider.integrity, isNull);
    });

    test('a failing integrity check does not blank the analytics', () async {
      await load();
      repo.failure = ApiException(statusCode: 400, message: 'Slow down');
      await provider.fetchIntegrity();
      expect(provider.integrityStatus, DataUiStatus.error);
      expect(provider.analytics, isNotNull);
      expect(provider.analyticsStatus, DataUiStatus.loaded);
    });
  });
}
