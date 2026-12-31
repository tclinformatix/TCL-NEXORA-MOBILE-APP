import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/applicationTemplates/application_template_models.dart';
import 'package:nexora/repositories/applicationTemplateRepositories/application_template_repository.dart';
import 'package:nexora/screens/applicationTemplates/application_template_editor_screen.dart';
import 'package:nexora/screens/applicationTemplates/utils/template_block_tile.dart';
import 'package:nexora/screens/applicationTemplates/utils/template_editor_sheet.dart';
import 'package:nexora/screens/applicationTemplates/utils/template_preview_paper.dart';
import 'package:nexora/screens/applicationTemplates/utils/template_preview_viewport.dart';
import 'package:provider/provider.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:toastification/toastification.dart';

import '../helpers/fake_application_template_repository.dart';

/// What the editor route popped with; null until it is closed.
bool? _result;
bool _closed = false;

const double _pixelRatio = 2.875;

Future<FakeApplicationTemplateRepository> _open(
  WidgetTester tester, {
  FakeApplicationTemplateRepository? repository,
  ApplicationTemplateModel? template,
  ApplicationTemplateModuleConfig module =
      ApplicationTemplateModuleConfig.advance,
  bool canSave = true,
  Size size = const Size(420, 1400),
}) async {
  tester.view.physicalSize = size * _pixelRatio;
  tester.view.devicePixelRatio = _pixelRatio;
  addTearDown(tester.view.reset);
  _result = null;
  _closed = false;

  final repo = repository ?? FakeApplicationTemplateRepository();
  await tester.pumpWidget(
    Provider<ApplicationTemplateRepository>.value(
      value: repo,
      child: ToastificationWrapper(
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    _result = await Navigator.push<bool>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ApplicationTemplateEditorScreen(
                          args: ApplicationTemplateEditorArgs(
                            module: module,
                            companyId: 7,
                            template: template,
                            catalogue: TemplateCatalogue.fromJson(
                              repo.catalogue,
                            ),
                            canSave: canSave,
                          ),
                        ),
                      ),
                    );
                    _closed = true;
                  },
                  child: const Text('open editor'),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open editor'));
  await tester.pumpAndSettle();
  return repo;
}

/// The app bar's "· unsaved changes" marker.
Finder get _unsaved =>
    find.textContaining('unsaved changes', findRichText: true);

/// A form field's label; `CustomTextFormField` draws it as rich text.
Finder _label(String text) => find.text(text, findRichText: true);

Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

Future<void> _tool(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(
      of: find.byType(TemplateEditorSheet),
      matching: find.text(label),
    ),
  );
  await tester.pumpAndSettle();
}

/// The block tiles in the order they are laid out.
List<String> _tileOrder(WidgetTester tester) {
  final tiles = tester.widgetList<TemplateBlockTile>(
    find.byType(TemplateBlockTile),
  );
  return [for (final tile in tiles) tile.block.type];
}

double _sheetTop(WidgetTester tester) =>
    tester.getTopLeft(find.byType(TemplateEditorSheet)).dy;

/// The body of the saved template; two paragraphs, one with bold markup.
const _bodyText = 'First line\n\nSecond **bold** paragraph';

ApplicationTemplateModel _saved({int id = 1, String name = 'Standard'}) =>
    ApplicationTemplateModel.fromJson(
      templateJson(
        id: id,
        name: name,
        blocks: [
          {'type': 'letterhead'},
          {'type': 'subject', 'text': 'Hello'},
          {'type': 'body', 'text': _bodyText},
        ],
      ),
    );

void main() {
  group('layout', () {
    testWidgets('shows the preview above a sheet with three tool tabs', (
      tester,
    ) async {
      await _open(tester);

      expect(find.text('New Salary Advance Template'), findsOneWidget);
      expect(find.byType(TemplatePreviewViewport), findsOneWidget);
      for (final tool in ['Template', 'Blocks', 'Styling']) {
        expect(
          find.descendant(
            of: find.byType(TemplateEditorSheet),
            matching: find.text(tool),
          ),
          findsOneWidget,
        );
      }

      // The preview sits above the sheet and takes the rest of the screen.
      final preview = tester.getRect(find.byType(TemplatePreviewViewport));
      final sheet = tester.getRect(find.byType(TemplateEditorSheet));
      expect(preview.bottom, closeTo(sheet.top, 1));
      expect(preview.top, lessThan(sheet.top));

      // The default split is close to half and half.
      final body = preview.height + sheet.height;
      expect(sheet.height / body, closeTo(0.45, 0.02));
    });

    testWidgets('a new template opens on the Template tab', (tester) async {
      await _open(tester);
      expect(_label('Name *'), findsOneWidget);
      expect(find.byType(TemplateBlockTile), findsNothing);
    });

    testWidgets('editing opens straight on the block list', (tester) async {
      await _open(tester, template: _saved());
      expect(find.byType(TemplateBlockTile), findsNWidgets(3));
      expect(find.text('Letterhead'), findsWidgets);
    });

    testWidgets('tapping the handle steps through the snap points', (
      tester,
    ) async {
      await _open(tester);
      final start = _sheetTop(tester);

      final handle = find.bySemanticsLabel('Resize editor panel');
      await tester.tap(handle);
      await tester.pumpAndSettle();
      final tall = _sheetTop(tester);
      expect(tall, lessThan(start));

      await tester.tap(handle);
      await tester.pumpAndSettle();
      final peek = _sheetTop(tester);
      expect(peek, greaterThan(start));

      await tester.tap(handle);
      await tester.pumpAndSettle();
      expect(_sheetTop(tester), closeTo(start, 1));
    });

    testWidgets('dragging the tabs resizes the sheet and the preview follows', (
      tester,
    ) async {
      await _open(tester);
      final previewBefore = tester.getRect(
        find.byType(TemplatePreviewViewport),
      );

      await tester.drag(
        find.byType(TemplateEditorSheet),
        // Past the halfway point to the tall snap, so it settles there.
        const Offset(0, -450),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();

      final previewAfter = tester.getRect(find.byType(TemplatePreviewViewport));
      expect(previewAfter.height, lessThan(previewBefore.height));
      expect(
        previewAfter.bottom,
        closeTo(tester.getTopLeft(find.byType(TemplateEditorSheet)).dy, 1),
      );
    });

    testWidgets('lays out on a short landscape screen without overflow', (
      tester,
    ) async {
      await _open(tester, size: const Size(800, 380));
      expect(tester.takeException(), isNull);
      expect(find.byType(TemplateEditorSheet), findsOneWidget);
    });

    testWidgets('a tucked-away panel is lifted when the keyboard opens', (
      tester,
    ) async {
      await _open(tester);
      final handle = find.bySemanticsLabel('Resize editor panel');
      // Down to the peek.
      await tester.tap(handle);
      await tester.pumpAndSettle();
      await tester.tap(handle);
      await tester.pumpAndSettle();
      final bodyBefore =
          tester.getRect(find.byType(TemplatePreviewViewport)).height +
          tester.getRect(find.byType(TemplateEditorSheet)).height;
      final peek = tester.getRect(find.byType(TemplateEditorSheet)).height;
      expect(peek / bodyBefore, closeTo(0.15, 0.01));

      tester.view.viewInsets = const FakeViewPadding(bottom: 500 * _pixelRatio);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();

      final sheet = tester.getRect(find.byType(TemplateEditorSheet)).height;
      final body =
          tester.getRect(find.byType(TemplatePreviewViewport)).height + sheet;
      expect(sheet / body, closeTo(0.65, 0.03));
    });
  });

  group('live preview', () {
    testWidgets('draws every block from the server\'s resolved copy', (
      tester,
    ) async {
      await _open(tester, template: _saved());
      final paper = tester.widget<TemplatePreviewPaper>(
        find.byType(TemplatePreviewPaper),
      );
      expect(paper.blocks.map((b) => b['type']), [
        'letterhead',
        'subject',
        'body',
      ]);
      // Drawn from what the server resolved, not from the stored text.
      expect(find.text('Subject: resolved Hello'), findsOneWidget);
      expect(find.textContaining('resolved First line'), findsOneWidget);
    });

    testWidgets('the draft being refused is shown over the page', (
      tester,
    ) async {
      final repo = FakeApplicationTemplateRepository();
      await _open(tester, repository: repo, template: _saved());
      repo.previewHandler = (_) async => throw ApiException(
        statusCode: 400,
        message: 'Block 3: unknown placeholder(s) {{nope}}.',
      );

      await tester.tap(find.text('Body').first);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, _bodyText),
        '{{nope}}',
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(
        find.text('This template will not save as it stands.'),
        findsOneWidget,
      );
      expect(find.textContaining('unknown placeholder'), findsOneWidget);
    });
  });

  group('Blocks tool', () {
    testWidgets('lists the blocks with a handle, a count badge and an arrow', (
      tester,
    ) async {
      await _open(tester, template: _saved());

      expect(_tileOrder(tester), ['letterhead', 'subject', 'body']);
      expect(find.byIcon(Icons.drag_indicator_rounded), findsNWidgets(3));
      expect(find.byIcon(Icons.keyboard_arrow_down_rounded), findsNWidgets(3));
      expect(
        find.descendant(
          of: find.byType(TemplateEditorSheet),
          matching: find.text('3 blocks'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('tapping a header opens and closes its body', (tester) async {
      await _open(tester, template: _saved());
      expect(find.text('Show company logo'), findsNothing);

      await tester.tap(find.text('Letterhead').first);
      await tester.pumpAndSettle();
      expect(find.text('Show company logo'), findsOneWidget);
      expect(find.text('Move down'), findsOneWidget);

      // Another header closes the first: one body at a time.
      await tester.tap(find.text('Subject').first);
      await tester.pumpAndSettle();
      expect(find.text('Show company logo'), findsNothing);
      expect(_label('Subject line'), findsOneWidget);

      await tester.tap(find.text('Subject').first);
      await tester.pumpAndSettle();
      expect(_label('Subject line'), findsNothing);
    });

    testWidgets('Move down in the body reorders the list and the preview', (
      tester,
    ) async {
      await _open(tester, template: _saved());
      await tester.tap(find.text('Letterhead').first);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Move down'));
      await tester.pumpAndSettle();

      expect(_tileOrder(tester), ['subject', 'letterhead', 'body']);
      final paper = tester.widget<TemplatePreviewPaper>(
        find.byType(TemplatePreviewPaper),
      );
      expect(paper.blocks.map((b) => b['type']), [
        'subject',
        'letterhead',
        'body',
      ]);
      // Still open after it moved.
      expect(find.text('Show company logo'), findsOneWidget);
      expect(_unsaved, findsOneWidget);
    });

    testWidgets('the end blocks cannot move off the list', (tester) async {
      await _open(tester, template: _saved());
      await tester.tap(find.text('Letterhead').first);
      await tester.pumpAndSettle();

      final moveUp = tester.widget<TextButton>(
        find.widgetWithText(TextButton, 'Move up'),
      );
      expect(moveUp.onPressed, isNull);
    });

    testWidgets('dragging the handle reorders', (tester) async {
      await _open(tester, template: _saved());

      final handle = find.byIcon(Icons.drag_indicator_rounded).first;
      final gesture = await tester.startGesture(tester.getCenter(handle));
      await tester.pump(const Duration(milliseconds: 100));
      await gesture.moveBy(const Offset(0, 40));
      await tester.pump(const Duration(milliseconds: 100));
      await gesture.moveBy(const Offset(0, 80));
      await tester.pump(const Duration(milliseconds: 100));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(_tileOrder(tester).first, isNot('letterhead'));
      expect(_tileOrder(tester), contains('letterhead'));
    });

    testWidgets('removing a block takes it out of the list and the page', (
      tester,
    ) async {
      await _open(tester, template: _saved());
      await tester.tap(find.text('Subject').first);
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Remove block'));
      await tester.pumpAndSettle();

      expect(_tileOrder(tester), ['letterhead', 'body']);
      final paper = tester.widget<TemplatePreviewPaper>(
        find.byType(TemplatePreviewPaper),
      );
      expect(paper.blocks, hasLength(2));
    });

    testWidgets('adding a block offers only what is not already used', (
      tester,
    ) async {
      await _open(tester, template: _saved());

      await tester.tap(find.text('Add block'));
      await tester.pumpAndSettle();

      expect(find.text('Note'), findsOneWidget);
      expect(find.text('Spacer'), findsOneWidget);
      // Singletons already on the page, and another module's history block.
      final picker = find.byType(BottomSheet);
      for (final gone in ['Letterhead', 'Subject', 'Previous Loans']) {
        expect(
          find.descendant(of: picker, matching: find.text(gone)),
          findsNothing,
          reason: gone,
        );
      }

      await tester.tap(find.text('Note'));
      await tester.pumpAndSettle();

      expect(_tileOrder(tester).last, 'note');
      // The new block opens for editing.
      expect(_label('Note text'), findsOneWidget);
    });

    testWidgets('typing into a block shows in the preview', (tester) async {
      final repo = FakeApplicationTemplateRepository();
      await _open(tester, repository: repo, template: _saved());
      await tester.tap(find.text('Body').first);
      await tester.pumpAndSettle();
      repo.previewPayloads.clear();

      await tester.enterText(
        find.widgetWithText(TextFormField, _bodyText),
        'Changed',
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(repo.previewPayloads, hasLength(1));
      expect(find.textContaining('resolved Changed'), findsOneWidget);
    });

    testWidgets('the placeholder menu inserts at the caret', (tester) async {
      await _open(tester, template: _saved());
      await tester.tap(find.text('Body').first);
      await tester.pumpAndSettle();

      // Under the field's right edge, not up on the label's row.
      final input = tester.getRect(find.byType(TextFormField).last);
      final insert = tester.getRect(
        find.ancestor(
          of: find.text('Insert placeholder'),
          matching: find.byWidgetPredicate((widget) => widget is TextButton),
        ),
      );
      expect(insert.top, greaterThanOrEqualTo(input.bottom));
      expect(insert.right, moreOrLessEquals(input.right, epsilon: 1));

      await tester.tap(find.text('Insert placeholder'));
      await tester.pumpAndSettle();
      // Unavailable placeholders are not offered.
      expect(find.text('Interest Rate'), findsNothing);
      await tester.tap(find.text('Employee Name'));
      await tester.pumpAndSettle();

      final field = tester.widget<TextFormField>(
        find.byType(TextFormField).last,
      );
      expect(field.controller!.text, endsWith('{{employee_name}}'));
    });

    testWidgets('a viewer sees the blocks but no way to change them', (
      tester,
    ) async {
      await _open(tester, template: _saved(), canSave: false);

      expect(find.byIcon(Icons.drag_indicator_rounded), findsNothing);
      expect(find.text('Add block'), findsNothing);
      expect(find.byTooltip('Save'), findsNothing);
      expect(
        find.text('3 blocks · view only', findRichText: true),
        findsOneWidget,
      );

      await tester.tap(find.text('Letterhead').first);
      await tester.pumpAndSettle();
      expect(find.text('Move down'), findsNothing);
      expect(
        tester
            .widget<SwitchListTile>(find.byType(SwitchListTile).first)
            .onChanged,
        isNull,
      );
    });
  });

  group('Styling tool', () {
    testWidgets('an accent tile repaints the page without asking the server', (
      tester,
    ) async {
      final repo = FakeApplicationTemplateRepository();
      await _open(tester, repository: repo, template: _saved());
      await _tool(tester, 'Styling');
      repo.previewPayloads.clear();

      await tester.tap(find.byTooltip('#be123c'));
      await tester.pump();

      final paper = tester.widget<TemplatePreviewPaper>(
        find.byType(TemplatePreviewPaper),
      );
      expect(paper.accent, const Color(0xFFBE123C));
      await tester.pumpAndSettle();
      expect(repo.previewPayloads, isEmpty);
    });

    testWidgets('the size slider changes the page\'s text size', (
      tester,
    ) async {
      await _open(tester, template: _saved());
      await _tool(tester, 'Styling');
      expect(find.text('10 pt'), findsWidgets);

      final slider = find.byType(Slider);
      await tester.drag(slider, const Offset(300, 0));
      await tester.pumpAndSettle();

      final paper = tester.widget<TemplatePreviewPaper>(
        find.byType(TemplatePreviewPaper),
      );
      expect(paper.bodyFontSize, 12);
      expect(find.text('12 pt'), findsWidgets);
    });

    testWidgets('the custom tile opens a picker and applies a hex colour', (
      tester,
    ) async {
      await _open(tester, template: _saved());
      await _tool(tester, 'Styling');

      await tester.tap(find.byTooltip('Custom colour'));
      await tester.pumpAndSettle();
      expect(find.text('Custom accent colour'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, '#4f46e5'),
        '#112233',
      );
      await tester.pump();
      await tester.tap(find.text('Use this colour'));
      await tester.pumpAndSettle();

      final paper = tester.widget<TemplatePreviewPaper>(
        find.byType(TemplatePreviewPaper),
      );
      expect(paper.accent, const Color(0xFF112233));
    });
  });

  group('saving', () {
    testWidgets('a new template needs a name, then pops with true', (
      tester,
    ) async {
      final repo = await _open(tester);

      await tester.tap(find.byTooltip('Create'));
      await _settleToasts(tester);
      expect(repo.createdTemplates, isEmpty);
      expect(find.text('Template name is required.'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).first, 'My template');
      await tester.pump();
      await tester.tap(find.byTooltip('Create'));
      await _settleToasts(tester);
      await tester.pumpAndSettle();

      expect(repo.createdTemplates.single['name'], 'My template');
      expect(_closed, isTrue);
      expect(_result, isTrue);
    });

    testWidgets('a missing name takes you back to the Template tab', (
      tester,
    ) async {
      await _open(tester, template: _saved(name: ''));
      expect(find.byType(TemplateBlockTile), findsWidgets);

      await tester.tap(find.byTooltip('Save'));
      await _settleToasts(tester);
      await tester.pumpAndSettle();

      expect(_label('Name *'), findsOneWidget);
      expect(find.byType(TemplateBlockTile), findsNothing);
    });

    testWidgets('a refusal keeps the editor open with the draft', (
      tester,
    ) async {
      final repo = FakeApplicationTemplateRepository();
      await _open(tester, repository: repo, template: _saved());
      repo.saveError = ApiException(statusCode: 400, message: 'name taken');

      await tester.tap(find.text('Letterhead').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Move down'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Save'));
      await _settleToasts(tester);
      await tester.pumpAndSettle();

      expect(_closed, isFalse);
      expect(_unsaved, findsOneWidget);
    });

    testWidgets('leaving with unsaved changes asks first', (tester) async {
      await _open(tester, template: _saved());
      await tester.tap(find.text('Letterhead').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Move down'));
      await tester.pumpAndSettle();

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsOneWidget);
      expect(_closed, isFalse);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(_closed, isFalse);

      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(_closed, isTrue);
      expect(_result, isNull);
    });

    testWidgets('leaving an untouched draft needs no confirmation', (
      tester,
    ) async {
      await _open(tester, template: _saved());
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsNothing);
      expect(_closed, isTrue);
    });
  });

  testWidgets('the sample PDF is only for a template that was saved', (
    tester,
  ) async {
    final repo = await _open(tester);
    expect(find.byIcon(Icons.picture_as_pdf_outlined), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await _open(tester, repository: repo, template: _saved(id: 9));
    await tester.tap(find.byIcon(Icons.picture_as_pdf_outlined));
    await tester.pumpAndSettle();
    expect(repo.calls, contains('pdf:9'));
  });
}
