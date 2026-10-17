import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/applicationTemplates/application_template_models.dart';
import 'package:nexora/providers/applicationTemplateProviders/template_editor_provider.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:toastification/toastification.dart';

import '../helpers/fake_application_template_repository.dart';

const _debounce = Duration(milliseconds: 20);

TemplateEditorProvider _editor(
  FakeApplicationTemplateRepository repo, {
  ApplicationTemplateModuleConfig module =
      ApplicationTemplateModuleConfig.advance,
  ApplicationTemplateModel? template,
  bool canSave = true,
}) => TemplateEditorProvider(
  repository: repo,
  module: module,
  companyId: 7,
  catalogue: TemplateCatalogue.fromJson(repo.catalogue),
  template: template,
  canSave: canSave,
  typingDebounce: _debounce,
  changeDebounce: _debounce,
);

/// Long enough for a debounce to fire and its response to land.
Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 80));

List<String> _types(TemplateEditorProvider p) => [
  for (final b in p.blocks) b.type,
];

void main() {
  late FakeApplicationTemplateRepository repo;

  setUp(() => repo = FakeApplicationTemplateRepository());

  group('seeding', () {
    test(
      'a new template starts from the catalogue and previews at once',
      () async {
        final editor = _editor(repo);
        addTearDown(editor.dispose);

        expect(editor.isNew, isTrue);
        expect(_types(editor), [
          'letterhead',
          'subject',
          'body',
          'signatories',
        ]);
        expect(editor.isDirty, isFalse);

        await pumpEventQueue();
        expect(repo.previewPayloads, hasLength(1));
        expect(editor.hasPreview, isTrue);
        expect(editor.previewBlocks.first['rendered'], 'resolved letterhead');
      },
    );

    test(
      'an existing template loads its own blocks, meta and defaults',
      () async {
        final editor = _editor(
          repo,
          template: ApplicationTemplateModel.fromJson(
            templateJson(
              name: 'Mine',
              accent: '#be123c',
              // A stored block that lacks keys gets the schema defaults.
              blocks: [
                {'type': 'letterhead'},
              ],
            ),
          ),
        );
        addTearDown(editor.dispose);

        expect(editor.name, 'Mine');
        expect(editor.accentColorHex, '#be123c');
        expect(editor.bodyFontSize, 10);
        expect(editor.blocks.single.flag('show_logo'), isTrue);
        expect(editor.blocks.single.text('align'), 'center');
      },
    );

    test('a template with no blocks asks the server for nothing', () async {
      final editor = _editor(
        repo,
        template: ApplicationTemplateModel.fromJson(templateJson(blocks: [])),
      );
      addTearDown(editor.dispose);
      await pumpEventQueue();

      expect(repo.previewPayloads, isEmpty);
      expect(editor.previewBlocks, isEmpty);
      expect(editor.hasPreview, isTrue);
    });
  });

  group('changes that need no round trip', () {
    late TemplateEditorProvider editor;

    setUp(() async {
      editor = _editor(repo);
      await pumpEventQueue();
      repo.previewPayloads.clear();
    });

    tearDown(() => editor.dispose());

    test('moving a block reorders the preview straight away', () async {
      final subject = editor.blocks[1].id;
      editor.moveBlock(subject, 1);

      expect(_types(editor), ['letterhead', 'body', 'subject', 'signatories']);
      expect(
        [for (final b in editor.previewBlocks) b['type']],
        ['letterhead', 'body', 'subject', 'signatories'],
      );
      expect(editor.isDirty, isTrue);
      await _settle();
      expect(repo.previewPayloads, isEmpty);
    });

    test('reorderBlocks takes the position the block ends up at', () async {
      editor.reorderBlocks(0, 2);
      expect(_types(editor), ['subject', 'body', 'letterhead', 'signatories']);
      editor.reorderBlocks(3, 0);
      expect(_types(editor), ['signatories', 'subject', 'body', 'letterhead']);
    });

    test('moving off either end does nothing', () {
      expect(editor.canMoveBlock(editor.blocks.first.id, -1), isFalse);
      expect(editor.canMoveBlock(editor.blocks.last.id, 1), isFalse);
      editor.moveBlock(editor.blocks.first.id, -1);
      expect(editor.isDirty, isFalse);
    });

    test('removing a block drops it from the preview', () async {
      editor.removeBlock(editor.blocks[2].id);

      expect(_types(editor), ['letterhead', 'subject', 'signatories']);
      expect(editor.previewBlocks, hasLength(3));
      await _settle();
      expect(repo.previewPayloads, isEmpty);
    });

    test('accent and font size repaint without a request', () async {
      editor.setAccentColor('#be123c');
      editor.setBodyFontSize(11.5);

      expect(editor.accentColor, const Color(0xFFBE123C));
      expect(editor.bodyFontSize, 11.5);
      await _settle();
      expect(repo.previewPayloads, isEmpty);
    });

    test('an invalid accent is ignored', () {
      editor.setAccentColor('red');
      expect(editor.accentColorHex, kDefaultAccentColor);
      expect(editor.isDirty, isFalse);
    });
  });

  group('edits that do', () {
    test('a keystroke is debounced into one request', () async {
      final editor = _editor(repo);
      addTearDown(editor.dispose);
      await pumpEventQueue();
      repo.previewPayloads.clear();

      final body = editor.blocks[2].id;
      editor.updateBlockField(body, 'text', 'H', typing: true);
      editor.updateBlockField(body, 'text', 'Hi', typing: true);
      editor.updateBlockField(
        body,
        'text',
        'Hi {{employee_name}}',
        typing: true,
      );
      expect(repo.previewPayloads, isEmpty);

      await _settle();
      expect(repo.previewPayloads, hasLength(1));
      final sent = repo.previewPayloads.single['blocks'] as List;
      expect((sent[2] as Map)['text'], 'Hi {{employee_name}}');
      expect(
        editor.previewBlocks[2]['rendered'],
        'resolved Hi {{employee_name}}',
      );
    });

    test(
      'an added block shows pending until the server has rendered it',
      () async {
        final gate = Completer<TemplatePreviewModel>();
        final editor = _editor(repo);
        addTearDown(editor.dispose);
        await pumpEventQueue();

        repo.previewHandler = (payload) => gate.future;
        final id = editor.addBlock('note')!;
        expect(editor.expandedBlockId, id);
        expect(editor.blocks.last.type, 'note');
        expect(editor.blocks.last.text('text'), '');

        await _settle();
        expect(editor.previewBlocks.last['__pending'], isTrue);
        expect(editor.previewLoading, isTrue);

        gate.complete(
          FakeApplicationTemplateRepository.echo(repo.previewPayloads.last),
        );
        await pumpEventQueue();
        expect(editor.previewBlocks.last['__pending'], isNull);
        expect(editor.previewLoading, isFalse);
      },
    );

    test('a slower earlier response never overwrites a newer one', () async {
      final editor = _editor(repo);
      addTearDown(editor.dispose);
      await pumpEventQueue();

      final first = Completer<TemplatePreviewModel>();
      final second = Completer<TemplatePreviewModel>();
      final gates = [first, second];
      repo.previewHandler = (payload) => gates.removeAt(0).future;

      final body = editor.blocks[2].id;
      editor.updateBlockField(body, 'text', 'one');
      await _settle();
      editor.updateBlockField(body, 'text', 'two');
      await _settle();

      TemplatePreviewModel answer(String text, Map<String, dynamic> p) =>
          TemplatePreviewModel(
            blocks: [
              for (final b in p['blocks'] as List)
                {...(b as Map<String, dynamic>), 'rendered': text},
            ],
          );
      second.complete(answer('newer', repo.previewPayloads.last));
      await pumpEventQueue();
      first.complete(
        answer('older', repo.previewPayloads[repo.previewPayloads.length - 2]),
      );
      await pumpEventQueue();

      expect(editor.previewBlocks[2]['rendered'], 'newer');
    });

    test('a refused draft surfaces the server message and recovers', () async {
      final editor = _editor(repo);
      addTearDown(editor.dispose);
      await pumpEventQueue();

      repo.previewHandler = (_) async => throw ApiException(
        statusCode: 400,
        message: "Block 3: unknown placeholder(s) {{nope}}.",
      );
      final body = editor.blocks[2].id;
      editor.updateBlockField(body, 'text', '{{nope}}');
      await _settle();
      expect(editor.previewError, contains('{{nope}}'));

      repo.previewHandler = null;
      // Removing the offending block must re-check rather than stay failed.
      editor.removeBlock(body);
      await _settle();
      expect(editor.previewError, isNull);
    });
  });

  group('blocks', () {
    test('a singleton on the page is no longer offered', () async {
      final editor = _editor(repo);
      addTearDown(editor.dispose);

      expect(editor.addableBlockTypes, isNot(contains('letterhead')));
      expect(editor.addableBlockTypes, isNot(contains('signatories')));
      expect(editor.addableBlockTypes, containsAll(['body', 'note', 'spacer']));
      expect(editor.addBlock('letterhead'), isNull);

      editor.removeBlock(editor.blocks.first.id);
      expect(editor.addableBlockTypes, contains('letterhead'));
    });

    test('only the module\'s own history block is offered', () async {
      final advance = _editor(repo);
      addTearDown(advance.dispose);
      expect(advance.addableBlockTypes, contains('advance_history'));
      expect(advance.addableBlockTypes, isNot(contains('loan_history')));
      expect(advance.addableBlockTypes, isNot(contains('payroll_breakdown')));

      final loan = _editor(repo, module: ApplicationTemplateModuleConfig.loan);
      addTearDown(loan.dispose);
      expect(loan.addableBlockTypes, contains('loan_history'));
      expect(loan.addableBlockTypes, isNot(contains('advance_history')));

      final payout = _editor(
        repo,
        module: ApplicationTemplateModuleConfig.earlyPayout,
      );
      addTearDown(payout.dispose);
      expect(payout.addableBlockTypes, contains('payroll_breakdown'));
      expect(payout.addableBlockTypes, isNot(contains('loan_history')));
      expect(payout.addableBlockTypes, isNot(contains('advance_history')));
    });

    test('one block is expanded at a time', () {
      final editor = _editor(repo);
      addTearDown(editor.dispose);
      final a = editor.blocks[0].id;
      final b = editor.blocks[1].id;

      editor.toggleExpanded(a);
      expect(editor.expandedBlockId, a);
      editor.toggleExpanded(b);
      expect(editor.expandedBlockId, b);
      editor.toggleExpanded(b);
      expect(editor.expandedBlockId, isNull);
    });
  });

  group('save', () {
    // Saving toasts its outcome, which needs a mounted ToastificationWrapper;
    // the toast manager is global, so each test lets its toast finish.
    Future<void> host(WidgetTester tester) => tester.pumpWidget(
      const ToastificationWrapper(child: MaterialApp(home: SizedBox())),
    );

    Future<void> settleToasts(WidgetTester tester) async {
      await tester.pump();
      await tester.pump(const Duration(seconds: 10));
      await tester.pump(const Duration(seconds: 1));
    }

    testWidgets('a nameless template is refused locally', (tester) async {
      await host(tester);
      final editor = _editor(repo);
      addTearDown(editor.dispose);

      final saved = await editor.save();
      await settleToasts(tester);

      expect(saved, isNull);
      expect(editor.nameError, isNotNull);
      expect(repo.createdTemplates, isEmpty);

      editor.setName('Standard');
      expect(editor.nameError, isNull);
    });

    testWidgets('create sends the whole draft', (tester) async {
      await host(tester);
      final editor = _editor(
        repo,
        module: ApplicationTemplateModuleConfig.loan,
      );
      addTearDown(editor.dispose);
      editor.setName('  Standard  ');
      editor.setDescription('d');
      editor.setActive(false);
      editor.setAccentColor('#0f766e');
      editor.setBodyFontSize(9.5);
      editor.setShowLetterhead(false);
      editor.setShowCompanyLogo(false);

      final saved = await editor.save();
      await settleToasts(tester);

      expect(saved, isNotNull);
      expect(editor.isDirty, isFalse);
      final payload = repo.createdTemplates.single;
      expect(payload['company'], 7);
      expect(payload['module'], 'LOAN');
      expect(payload['name'], 'Standard');
      expect(payload['description'], 'd');
      expect(payload['is_active'], false);
      expect(payload['accent_color'], '#0f766e');
      expect(payload['body_font_size'], 9.5);
      expect(payload['show_letterhead'], false);
      expect(payload['show_company_logo'], false);
      expect((payload['blocks'] as List).first, {
        'type': 'letterhead',
        'show_logo': true,
        'show_address': true,
        'align': 'center',
      });
    });

    testWidgets('editing an existing template patches it', (tester) async {
      await host(tester);
      final editor = _editor(
        repo,
        template: ApplicationTemplateModel.fromJson(templateJson(id: 12)),
      );
      addTearDown(editor.dispose);
      editor.setName('Renamed');

      await editor.save();
      await settleToasts(tester);

      expect(repo.createdTemplates, isEmpty);
      expect(repo.updatedTemplates.single.$1, 12);
      expect(repo.updatedTemplates.single.$2['name'], 'Renamed');
    });

    testWidgets('a refusal keeps the draft dirty and lets the user try again', (
      tester,
    ) async {
      await host(tester);
      repo.saveError = ApiException(statusCode: 400, message: 'name taken');
      final editor = _editor(repo);
      addTearDown(editor.dispose);
      editor.setName('Standard');

      expect(await editor.save(), isNull);
      await settleToasts(tester);
      expect(editor.isDirty, isTrue);
      expect(editor.saving, isFalse);

      repo.saveError = null;
      expect(await editor.save(), isNotNull);
      await settleToasts(tester);
    });

    testWidgets('a viewer cannot save', (tester) async {
      await host(tester);
      final editor = _editor(repo, canSave: false);
      addTearDown(editor.dispose);
      editor.setName('x');

      expect(await editor.save(), isNull);
      expect(repo.createdTemplates, isEmpty);
    });
  });
}
