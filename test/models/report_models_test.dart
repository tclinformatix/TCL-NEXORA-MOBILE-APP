import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/reports/report_models.dart';

void main() {
  test('parses every supported preview section kind defensively', () {
    final preview = ReportPreviewResponse.fromJson({
      'report': 'Leave Register',
      'company_name': 'Example Company',
      'sub_title': 'October 2026',
      'file_name': 'leave-register',
      'sections': [
        {
          'kind': 'cards',
          'header': 'Summary',
          'items': [
            {'label': 'Requests', 'value': 2, 'color': 'primary', 'fmt': 'int'},
          ],
        },
        {
          'kind': 'info',
          'header': 'Parameters',
          'data': {'Company': 'Example Company'},
        },
        {
          'kind': 'breakdown',
          'header': 'By Status',
          'rows': [
            {'name': 'Pending', 'days': 4},
          ],
          'columns': [
            {'key': 'name', 'label': 'Status', 'fmt': 'text', 'align': 'left'},
            {'key': 'days', 'label': 'Days', 'fmt': 'int', 'align': 'right'},
          ],
          'chart': {
            'kind': 'donut',
            'label_column': 'name',
            'value_column': 'days',
            'title': 'Days by status',
          },
          'share_column': 'days',
        },
        {
          'kind': 'table',
          'header': 'Requests',
          'columns': [
            {'key': 'days', 'label': 'Days', 'fmt': 'int', 'align': 'right'},
          ],
          'rows': [
            {'days': 4},
          ],
          'totals': {'days': 'sum'},
          'serial': true,
          'grouped': false,
        },
        {'kind': 'note', 'header': 'How to read this', 'text': 'Explanation'},
      ],
      'page': '1',
      'page_size': 20,
      'total_count': 2,
      'total_pages': '3',
      'has_next': true,
    });

    expect(preview.sections.map((section) => section.kind), [
      'cards',
      'info',
      'breakdown',
      'table',
      'note',
    ]);
    expect(preview.sections.first.items.single.value, 2);
    expect(preview.sections[2].chart?.kind, 'donut');
    expect(preview.sections[2].shareColumn, 'days');
    expect(preview.sections[3].totals['days'], 'sum');
    expect(preview.totalPages, 3);
    expect(preview.hasNext, isTrue);
  });

  test('parses mixed string and integer option identifiers', () {
    final utils = ReportUtilsResponse.fromJson({
      'companies': [
        {'id': 1, 'name': 'Tanvir Constructions Limited'},
      ],
      'years': [
        {'id': 2026, 'name': '2026'},
      ],
      'employees': [
        {'id': 'employee-1', 'name': 'Tanvir Ahmed', 'code': 'TCL10001'},
      ],
      'ignored': 'not-a-list',
    });

    expect(utils.optionsBySource['companies']?.single.id, 1);
    expect(
      utils.optionsBySource['companies']?.single.name,
      'Tanvir Constructions Limited',
    );
    expect(utils.optionsBySource['years']?.single.id, 2026);
    expect(
      utils.optionsBySource['employees']?.single.displayName,
      'TCL10001 — Tanvir Ahmed',
    );
    expect(utils.optionsBySource.containsKey('ignored'), isFalse);
  });
}
