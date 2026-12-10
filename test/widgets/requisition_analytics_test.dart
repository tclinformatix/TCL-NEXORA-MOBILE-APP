import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/screens/requisitionManagement/approved_requisition_list_screen.dart';
import 'package:nexora/screens/requisitionManagement/requisition_analytics_modal.dart';
import 'package:nexora/screens/requisitionManagement/requisition_list_screen.dart';
import 'package:nexora/utils/api_endpoints.dart';

import '../helpers/requisition_fixtures.dart';
import '../helpers/requisition_test_app.dart';

const _list = RequisitionListScreen();
const _approved = ApprovedRequisitionListScreen();

const Map<String, dynamic> _noStatistics = {
  'total_count': 0,
  'total_amount': '0',
  'status_breakdown': <String, dynamic>{},
  'priority_breakdown': <String, dynamic>{},
  'po_stats': {
    'raised_for_po': {'count': 0, 'total_amount': '0'},
    'not_raised_for_po': {'count': 0, 'total_amount': '0'},
  },
  'project_breakdown': <dynamic>[],
  'overdue_stats': {
    'count': 0,
    'total_amount': '0',
    'project_breakdown': <dynamic>[],
  },
};

Future<void> _openCategory(
  WidgetTester tester,
  FakeRequisitionApi api,
  Widget home,
  String category,
) async {
  await openRequisitionPage(tester, api, home);
  await tap(tester, find.byTooltip('Requisition Analytics'));
  await tap(tester, find.text(category));
}

void main() {
  group('an empty category says so', () {
    for (final (home, category, message) in [
      (
        _list,
        'Total Requisitions',
        'No requisitions to break down by project.',
      ),
      (_list, 'Total Value', 'No requisition value to break down yet.'),
      (_list, 'Overdue Deliveries', 'Nothing is overdue.'),
      (_list, 'Priority Scale', 'No requisitions to rank by priority.'),
      (
        _approved,
        'PO Fulfillment',
        'No approved requisitions to raise for purchase yet.',
      ),
    ]) {
      testWidgets(category, (tester) async {
        await _openCategory(
          tester,
          FakeRequisitionApi(list: [], statistics: _noStatistics),
          home,
          category,
        );

        expect(find.text(message), findsOneWidget);
        expect(find.byType(AnalyticsDetailListItem), findsNothing);
      });
    }
  });

  group('a category with figures lists them', () {
    for (final (home, category, rows) in [
      (_list, 'Total Requisitions', 1),
      (_list, 'Total Value', 2),
      (_list, 'Overdue Deliveries', 1),
      (_list, 'Priority Scale', 1),
      (_approved, 'PO Fulfillment', 2),
    ]) {
      testWidgets(category, (tester) async {
        await _openCategory(tester, FakeRequisitionApi(), home, category);

        expect(find.byType(AnalyticsDetailListItem), findsNWidgets(rows));
      });
    }
  });

  group('tapping a figure filters the list, and its chip undoes it', () {
    for (final (name, home, category, row, chip, param) in [
      (
        'project',
        _list,
        'Total Requisitions',
        'RMP',
        'Project: RMP',
        'project',
      ),
      ('status', _list, 'Total Value', 'draft', 'Status: Draft', 'status'),
      (
        'overdue project',
        _list,
        'Overdue Deliveries',
        'RMP',
        'Project: RMP',
        'project',
      ),
      (
        'priority',
        _list,
        'Priority Scale',
        'high',
        'Priority: High',
        'priority',
      ),
      (
        'approved project',
        _approved,
        'Total Requisitions',
        'RMP',
        'Project: RMP',
        'project',
      ),
      (
        'approved priority',
        _approved,
        'Priority Scale',
        'high',
        'Priority: High',
        'priority',
      ),
      (
        'raised for PO',
        _approved,
        'PO Fulfillment',
        'po raised',
        'PO: Raised',
        'raised_for_po',
      ),
    ]) {
      testWidgets(name, (tester) async {
        final api = FakeRequisitionApi();
        Map<String, dynamic> query() =>
            api.callsTo(ApiEndpoints.requisitionsFetch).last.query;
        await _openCategory(tester, api, home, category);

        await tap(
          tester,
          find
              .descendant(
                of: find.byType(AnalyticsDetailListItem),
                matching: find.textContaining(
                  RegExp(row, caseSensitive: false),
                ),
              )
              .first,
        );
        expect(query().containsKey(param), isTrue);

        await tap(
          tester,
          find.descendant(
            of: find.ancestor(
              of: find.textContaining(chip),
              matching: find.byType(InputChip),
            ),
            matching: find.byIcon(Icons.close_rounded),
          ),
        );
        expect(query().containsKey(param), isFalse);
        expect(find.byType(InputChip), findsNothing);
      });
    }
  });

  testWidgets('a failed list says why', (tester) async {
    final api = FakeRequisitionApi()
      ..failures[ApiEndpoints.requisitionsFetch] = 'User company not found';
    await openRequisitionPage(tester, api, _list);

    await tap(tester, find.byTooltip('Requisition Analytics'));

    expect(
      find.descendant(
        of: find.byType(RequisitionAnalyticsModal),
        matching: find.text('User company not found'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('closes', (tester) async {
    await openRequisitionPage(tester, FakeRequisitionApi(), _list);
    await tap(tester, find.byTooltip('Requisition Analytics'));

    await tap(tester, find.byTooltip('Close Analytics'));

    expect(find.byType(RequisitionAnalyticsModal), findsNothing);
  });
}
