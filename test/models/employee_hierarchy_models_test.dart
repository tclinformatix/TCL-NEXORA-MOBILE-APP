import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/employee/employee_hierarchy_models.dart';

import '../helpers/hierarchy_fixtures.dart';

void main() {
  group('HierarchyLine', () {
    test('reads a reporting line', () {
      final line = HierarchyLine.fromJson(lineJson());
      expect(line.id, 1);
      expect(line.employeeId, 'EMP-001');
      expect(line.managerId, 'EMP-010');
      expect(line.hierarchyLevel, 1);
      expect(line.isPrimary, isTrue);
      expect(line.effectiveFrom, DateTime(2026, 1, 1));
      expect(line.effectiveTo, isNull);
      expect(line.summary, 'Jane Doe → Sam Boss');
    });

    test('a line with no manager says so', () {
      final line = HierarchyLine.fromJson(
        lineJson(manager: null, managerName: null),
      );
      expect(line.hasManager, isFalse);
      expect(line.summary, 'Jane Doe → no manager');
    });

    test('a missing name falls back to the ID', () {
      final line = HierarchyLine.fromJson(lineJson(name: ''));
      expect(line.displayName, 'EMP-001');
    });
  });

  group('HierarchyGraph', () {
    final graph = sampleGraph();

    test('reads nodes, edges and stats', () {
      expect(graph.nodeCount, 4);
      expect(graph.edgeCount, 3);
      expect(graph.maxDepth, 1);
      expect(graph.nodeById('EMP-001')?.relation, HierarchyRelation.self);
      expect(graph.edges.where((e) => !e.isPrimary).length, 1);
    });

    test('lists the managers nearest first and the direct reports', () {
      expect(graph.managers.map((n) => n.id), ['EMP-010', 'EMP-020']);
      expect(graph.directReportsOfFocus.map((n) => n.id), ['EMP-002']);
    });

    test('an empty answer is an empty graph', () {
      expect(HierarchyGraph.fromJson(const {}).isEmpty, isTrue);
    });

    test('a person who has left is inactive; one on leave is not', () {
      expect(
        HierarchyGraphNode.fromJson(
          nodeJson('A', 'A', status: 'Resigned'),
        ).isInactive,
        isTrue,
      );
      expect(
        HierarchyGraphNode.fromJson(
          nodeJson('A', 'A', status: 'Active'),
        ).isInactive,
        isFalse,
      );
    });
  });

  group('HierarchyUtils', () {
    test('reads the four lists with their departments\' locations', () {
      final utils = sampleUtils();
      expect(utils.companies.single.name, 'Acme');
      expect(utils.locations!.results.single.label, 'Factory - F1');
      expect(utils.departments!.results.single.label, 'Kitchen · Factory');
      expect(utils.employees!.results.first.label, 'EMP-001 - Jane Doe');
    });

    test('the static answer has only companies', () {
      final utils = HierarchyUtils.fromJson({
        'companies': [
          {'id': 2, 'name': 'Beta'},
        ],
      });
      expect(utils.employees, isNull);
      expect(utils.companies.single.id, 2);
    });
  });

  group('HierarchyAnalytics', () {
    test('reads the figures and sorts the levels', () {
      final analytics = sampleAnalytics();
      expect(analytics.totalLines, 12);
      expect(analytics.levels.keys, [1, 2]);
      expect(analytics.averageSpan, 3.5);
      expect(analytics.largestTeams.single.name, 'Sam Boss');
      expect(analytics.employeesWithoutAnyLine, 4);
    });
  });

  group('HierarchyIntegrity', () {
    test('reads each section with its full count and page', () {
      final integrity = sampleIntegrity(unassignedPage: 2);
      expect(integrity.issueCount, 26);
      final unassigned = integrity.section(
        HierarchyIssueKind.employeesWithoutLine,
      );
      expect(unassigned.count, 25);
      expect(unassigned.page, 2);
      expect(unassigned.totalPages, 3);
      expect(unassigned.rows.length, 10);
      expect(unassigned.rows.first.employeeId, 'EMP-110');
      final inactive = integrity.section(HierarchyIssueKind.inactiveManagers);
      expect(inactive.rows.single.managerStatus, 'Resigned');
      expect(integrity.cycles, isEmpty);
    });

    test('a self-reporting row is a bare employee ID', () {
      final row = HierarchyIssueRow.fromJson('EMP-9');
      expect(row.employeeId, 'EMP-9');
      expect(row.employeeName, isNull);
    });

    test('reads loops', () {
      final integrity = HierarchyIntegrity.fromJson({
        'issue_count': 1,
        'cycles': [
          ['A', 'B', 'A'],
        ],
      });
      expect(integrity.cycles.single, ['A', 'B', 'A']);
      expect(integrity.section(HierarchyIssueKind.selfReporting).rows, isEmpty);
    });
  });
}
