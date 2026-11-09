import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/screens/payroll/utils/bank_advice_preview_paper.dart';

Future<void> _paper(
  WidgetTester tester,
  List<Map<String, dynamic>> blocks, {
  List<String> unknown = const [],
  bool empty = false,
}) async {
  tester.view.physicalSize = const Size(900, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: BankAdvicePreviewPaper(
            blocks: blocks,
            accent: const Color(0xFF1F4E79),
            bodyFontSize: 10,
            unknownPlaceholders: unknown,
            showEmptyHint: empty,
          ),
        ),
      ),
    ),
  );
}

Map<String, dynamic> _schedule({
  bool showTotals = true,
  bool withTotalColumn = true,
  List<List<String>>? rows,
  List<Map<String, dynamic>>? groups,
}) => {
  'type': 'schedule_table',
  'heading': 'Schedule of Salary Disbursement',
  'columns': ['serial', 'employee_name', 'account_number', 'amount'],
  'headings': ['S/L', 'Name of the Employee', 'A/C Number', 'Amount (Tk.)'],
  'weights': [22, 140, 96, 70],
  'show_totals': showTotals,
  'group_by_location': groups != null,
  'rows':
      rows ??
      [
        ['1', 'Ada Lovelace', '1234567890', '40,000.00'],
        ['2', 'Alan Turing', '0987654321', '80,000.00'],
      ],
  'total_display': '1,20,000.00',
  'total_column': withTotalColumn ? 'Amount (Tk.)' : null,
  'groups': ?groups,
};

void main() {
  group('BankAdvicePreviewPaper', () {
    testWidgets('draws the reference and date either side of the page', (
      tester,
    ) async {
      await _paper(tester, [
        {
          'type': 'ref_date',
          'show_ref': true,
          'ref_label': 'Ref',
          'show_date': true,
          'date_label': 'Date',
          'reference': 'ADV/2026/0001',
          'date': '05 Nov 2026',
        },
      ]);
      expect(find.text('Ref: ADV/2026/0001'), findsOneWidget);
      expect(find.text('Date: 05 Nov 2026'), findsOneWidget);
    });

    testWidgets('hides what the block switches off', (tester) async {
      await _paper(tester, [
        {
          'type': 'ref_date',
          'show_ref': false,
          'ref_label': 'Ref',
          'show_date': true,
          'date_label': 'On',
          'reference': 'ADV/2026/0001',
          'date': '05 Nov 2026',
        },
      ]);
      expect(find.textContaining('ADV/2026/0001'), findsNothing);
      expect(find.text('On: 05 Nov 2026'), findsOneWidget);
    });

    testWidgets('the subject is bold and underlined only if asked', (
      tester,
    ) async {
      await _paper(tester, [
        {'type': 'subject', 'rendered': 'Salary', 'underline': true},
        {'type': 'subject', 'rendered': 'Plain', 'underline': false},
      ]);

      TextDecoration? of(String text) =>
          tester.widget<Text>(find.text(text)).style?.decoration;
      expect(of('Subject: Salary'), TextDecoration.underline);
      expect(of('Subject: Plain'), TextDecoration.none);
    });

    testWidgets('prose keeps its paragraphs and bold markers', (tester) async {
      await _paper(tester, [
        {'type': 'recipient', 'rendered': 'The Manager\n\nCity Bank'},
        {'type': 'body', 'rendered': 'Please **credit** the accounts.'},
        {'type': 'enclosure', 'rendered': 'Enclosure: schedule'},
        {'type': 'salutation', 'rendered': 'Dear Sir,'},
      ]);
      expect(find.text('The Manager'), findsOneWidget);
      expect(find.text('City Bank'), findsOneWidget);
      expect(find.textContaining('Please', findRichText: true), findsOneWidget);
      expect(find.text('Enclosure: schedule'), findsOneWidget);
      expect(find.text('Dear Sir,'), findsOneWidget);
    });

    testWidgets('the schedule has its heading, columns, rows and total', (
      tester,
    ) async {
      await _paper(tester, [_schedule()]);

      expect(find.text('SCHEDULE OF SALARY DISBURSEMENT'), findsOneWidget);
      for (final heading in [
        'S/L',
        'Name of the Employee',
        'A/C Number',
        'Amount (Tk.)',
      ]) {
        expect(find.text(heading), findsOneWidget, reason: heading);
      }
      expect(find.text('Ada Lovelace'), findsOneWidget);
      expect(find.text('0987654321'), findsOneWidget);
      expect(find.text('80,000.00'), findsOneWidget);
      // The total sits under the amount column, with its label beside it.
      expect(find.text('1,20,000.00'), findsOneWidget);
      expect(find.text('Total'), findsOneWidget);
    });

    testWidgets('money is right-aligned and names left-aligned', (
      tester,
    ) async {
      await _paper(tester, [_schedule()]);
      expect(
        tester.widget<Text>(find.text('80,000.00')).textAlign,
        TextAlign.right,
      );
      expect(
        tester.widget<Text>(find.text('Alan Turing')).textAlign,
        TextAlign.left,
      );
    });

    testWidgets('no total row when the author switched it off', (tester) async {
      await _paper(tester, [_schedule(showTotals: false)]);
      expect(find.text('1,20,000.00'), findsNothing);
      expect(find.text('Total'), findsNothing);
    });

    testWidgets('nothing to total when the amount column was dropped', (
      tester,
    ) async {
      await _paper(tester, [_schedule(withTotalColumn: false)]);
      expect(find.text('1,20,000.00'), findsNothing);
    });

    testWidgets('an empty schedule says so', (tester) async {
      await _paper(tester, [_schedule(rows: [])]);
      expect(find.text('No employees on this schedule.'), findsOneWidget);
      expect(find.text('Total'), findsNothing);
    });

    testWidgets('grouped by location: a table and subtotal each, then a '
        'grand total', (tester) async {
      await _paper(tester, [
        _schedule(
          groups: [
            {
              'location': 'Head Office',
              'rows': [
                ['1', 'Ada Lovelace', '1234567890', '40,000.00'],
              ],
              'subtotal': '40,000.00',
            },
            {
              'location': 'Plant 2',
              'rows': [
                ['2', 'Alan Turing', '0987654321', '80,000.00'],
              ],
              'subtotal': '80,000.00',
            },
          ],
        ),
      ]);

      expect(find.text('Head Office'), findsOneWidget);
      expect(find.text('Plant 2'), findsOneWidget);
      // A subtotal under each location's amounts.
      expect(find.text('40,000.00'), findsNWidgets(2));
      expect(find.text('80,000.00'), findsNWidgets(2));
      expect(find.text('Grand Total: 1,20,000.00'), findsOneWidget);
    });

    testWidgets('totals show the count when asked', (tester) async {
      await _paper(tester, [
        {
          'type': 'totals',
          'label': 'Net Total',
          'show_employee_count': true,
          'total': '1,20,000.00',
          'employee_count': 2,
        },
      ]);
      expect(find.text('Number of Employees'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('Net Total'), findsOneWidget);
      expect(find.text('1,20,000.00'), findsOneWidget);
    });

    testWidgets('the amount in words is drawn, and absent when empty', (
      tester,
    ) async {
      await _paper(tester, [
        {'type': 'amount_in_words', 'label': 'In words', 'words': 'One lakh'},
      ]);
      expect(find.text('In words: One lakh'), findsOneWidget);

      await _paper(tester, [
        {'type': 'amount_in_words', 'label': 'In words', 'words': ''},
      ]);
      expect(find.textContaining('In words'), findsNothing);
    });

    testWidgets('the signature block leaves room, with a rule if asked', (
      tester,
    ) async {
      Future<void> signature(bool rule) => _paper(tester, [
        {
          'type': 'signatory_block',
          'show_rule': rule,
          'closing_rendered': 'Thanking you,',
          'company_rendered': 'Yours faithfully,',
          'name_rendered': 'Grace Hopper',
          'designation_rendered': 'Managing Director',
        },
      ]);

      await signature(true);
      expect(find.text('Thanking you,'), findsOneWidget);
      expect(find.text('Yours faithfully,'), findsOneWidget);
      expect(find.text('Grace Hopper'), findsOneWidget);
      expect(find.text('Managing Director'), findsOneWidget);
      BoxDecoration ruleOf() =>
          tester
                  .widget<Container>(
                    find
                        .ancestor(
                          of: find.text('Grace Hopper'),
                          matching: find.byType(Container),
                        )
                        .first,
                  )
                  .decoration!
              as BoxDecoration;
      expect(ruleOf().border, isNotNull);

      await signature(false);
      expect(ruleOf().border, isNull);
    });

    testWidgets('a note and a spacer', (tester) async {
      await _paper(tester, [
        {'type': 'note', 'rendered': 'Mind the date'},
        {'type': 'spacer', 'height': 40},
      ]);
      expect(find.text('Mind the date'), findsOneWidget);
      expect(
        tester
            .widgetList<SizedBox>(find.byType(SizedBox))
            .where((box) => box.height == 40),
        isNotEmpty,
      );
    });

    testWidgets('a block the server has not rendered yet is a stub', (
      tester,
    ) async {
      await _paper(tester, [
        {'type': 'body', '__pending': true},
      ]);
      expect(find.text('Rendering…'), findsOneWidget);
    });

    testWidgets('an unknown placeholder warns above the page', (tester) async {
      await _paper(tester, [], unknown: ['nope']);
      expect(find.textContaining('Unknown placeholders'), findsOneWidget);
      expect(find.text('{{nope}}'), findsOneWidget);
    });

    testWidgets('a layout with no blocks explains the built-in letter', (
      tester,
    ) async {
      await _paper(tester, [], empty: true);
      expect(find.textContaining('built-in reference letter'), findsOneWidget);
    });

    testWidgets('is laid out at A4 width', (tester) async {
      await _paper(tester, []);
      expect(tester.getSize(find.byType(BankAdvicePreviewPaper)).width, 595);
    });
  });
}
