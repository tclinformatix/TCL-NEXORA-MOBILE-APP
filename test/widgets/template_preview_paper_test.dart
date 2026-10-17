import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/screens/applicationTemplates/utils/template_preview_paper.dart';
import 'package:nexora/screens/applicationTemplates/utils/template_preview_viewport.dart';

Future<void> _paper(
  WidgetTester tester,
  List<Map<String, dynamic>> blocks, {
  List<String> unknown = const [],
  bool emptyHint = false,
  Color accent = const Color(0xFF4F46E5),
  double size = 10,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: TemplatePreviewPaper(
            blocks: blocks,
            accent: accent,
            bodyFontSize: size,
            unknownPlaceholders: unknown,
            showEmptyHint: emptyHint,
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('TemplatePreviewPaper', () {
    testWidgets('letterhead: name, address, and the logo notice', (
      tester,
    ) async {
      await _paper(tester, [
        {
          'type': 'letterhead',
          'show_logo': true,
          'show_address': true,
          'align': 'center',
          'company_name': 'Acme Ltd',
          'company_address': '12 Road',
          'logo_available': false,
        },
      ]);

      expect(find.text('Acme Ltd'), findsOneWidget);
      expect(find.text('12 Road'), findsOneWidget);
      expect(find.text('No logo uploaded for this company'), findsOneWidget);
    });

    testWidgets('letterhead respects its own switches', (tester) async {
      await _paper(tester, [
        {
          'type': 'letterhead',
          'show_logo': false,
          'show_address': false,
          'align': 'left',
          'company_name': 'Acme Ltd',
          'company_address': '12 Road',
        },
      ]);

      expect(find.text('Acme Ltd'), findsOneWidget);
      expect(find.text('12 Road'), findsNothing);
      expect(find.textContaining('logo'), findsNothing);
    });

    testWidgets('a reference line shows the date only when asked', (
      tester,
    ) async {
      await _paper(tester, [
        {
          'type': 'ref_date',
          'show_date': true,
          'reference': 'SA/1/2026',
          'date': '13 Aug',
        },
      ]);
      expect(find.text('Ref: SA/1/2026'), findsOneWidget);
      expect(find.text('Date: 13 Aug'), findsOneWidget);

      await _paper(tester, [
        {
          'type': 'ref_date',
          'show_date': false,
          'reference': 'SA/1/2026',
          'date': '13 Aug',
        },
      ]);
      expect(find.text('Date: 13 Aug'), findsNothing);
    });

    testWidgets('prose splits paragraphs and bolds **marked** text', (
      tester,
    ) async {
      await _paper(tester, [
        {'type': 'body', 'rendered': 'First para\n\nSecond **bold** here'},
      ]);

      expect(find.textContaining('First para'), findsOneWidget);
      final richText = tester
          .widgetList<RichText>(find.byType(RichText))
          .map((r) => r.text)
          .whereType<TextSpan>()
          .toList();
      TextSpan? bold;
      void visit(InlineSpan span) {
        if (span is TextSpan) {
          if (span.text == 'bold') bold = span;
          span.children?.forEach(visit);
        }
      }

      richText.forEach(visit);
      expect(bold, isNotNull);
      expect(bold!.style!.fontWeight, FontWeight.w700);
    });

    testWidgets('prose splitting keeps the text between markers', (
      tester,
    ) async {
      final spans = [
        for (final s in proseSpans('a **b** c **d**'))
          if (s is TextSpan) (s.text, s.style?.fontWeight),
      ];
      expect(spans, [
        ('a ', null),
        ('b', FontWeight.w700),
        (' c ', null),
        ('d', FontWeight.w700),
      ]);
      expect(proseSpans('no markers'), hasLength(1));
    });

    testWidgets('subject and salutation draw their resolved text', (
      tester,
    ) async {
      await _paper(tester, [
        {'type': 'subject', 'rendered': 'Application for Loan'},
        {'type': 'salutation', 'rendered': 'Dear Sir,'},
      ]);
      expect(find.text('Subject: Application for Loan'), findsOneWidget);
      expect(find.text('Dear Sir,'), findsOneWidget);
    });

    testWidgets('request details are a two-column grid of label and value', (
      tester,
    ) async {
      await _paper(tester, [
        {
          'type': 'request_details',
          'rows': [
            {'label': 'Purpose', 'value': 'Medical'},
            {'label': 'Amount', 'value': '5,000.00'},
            {'label': 'Status', 'value': ''},
          ],
        },
      ]);

      expect(find.text('REQUEST DETAILS'), findsOneWidget);
      expect(find.text('Purpose'), findsOneWidget);
      expect(find.text('Medical'), findsOneWidget);
      expect(find.text('5,000.00'), findsOneWidget);
      // An empty value reads as a dash, not as a blank.
      expect(find.text('—'), findsOneWidget);
      // Two to a line.
      expect(
        tester.getTopLeft(find.text('Purpose')).dy,
        tester.getTopLeft(find.text('Amount')).dy,
      );
      expect(
        tester.getTopLeft(find.text('Status')).dy,
        greaterThan(tester.getTopLeft(find.text('Purpose')).dy),
      );
    });

    testWidgets('history table with status and conduct', (tester) async {
      await _paper(tester, [
        {
          'type': 'advance_history',
          'show_status': true,
          'title': 'Previous Advances & Recovery Conduct',
          'rows': [
            {
              'type': 'Advance',
              'date': '02 Mar 2026',
              'amount': '10,000.00',
              'installments': '2',
              'paid': '10,000.00',
              'outstanding': '0.00',
              'status': 'Recovered',
              'conduct': 'Cleared',
            },
          ],
        },
      ]);

      expect(find.text('PREVIOUS ADVANCES & RECOVERY CONDUCT'), findsOneWidget);
      expect(find.text('Conduct'), findsOneWidget);
      expect(find.text('Cleared'), findsOneWidget);
      expect(find.text('10,000.00'), findsNWidgets(2));
    });

    testWidgets('history without status drops those columns; none says so', (
      tester,
    ) async {
      await _paper(tester, [
        {
          'type': 'loan_history',
          'show_status': false,
          'title': 'Loans',
          'rows': [],
        },
      ]);
      expect(find.textContaining('None on record'), findsOneWidget);
      expect(find.text('Conduct'), findsNothing);
    });

    testWidgets('payroll breakdown groups arrive as [label, rows] pairs', (
      tester,
    ) async {
      await _paper(tester, [
        {
          'type': 'payroll_breakdown',
          'title': 'Payroll Breakdown',
          'groups': [
            [
              'Summary',
              [
                {'label': 'Gross Pay', 'value': '45,500.00', 'is_total': true},
                {'label': 'Net Wage', 'value': '40,500.00'},
              ],
            ],
            [
              'Taxes',
              [
                {'label': 'Income Tax', 'value': '2,500.00'},
              ],
            ],
          ],
        },
      ]);

      expect(find.text('PAYROLL BREAKDOWN'), findsOneWidget);
      expect(find.text('Summary'), findsOneWidget);
      expect(find.text('Taxes'), findsOneWidget);
      expect(find.text('Gross Pay:'), findsOneWidget);
      expect(find.text('45,500.00'), findsOneWidget);
      expect(find.text('Income Tax:'), findsOneWidget);
    });

    testWidgets('a payroll breakdown with nothing in it says so', (
      tester,
    ) async {
      await _paper(tester, [
        {
          'type': 'payroll_breakdown',
          'title': 'Payroll Breakdown',
          'groups': [],
        },
      ]);
      expect(find.text('No payroll figures to show.'), findsOneWidget);
    });

    testWidgets('approval boxes show status, name and comments', (
      tester,
    ) async {
      await _paper(tester, [
        {
          'type': 'signatories',
          'boxes': [
            {
              'status': 'Approved',
              'full_name': 'Rafiq Hasan',
              'designation_title': 'Line Manager',
              'department_name': 'SQA',
              'action_at': '11 Aug 2026',
              'comments': 'OK',
            },
            {'status': 'Pending', 'full_name': 'Nadia Karim'},
          ],
        },
      ]);

      expect(find.text('APPROVALS'), findsOneWidget);
      expect(find.text('Approved'), findsOneWidget);
      expect(find.text('Pending'), findsOneWidget);
      expect(find.text('Rafiq Hasan'), findsOneWidget);
      expect(find.text('Line Manager'), findsOneWidget);
      expect(find.text('“OK”'), findsOneWidget);
    });

    testWidgets('no approval layers says so', (tester) async {
      await _paper(tester, [
        {'type': 'signatories', 'boxes': []},
      ]);
      expect(find.text('No approval layers to show.'), findsOneWidget);
    });

    testWidgets('applicant signature, declaration, note and spacer', (
      tester,
    ) async {
      await _paper(tester, [
        {'type': 'declaration', 'rendered': 'I declare it.'},
        {'type': 'note', 'rendered': 'Keep a copy.'},
        {'type': 'spacer', 'height': 40},
        {
          'type': 'applicant_signature',
          'name': 'A. Person',
          'employee_id': 'TCL1',
          'label': 'Signature of Applicant',
        },
      ]);

      expect(find.text('DECLARATION'), findsOneWidget);
      expect(find.text('I declare it.'), findsOneWidget);
      expect(find.text('Keep a copy.'), findsOneWidget);
      expect(find.text('A. Person'), findsOneWidget);
      expect(find.text('TCL1 · Signature of Applicant'), findsOneWidget);
      final spacer = tester
          .widgetList<SizedBox>(find.byType(SizedBox))
          .where((box) => box.height == 40);
      expect(spacer, isNotEmpty);
    });

    testWidgets('a block the server has not rendered yet is a stub', (
      tester,
    ) async {
      await _paper(tester, [
        {'type': 'note', '__pending': true},
      ]);
      expect(find.text('Rendering…'), findsOneWidget);
    });

    testWidgets('an unknown block type draws nothing and does not throw', (
      tester,
    ) async {
      await _paper(tester, [
        {'type': 'from_the_future'},
      ]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('unknown placeholders are called out above the page', (
      tester,
    ) async {
      await _paper(tester, [], unknown: ['nope', 'nada']);
      expect(find.textContaining('Unknown placeholders'), findsOneWidget);
      expect(find.text('{{nope}}  {{nada}}'), findsOneWidget);
    });

    testWidgets('an empty template explains the built-in layout', (
      tester,
    ) async {
      await _paper(tester, [], emptyHint: true);
      expect(find.textContaining('built-in layout'), findsOneWidget);
    });

    testWidgets('the page is A4-wide at least as tall as a sheet', (
      tester,
    ) async {
      await _paper(tester, []);
      final size = tester.getSize(find.byType(TemplatePreviewPaper));
      expect(size.width, TemplatePreviewPaper.pageWidth);
      expect(
        size.height,
        greaterThanOrEqualTo(TemplatePreviewPaper.pageMinHeight),
      );
    });

    testWidgets('the accent colours the company name and the headings', (
      tester,
    ) async {
      await _paper(tester, [
        {
          'type': 'letterhead',
          'show_logo': false,
          'show_address': false,
          'align': 'center',
          'company_name': 'Acme',
        },
        {'type': 'declaration', 'rendered': 'x'},
      ], accent: const Color(0xFFBE123C));

      Color? colorOf(String text) =>
          tester.widget<Text>(find.text(text)).style?.color;
      expect(colorOf('Acme'), const Color(0xFFBE123C));
      expect(colorOf('DECLARATION'), const Color(0xFFBE123C));
    });

    testWidgets('the body size scales the text', (tester) async {
      await _paper(tester, [
        {'type': 'declaration', 'rendered': 'sized'},
      ], size: 12);
      final style = DefaultTextStyle.of(tester.element(find.text('sized')));
      expect(style.style.fontSize, 12);
    });
  });

  group('TemplatePreviewViewport', () {
    Future<void> viewport(
      WidgetTester tester, {
      bool loading = false,
      String? error,
      Size size = const Size(400, 500),
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: size.width,
              height: size.height,
              child: TemplatePreviewViewport(
                loading: loading,
                error: error,
                page: const TemplatePreviewPaper(
                  blocks: [
                    {'type': 'declaration', 'rendered': 'Hello'},
                  ],
                  accent: Color(0xFF4F46E5),
                  bodyFontSize: 10,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    /// The page's width on screen. `getSize` is its layout size (always A4
    /// width); the fit and the zoom are paint transforms.
    double shownWidth(WidgetTester tester) =>
        tester.getBottomRight(find.byType(TemplatePreviewPaper)).dx -
        tester.getTopLeft(find.byType(TemplatePreviewPaper)).dx;

    double opacityOfChip(WidgetTester tester) => tester
        .widget<AnimatedOpacity>(
          find.ancestor(
            of: find.byType(ActionChip),
            matching: find.byType(AnimatedOpacity),
          ),
        )
        .opacity;

    testWidgets('fits the page to the width at rest', (tester) async {
      await viewport(tester);

      expect(shownWidth(tester), closeTo(400, 0.5));
      expect(opacityOfChip(tester), 0);
    });

    testWidgets('fitting follows the width of the viewport', (tester) async {
      await viewport(tester, size: const Size(300, 500));
      expect(shownWidth(tester), closeTo(300, 0.5));
    });

    testWidgets('double-tap zooms in, double-tap again fits', (tester) async {
      await viewport(tester);

      final at = tester.getCenter(find.byType(TemplatePreviewViewport));
      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(at);
      await tester.pumpAndSettle();

      expect(opacityOfChip(tester), 1);
      expect(find.text('220%'), findsOneWidget);
      expect(shownWidth(tester), closeTo(400 * 2.2, 2));

      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(at);
      await tester.pumpAndSettle();
      expect(opacityOfChip(tester), 0);
      expect(shownWidth(tester), closeTo(400, 1));
    });

    testWidgets('pinching in and out zooms within the limits', (tester) async {
      await viewport(tester);
      final center = tester.getCenter(find.byType(TemplatePreviewViewport));

      Future<void> pinch(double from, double to) async {
        final a = await tester.startGesture(center - Offset(from, 0));
        final b = await tester.startGesture(center + Offset(from, 0));
        await tester.pump();
        await a.moveTo(center - Offset(to, 0));
        await b.moveTo(center + Offset(to, 0));
        await tester.pump();
        await a.up();
        await b.up();
        await tester.pumpAndSettle();
      }

      double zoom() => shownWidth(tester) / 400;

      // The recogniser measures from where the gesture is accepted (after the
      // touch slop), so a pinch gains less than its raw ratio.
      await pinch(30, 90);
      expect(zoom(), greaterThan(1.2));

      // Far past the ceiling: it stops at the maximum.
      await pinch(10, 400);
      await pinch(10, 400);
      expect(
        zoom(),
        lessThanOrEqualTo(TemplatePreviewViewport.maxScale + 0.01),
      );
      expect(zoom(), greaterThan(3));

      // And back out, but never below the floor.
      for (var i = 0; i < 4; i++) {
        await pinch(150, 5);
      }
      expect(
        zoom(),
        greaterThanOrEqualTo(TemplatePreviewViewport.minScale - 0.01),
      );
      expect(zoom(), lessThan(1));
    });

    testWidgets('the zoom chip returns to fit', (tester) async {
      await viewport(tester);
      final at = tester.getCenter(find.byType(TemplatePreviewViewport));
      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(at);
      await tester.pumpAndSettle();
      expect(find.text('220%'), findsOneWidget);

      await tester.tap(find.byType(ActionChip));
      await tester.pumpAndSettle();

      expect(opacityOfChip(tester), 0);
      expect(shownWidth(tester), closeTo(400, 1));
    });

    testWidgets('dragging pans the page', (tester) async {
      await viewport(tester);
      final at = tester.getCenter(find.byType(TemplatePreviewViewport));
      // Zoom in first so there is somewhere to go.
      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(at);
      await tester.pumpAndSettle();
      final before = tester.getTopLeft(find.byType(TemplatePreviewPaper));

      await tester.drag(
        find.byType(TemplatePreviewViewport),
        const Offset(-120, -80),
      );
      await tester.pumpAndSettle();

      final after = tester.getTopLeft(find.byType(TemplatePreviewPaper));
      expect(after.dx, lessThan(before.dx));
      expect(after.dy, lessThan(before.dy));
    });

    testWidgets('shows a progress bar while loading', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 500,
              child: TemplatePreviewViewport(
                loading: true,
                page: SizedBox(width: 100, height: 100),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
    });

    testWidgets('an error is shown over the dimmed page', (tester) async {
      await viewport(tester, error: 'Block 2: bad');
      expect(
        find.text('This template will not save as it stands.'),
        findsOneWidget,
      );
      expect(find.text('Block 2: bad'), findsOneWidget);
      final dim = tester.widget<AnimatedOpacity>(
        find
            .ancestor(
              of: find.byType(FittedBox),
              matching: find.byType(AnimatedOpacity),
            )
            .first,
      );
      expect(dim.opacity, lessThan(0.5));
    });
  });
}
