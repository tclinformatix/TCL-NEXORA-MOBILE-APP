import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/applicationTemplates/application_template_models.dart';
import 'package:nexora/models/payroll/bank_advice_models.dart';
import 'package:nexora/repositories/payrollRepositories/bank_advice_repository.dart';
import 'package:nexora/screens/applicationTemplates/utils/template_block_tile.dart';
import 'package:nexora/screens/applicationTemplates/utils/template_editor_sheet.dart';
import 'package:nexora/screens/payroll/bank_advice_template_editor_screen.dart';
import 'package:nexora/screens/payroll/utils/bank_advice_preview_paper.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/bank_advice_fixtures.dart';

/// What the editor route popped with; null until it is closed.
bool? _result;
bool _closed = false;

const double _pixelRatio = 2.875;

Future<FakeBankAdviceRepository> _open(
  WidgetTester tester, {
  FakeBankAdviceRepository? repository,
  BankAdviceTemplateModel? template,
  bool canSave = true,
}) async {
  // The sheet's peek height is scaled by the pixel ratio (tuned at 2.875).
  tester.view.physicalSize = const Size(420, 2400) * _pixelRatio;
  tester.view.devicePixelRatio = _pixelRatio;
  addTearDown(tester.view.reset);
  _result = null;
  _closed = false;

  final repo = repository ?? FakeBankAdviceRepository();
  await tester.pumpWidget(
    Provider<BankAdviceRepository>.value(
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
                        builder: (_) => BankAdviceTemplateEditorScreen(
                          args: BankAdviceTemplateEditorArgs(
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

BankAdviceTemplateModel _saved({int id = 1, String name = 'Standard'}) =>
    BankAdviceTemplateModel.fromJson(
      bankTemplateJson(
        id: id,
        name: name,
        blocks: [
          {'type': 'ref_date'},
          {'type': 'subject', 'text': 'Hello'},
          {'type': 'body', 'text': 'Please credit the accounts'},
          {'type': 'schedule_table'},
          {'type': 'signatory_block'},
        ],
      ),
    );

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

/// Opens one block's body by its header, scrolling it into view first.
Future<void> _expand(WidgetTester tester, String label) async {
  final header = find.descendant(
    of: find.byType(TemplateBlockTile),
    matching: find.text(label),
  );
  await tester.ensureVisible(header.first);
  await tester.pumpAndSettle();
  await tester.tap(header.first);
  await tester.pumpAndSettle();
}

List<String> _tileOrder(WidgetTester tester) => [
  for (final tile in tester.widgetList<TemplateBlockTile>(
    find.byType(TemplateBlockTile),
  ))
    tile.block.type,
];

/// The columns of the schedule in the last preview the server was asked for.
List<dynamic> _lastColumns(FakeBankAdviceRepository repo) {
  final blocks = repo.previewPayloads.last['blocks'] as List;
  return (blocks.firstWhere((b) => (b as Map)['type'] == 'schedule_table')
          as Map)['columns']
      as List;
}

void main() {
  group('opening', () {
    testWidgets(
      'a new layout opens on the Template tab, with the paper above',
      (tester) async {
        await _open(tester);

        expect(find.text('New Bank Advice Template'), findsOneWidget);
        expect(find.byType(BankAdvicePreviewPaper), findsOneWidget);
        expect(_label('Name *'), findsOneWidget);
        expect(find.byType(TemplateBlockTile), findsNothing);
      },
    );

    testWidgets('editing opens straight on the block list', (tester) async {
      await _open(tester, template: _saved());

      expect(_tileOrder(tester), [
        'ref_date',
        'subject',
        'body',
        'schedule_table',
        'signatory_block',
      ]);
      for (final label in [
        'Reference & Date',
        'Subject',
        'Instruction Body',
        'Employee Schedule',
        'Closing & Signature',
      ]) {
        expect(find.text(label), findsWidgets, reason: label);
      }
      // A collapsed block shows a line of its own text.
      expect(find.text('Hello'), findsOneWidget);
    });

    testWidgets('the paper draws what the server resolved', (tester) async {
      await _open(tester, template: _saved());

      final paper = tester.widget<BankAdvicePreviewPaper>(
        find.byType(BankAdvicePreviewPaper),
      );
      expect(paper.blocks.map((b) => b['type']), [
        'ref_date',
        'subject',
        'body',
        'schedule_table',
        'signatory_block',
      ]);
      expect(find.text('Ref: ADV/2026/0001'), findsOneWidget);
      expect(find.text('Date: 05 Nov 2026'), findsOneWidget);
      expect(find.text('Subject: resolved Hello'), findsOneWidget);
      expect(find.text('Ada Lovelace'), findsOneWidget);
      expect(find.text('Grace Hopper'), findsOneWidget);
    });

    testWidgets('the draft being refused is shown over the page', (
      tester,
    ) async {
      final repo = FakeBankAdviceRepository();
      await _open(tester, repository: repo, template: _saved());
      repo.previewHandler = (_) async => throw ApiException(
        statusCode: 400,
        message: 'Block 3: unknown placeholder(s) {{nope}}.',
      );

      await _expand(tester, 'Instruction Body');
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Please credit the accounts'),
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

  group('Template tool', () {
    testWidgets('has the letterhead switch, off, and the number format', (
      tester,
    ) async {
      await _open(tester);

      expect(find.text('Draw a letterhead'), findsOneWidget);
      final letterhead = tester.widget<SwitchListTile>(
        find.widgetWithText(SwitchListTile, 'Draw a letterhead'),
      );
      expect(letterhead.value, isFalse);
      expect(find.text('Number format'), findsOneWidget);
      expect(find.text('Lakh / Crore'), findsOneWidget);
      expect(find.text('Thousands'), findsOneWidget);
      expect(find.textContaining('20,83,301'), findsOneWidget);
      // There is no company-logo switch: that is an application letter's.
      expect(find.text('Company logo'), findsNothing);
    });

    testWidgets('the letterhead needs no new preview', (tester) async {
      final repo = await _open(tester);
      await tester.pumpAndSettle();
      repo.previewPayloads.clear();

      await tester.tap(
        find.widgetWithText(SwitchListTile, 'Draw a letterhead'),
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(_unsaved, findsOneWidget);
      expect(repo.previewPayloads, isEmpty);
    });

    testWidgets('another number format asks the server to render again', (
      tester,
    ) async {
      final repo = await _open(tester);
      await tester.pumpAndSettle();
      repo.previewPayloads.clear();

      await tester.tap(find.text('Thousands'));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(_unsaved, findsOneWidget);
      expect(repo.previewPayloads, isNotEmpty);
      expect(repo.previewPayloads.last['number_format'], 'INTERNATIONAL');
      expect(find.textContaining('2,083,301'), findsOneWidget);
    });

    testWidgets('a viewer cannot change anything', (tester) async {
      await _open(tester, template: _saved(), canSave: false);
      await _tool(tester, 'Template');

      final letterhead = tester.widget<SwitchListTile>(
        find.widgetWithText(SwitchListTile, 'Draw a letterhead'),
      );
      expect(letterhead.onChanged, isNull);
      expect(find.byTooltip('Save'), findsNothing);
      expect(find.byTooltip('Create'), findsNothing);
      expect(find.textContaining('view only'), findsOneWidget);
    });
  });

  group('Blocks tool', () {
    testWidgets('the schedule lists its columns in print order', (
      tester,
    ) async {
      await _open(tester, template: _saved());
      await _expand(tester, 'Employee Schedule');

      expect(find.text('Columns, in print order'), findsOneWidget);
      // The defaults come from the catalogue's schema.
      expect(find.text('S/L'), findsWidgets);
      expect(find.text('Name of the Employee'), findsWidgets);
      expect(find.text('Amount (Tk.)'), findsWidgets);
      expect(find.text('One table per location'), findsOneWidget);
      expect(find.text('Show the total row'), findsOneWidget);
    });

    testWidgets('adding a column sends it with the next preview', (
      tester,
    ) async {
      final repo = await _open(tester, template: _saved());
      await _expand(tester, 'Employee Schedule');

      await tester.ensureVisible(find.text('Add column'));
      await tester.tap(find.text('Add column'));
      await tester.pumpAndSettle();
      // Only the columns not yet on the table are offered.
      expect(find.text('Employee ID'), findsOneWidget);
      await tester.tap(find.text('Employee ID'));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(_lastColumns(repo), [
        'serial',
        'employee_name',
        'amount',
        'employee_code',
      ]);
      expect(_unsaved, findsOneWidget);
    });

    testWidgets('a column moves down, and goes', (tester) async {
      final repo = await _open(tester, template: _saved());
      await _expand(tester, 'Employee Schedule');

      await tester.tap(find.byTooltip('Move right').first);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(_lastColumns(repo), ['employee_name', 'serial', 'amount']);

      await tester.tap(find.byTooltip('Remove column').first);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(_lastColumns(repo), ['serial', 'amount']);
    });

    testWidgets('a schedule left with no column says it will not save', (
      tester,
    ) async {
      await _open(tester, template: _saved());
      await _expand(tester, 'Employee Schedule');

      for (var i = 0; i < 3; i++) {
        await tester.tap(find.byTooltip('Remove column').first);
        await tester.pumpAndSettle();
      }
      expect(find.textContaining('needs at least one column'), findsOneWidget);
    });

    testWidgets(
      'placeholders are offered only where the backend accepts them',
      (tester) async {
        await _open(tester, template: _saved());

        await _expand(tester, 'Reference & Date');
        expect(_label('Reference label'), findsOneWidget);
        expect(find.text('Insert placeholder'), findsNothing);

        await _expand(tester, 'Closing & Signature');
        expect(find.text('Insert placeholder'), findsNWidgets(4));
      },
    );

    testWidgets('a placeholder is inserted into the text and previewed', (
      tester,
    ) async {
      final repo = await _open(tester, template: _saved());
      await _expand(tester, 'Instruction Body');

      await tester.tap(find.text('Insert placeholder'));
      await tester.pumpAndSettle();
      expect(find.text('COMPANY'), findsOneWidget);
      await tester.tap(find.text('Company Name'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      final body =
          (repo.previewPayloads.last['blocks'] as List)[2]
              as Map<String, dynamic>;
      expect(body['text'], contains('{{company_name}}'));
    });

    testWidgets('the subject can be underlined or not', (tester) async {
      final repo = await _open(tester, template: _saved());
      await _expand(tester, 'Subject');

      await tester.tap(
        find.widgetWithText(SwitchListTile, 'Underline the subject'),
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      final subject =
          (repo.previewPayloads.last['blocks'] as List)[1]
              as Map<String, dynamic>;
      expect(subject['underline'], isFalse);
    });

    testWidgets('a spacer is added with its default height and stepped', (
      tester,
    ) async {
      final repo = await _open(tester, template: _saved());

      await tester.tap(find.text('Add block'));
      await tester.pumpAndSettle();
      // Singletons already on the page are not offered again.
      expect(find.text('Employee Schedule'), findsOneWidget);
      await tester.tap(find.text('Spacer'));
      await tester.pumpAndSettle();
      expect(_tileOrder(tester).last, 'spacer');
      expect(find.text('12 pt'), findsOneWidget);

      await tester.tap(find.byTooltip('Increase'));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('16 pt'), findsOneWidget);
      final spacer = (repo.previewPayloads.last['blocks'] as List).last as Map;
      expect(spacer['height'], 16);
    });
  });

  group('saving', () {
    testWidgets('creating sends the whole draft and closes with true', (
      tester,
    ) async {
      final repo = await _open(tester);

      await tester.enterText(
        find.descendant(
          of: find
              .byWidgetPredicate(
                (w) => w.runtimeType.toString() == 'CustomTextFormField',
              )
              .first,
          matching: find.byType(TextField),
        ),
        'Month End',
      );
      await tester.pump();
      await tester.tap(find.byTooltip('Create'));
      await tester.pumpAndSettle();
      await _settleToasts(tester);

      final payload = repo.createdTemplates.single;
      expect(payload['name'], 'Month End');
      expect(payload['company'], 7);
      expect(payload['number_format'], 'SOUTH_ASIAN');
      expect(payload['show_letterhead'], false);
      expect((payload['blocks'] as List), hasLength(5));
      expect(_closed, isTrue);
      expect(_result, isTrue);
    });

    testWidgets('a nameless layout is refused and the Template tab shown', (
      tester,
    ) async {
      final repo = await _open(tester, template: _saved(name: ''));
      await _tool(tester, 'Blocks');

      await tester.tap(find.byTooltip('Save'));
      await tester.pumpAndSettle();
      await _settleToasts(tester);

      expect(repo.updatedTemplates, isEmpty);
      expect(_closed, isFalse);
      // Taken to the tab with the name on it.
      expect(_label('Name *'), findsOneWidget);
      expect(find.text('Template name is required.'), findsWidgets);
    });

    testWidgets('editing patches the saved layout', (tester) async {
      final repo = await _open(tester, template: _saved(id: 9));
      await _tool(tester, 'Template');
      await tester.tap(
        find.widgetWithText(SwitchListTile, 'Draw a letterhead'),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Save'));
      await tester.pumpAndSettle();
      await _settleToasts(tester);

      expect(repo.updatedTemplates.single.$1, 9);
      expect(repo.updatedTemplates.single.$2['show_letterhead'], isTrue);
      expect(_result, isTrue);
    });

    testWidgets('the sample PDF is only for a layout that was saved', (
      tester,
    ) async {
      await _open(tester);
      expect(find.byTooltip('Sample PDF'), findsNothing);
    });

    testWidgets('a saved layout opens its sample PDF', (tester) async {
      final repo = await _open(tester, template: _saved(id: 4));
      await tester.tap(find.byTooltip('Sample PDF'));
      await tester.pumpAndSettle();
      expect(repo.calls, contains('pdf:4'));
    });

    testWidgets('leaving with changes asks first', (tester) async {
      await _open(tester, template: _saved());
      await _tool(tester, 'Template');
      await tester.tap(find.text('Thousands'));
      await tester.pumpAndSettle();

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.text('Discard changes?'), findsOneWidget);
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(_closed, isTrue);
    });
  });
}
