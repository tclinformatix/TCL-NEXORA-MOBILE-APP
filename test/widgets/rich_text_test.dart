import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/rich_text/rich_text_controller.dart';
import 'package:nexora/widgets/rich_text/rich_text_document.dart';
import 'package:nexora/widgets/rich_text/rich_text_editor.dart';
import 'package:nexora/widgets/rich_text/rich_text_view.dart';

/// What the web's Quill editor writes for a terms and conditions text.
const _terms =
    '<p>Pay within <strong>30 days</strong>.</p>'
    '<ul><li>Goods at site</li><li>Prices fixed</li></ul>';

String _roundTrip(String html) => RichDocument.fromHtml(html).toHtml();

Widget _app(Widget child) => MaterialApp(home: Scaffold(body: child));

TextEditingValue _select(RichTextController c, int from, int to) =>
    c.value = c.value.copyWith(
      selection: TextSelection(baseOffset: from, extentOffset: to),
    );

void main() {
  group('RichDocument', () {
    test('writes what it reads for the markup the web editor makes', () {
      for (final html in [
        '<p>Plain</p>',
        _terms,
        '<h1>Title</h1><h2>Sub</h2><p>Body</p>',
        '<blockquote>Said</blockquote>',
        '<ol><li>One</li><li>Two</li></ol>',
        '<p><strong>b</strong><em>i</em><u>u</u><s>s</s></p>',
        '<p><a href="https://example.com">site</a></p>',
        '<p>Fish &amp; chips &lt;tax&gt;</p>',
      ]) {
        expect(_roundTrip(html), html, reason: html);
      }
    });

    test('combines formats in one order, whichever way they were nested', () {
      expect(
        _roundTrip('<p><u><strong>x</strong></u></p>'),
        '<p><strong><u>x</u></strong></p>',
      );
      expect(
        _roundTrip('<p><b>x</b> <i>y</i> <strike>z</strike></p>'),
        '<p><strong>x</strong> <em>y</em> <s>z</s></p>',
      );
    });

    test('keeps the words of markup it cannot draw', () {
      final doc = RichDocument.fromHtml(
        '<table><tr><td>Cell</td></tr></table>'
        '<p>After <span style="color:red">red</span> text</p>'
        '<img src="x.png">',
      );

      expect(doc.plainText, contains('Cell'));
      expect(doc.plainText, contains('After red text'));
    });

    test('reads a blank line, entities and comments', () {
      final doc = RichDocument.fromHtml(
        '<p>One</p><p><br></p><!-- note --><p>Two&nbsp;three &#65;</p>',
      );

      expect(doc.lines.map((l) => l.text).toList(), [
        'One',
        '',
        contains('Two'),
      ]);
      expect(doc.plainText, contains('A'));
      expect(doc.toHtml(), contains('<p><br></p>'));
    });

    test('is blank for nothing, spaces or empty markup', () {
      expect(RichDocument.fromHtml('').isBlank, isTrue);
      expect(RichDocument.fromHtml('<p> </p><p><br></p>').isBlank, isTrue);
      expect(RichDocument.fromHtml('<p>x</p>').isBlank, isFalse);
      expect(RichDocument.empty().lines, hasLength(1));
    });

    test('tells whether two would be saved the same', () {
      expect(
        RichDocument.fromHtml(
          '<p>a</p>',
        ).sameAs(RichDocument.fromHtml('<p>a</p>')),
        isTrue,
      );
      expect(
        RichDocument.fromHtml(
          '<p>a</p>',
        ).sameAs(RichDocument.fromHtml('<p>b</p>')),
        isFalse,
      );
    });

    test('escapes quotes only where asked', () {
      expect(htmlEscape('a"b'), 'a"b');
      expect(htmlEscape('a"b', quotes: true), 'a&quot;b');
    });
  });

  group('RichTextController', () {
    test('shows a list with its markers and writes it back', () {
      final c = RichTextController(html: _terms);

      expect(c.text, 'Pay within 30 days.\n• Goods at site\n• Prices fixed');
      expect(c.html, _terms);
      expect(c.plainText, 'Pay within 30 days.\nGoods at site\nPrices fixed');
      c.dispose();
    });

    test('numbers an ordered list', () {
      final c = RichTextController(html: '<ol><li>One</li><li>Two</li></ol>');

      expect(c.text, '1. One\n2. Two');
      c.dispose();
    });

    test('hands back the original text until it is edited', () {
      // Markup the editor would write differently is not rewritten for nothing.
      const original = '<div>Pay <b>now</b></div>';
      final c = RichTextController(html: original);

      expect(c.changed, isFalse);
      expect(c.htmlForSaving, original);

      c.text = 'Pay later';
      expect(c.changed, isTrue);
      expect(c.htmlForSaving, '<p>Pay later</p>');
      c.dispose();
    });

    test('is blank for nothing and writes nothing for it', () {
      final c = RichTextController(html: '');

      expect(c.isBlank, isTrue);
      expect(c.html, '');
      c.text = '   ';
      expect(c.isBlank, isTrue);
      c.dispose();
    });

    test('loads another text', () {
      final c = RichTextController(html: '<p>One</p>');

      c.load('<p>Two</p>');

      expect(c.text, 'Two');
      expect(c.changed, isFalse);
      c.dispose();
    });

    test('makes the selection bold, and reads that it is', () {
      final c = RichTextController(html: '<p>Net 15</p>');
      _select(c, 0, 3);

      expect(c.isActive(RichStyle.bold), isFalse);
      c.toggle(RichStyle.bold);

      expect(c.isActive(RichStyle.bold), isTrue);
      expect(c.html, '<p><strong>Net</strong> 15</p>');
      c.toggle(RichStyle.bold);
      expect(c.html, '<p>Net 15</p>');
      c.dispose();
    });

    test('combines formats on the same words', () {
      final c = RichTextController(html: '<p>Net 15</p>');
      _select(c, 0, 6);

      c.toggle(RichStyle.bold);
      c.toggle(RichStyle.italic);
      c.toggle(RichStyle.underline);
      c.toggle(RichStyle.strike);

      expect(c.html, '<p><strong><em><u><s>Net 15</s></u></em></strong></p>');
      c.dispose();
    });

    test('applies a format to what is typed next', () {
      final c = RichTextController(html: '');

      c.toggle(RichStyle.bold);
      expect(c.isActive(RichStyle.bold), isTrue);
      c.value = const TextEditingValue(
        text: 'Hi',
        selection: TextSelection.collapsed(offset: 2),
      );

      expect(c.html, '<p><strong>Hi</strong></p>');
      c.dispose();
    });

    test('keeps the formats of the words around an edit', () {
      final c = RichTextController(html: '<p><strong>Net</strong> 15</p>');

      c.value = const TextEditingValue(
        text: 'Net 30',
        selection: TextSelection.collapsed(offset: 6),
      );

      expect(c.html, '<p><strong>Net</strong> 30</p>');
      c.dispose();
    });

    test('turns a line into a heading, a list or a quote, and back', () {
      final c = RichTextController(html: '<p>Terms</p><p>Goods</p>');
      _select(c, 0, 0);

      c.toggleBlock(RichBlock.heading1);
      expect(c.isBlock(RichBlock.heading1), isTrue);
      expect(c.html, '<h1>Terms</h1><p>Goods</p>');
      c.toggleBlock(RichBlock.heading1);
      expect(c.html, '<p>Terms</p><p>Goods</p>');

      _select(c, 0, c.text.length);
      c.toggleBlock(RichBlock.bullet);
      expect(c.text, '• Terms\n• Goods');
      expect(c.html, '<ul><li>Terms</li><li>Goods</li></ul>');
      c.toggleBlock(RichBlock.ordered);
      expect(c.html, '<ol><li>Terms</li><li>Goods</li></ol>');
      c.toggleBlock(RichBlock.ordered);
      expect(c.html, '<p>Terms</p><p>Goods</p>');
      c.toggleBlock(RichBlock.quote);
      expect(
        c.html,
        '<blockquote>Terms</blockquote><blockquote>Goods</blockquote>',
      );
      c.dispose();
    });

    test('carries a list on when a line is added to it', () {
      final c = RichTextController(html: '<ul><li>One</li></ul>');

      c.value = const TextEditingValue(
        text: '• One\n',
        selection: TextSelection.collapsed(offset: 6),
      );

      expect(c.text, '• One\n• ');
      c.dispose();
    });

    test('links the selection, reads the link and takes it away', () {
      final c = RichTextController(html: '<p>See the site</p>');

      expect(c.canLink, isFalse);
      _select(c, 8, 12);
      expect(c.canLink, isTrue);
      c.setLink('https://example.com');

      expect(c.linkAtSelection, 'https://example.com');
      expect(c.html, '<p>See the <a href="https://example.com">site</a></p>');
      c.setLink('');
      expect(c.linkAtSelection, isNull);
      expect(c.html, '<p>See the site</p>');
      c.dispose();
    });

    test('links the whole link the cursor is in', () {
      final c = RichTextController(
        html: '<p><a href="https://a.test">alpha</a> beta</p>',
      );
      _select(c, 3, 3);

      c.setLink('https://b.test');

      expect(c.html, '<p><a href="https://b.test">alpha</a> beta</p>');
      c.dispose();
    });

    test('clears the formats of the selection', () {
      final c = RichTextController(
        html: '<h1><strong>Big</strong></h1><p><em>small</em></p>',
      );
      _select(c, 0, c.text.length);

      c.clearFormatting();

      expect(c.html, '<p>Big</p><p>small</p>');
      c.dispose();
    });

    test('does not format list markers or line breaks', () {
      final c = RichTextController(html: '<ul><li>One</li><li>Two</li></ul>');
      _select(c, 0, c.text.length);

      c.toggle(RichStyle.bold);

      expect(
        c.html,
        '<ul><li><strong>One</strong></li><li><strong>Two</strong></li></ul>',
      );
      c.dispose();
    });
  });

  group('RichTextEditor', () {
    testWidgets('has a toolbar for every format', (tester) async {
      final c = RichTextController(html: '');
      await tester.pumpWidget(_app(RichTextEditor(controller: c)));

      for (final tip in [
        'Bold',
        'Italic',
        'Underline',
        'Strike-through',
        'Heading 1',
        'Heading 2',
        'Quote',
        'Bulleted list',
        'Numbered list',
        'Link',
        'Clear formatting',
      ]) {
        expect(find.byTooltip(tip), findsOneWidget, reason: tip);
      }
      c.dispose();
    });

    testWidgets('shows its label, a required star and a hint', (tester) async {
      final c = RichTextController(html: '');
      await tester.pumpWidget(
        _app(
          RichTextEditor(
            controller: c,
            label: 'Terms',
            isRequired: true,
            hint: 'Write the terms',
          ),
        ),
      );

      expect(find.text('Terms *', findRichText: true), findsOneWidget);
      expect(find.text('Write the terms'), findsOneWidget);
      c.dispose();
    });

    testWidgets('shows what is wrong with it', (tester) async {
      final c = RichTextController(html: '');
      await tester.pumpWidget(
        _app(RichTextEditor(controller: c, errorText: 'Terms are required.')),
      );

      expect(find.text('Terms are required.'), findsOneWidget);
      c.dispose();
    });

    testWidgets('formats what is typed with the toolbar', (tester) async {
      final c = RichTextController(html: '');
      await tester.pumpWidget(_app(RichTextEditor(controller: c)));

      await tester.enterText(find.byType(EditableText), 'Net 15');
      await tester.pump();
      _select(c, 0, 3);
      await tester.tap(find.byTooltip('Bold'));
      await tester.pump();

      expect(c.html, '<p><strong>Net</strong> 15</p>');
      await tester.tap(find.byTooltip('Bulleted list'));
      await tester.pump();
      expect(c.html, '<ul><li><strong>Net</strong> 15</li></ul>');
      c.dispose();
    });

    testWidgets('leaves its text alone when disabled', (tester) async {
      final c = RichTextController(html: '<p>Fixed</p>');
      await tester.pumpWidget(
        _app(RichTextEditor(controller: c, enabled: false)),
      );
      _select(c, 0, 5);

      await tester.tap(find.byTooltip('Bold'));
      await tester.pump();

      expect(c.html, '<p>Fixed</p>');
      expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
      c.dispose();
    });

    testWidgets('asks for the address of a link', (tester) async {
      final c = RichTextController(html: '<p>See the site</p>');
      await tester.pumpWidget(_app(RichTextEditor(controller: c)));
      _select(c, 8, 12);

      await tester.tap(find.byTooltip('Link'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ),
        'https://example.com',
      );
      await tester.tap(find.widgetWithText(ElevatedButton, 'Apply'));
      await tester.pumpAndSettle();

      expect(c.html, contains('<a href="https://example.com">site</a>'));
      c.dispose();
    });

    testWidgets('says to select text before linking', (tester) async {
      final c = RichTextController(html: '<p>Plain</p>');
      await tester.pumpWidget(_app(RichTextEditor(controller: c)));
      _select(c, 2, 2);

      await tester.tap(find.byTooltip('Link'));
      await tester.pump();

      expect(find.text('Select the text to link first.'), findsOneWidget);
      c.dispose();
    });
  });

  group('RichTextView', () {
    testWidgets('shows the text with its lists, headings and quotes', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const RichTextView(
            html:
                '<h1>Terms</h1><p>Pay <strong>now</strong>.</p>'
                '<ul><li>Goods</li><li>Prices</li></ul>'
                '<ol><li>First</li></ol><blockquote>Said</blockquote>',
          ),
        ),
      );

      expect(find.text('Terms', findRichText: true), findsOneWidget);
      expect(
        find.textContaining('Pay now.', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('•'), findsNWidgets(2));
      expect(find.text('1.'), findsOneWidget);
      expect(find.text('Goods', findRichText: true), findsOneWidget);
      expect(find.text('Said', findRichText: true), findsOneWidget);
    });

    testWidgets('says when there is nothing to show', (tester) async {
      await tester.pumpWidget(
        _app(const RichTextView(html: '', empty: Text('Nothing here.'))),
      );

      expect(find.text('Nothing here.'), findsOneWidget);
    });

    testWidgets('draws a link as one that can be tapped', (tester) async {
      await tester.pumpWidget(
        _app(
          const RichTextView(
            html: '<p>Visit <a href="https://example.com">the site</a></p>',
          ),
        ),
      );

      final texts = tester.widgetList<RichText>(find.byType(RichText));
      var linked = false;
      void visit(InlineSpan span) {
        if (span is TextSpan) {
          if (span.recognizer is TapGestureRecognizer) linked = true;
          span.children?.forEach(visit);
        }
      }

      for (final text in texts) {
        visit(text.text);
      }
      expect(linked, isTrue);
    });
  });
}
