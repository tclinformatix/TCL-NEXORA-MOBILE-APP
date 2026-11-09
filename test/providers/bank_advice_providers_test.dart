import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/applicationTemplates/application_template_models.dart';
import 'package:nexora/models/payroll/bank_advice_models.dart';
import 'package:nexora/providers/payrollProviders/bank_advice_details_provider.dart';
import 'package:nexora/providers/payrollProviders/bank_advice_provider.dart';
import 'package:nexora/providers/payrollProviders/bank_advice_template_editor_provider.dart';
import 'package:nexora/providers/payrollProviders/bank_advice_templates_provider.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:toastification/toastification.dart';

import '../helpers/bank_advice_fixtures.dart';

const _debounce = Duration(milliseconds: 20);

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 80));

/// Saving and acting toast their outcome, which needs a mounted
/// ToastificationWrapper; the toast manager is global, so each test lets its
/// toast finish.
Future<void> _host(WidgetTester tester) => tester.pumpWidget(
  const ToastificationWrapper(child: MaterialApp(home: SizedBox())),
);

/// A toast animates in; it is on screen after about 600 ms of frames.
Future<void> _showToasts(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

class _GoneRepository extends FakeBankAdviceRepository {
  @override
  Future<BankAdviceModel> fetchAdvice(int id) async =>
      throw ApiException(statusCode: 404, message: 'gone');
}

void main() {
  late FakeBankAdviceRepository repo;

  setUp(() => repo = FakeBankAdviceRepository());

  group('the register', () {
    late BankAdviceProvider provider;

    setUp(() => provider = BankAdviceProvider(repository: repo));
    tearDown(() => provider.dispose());

    test('selects the first company and lists its letters', () async {
      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.loaded);
      expect(provider.selectedCompanyId, 7);
      expect(provider.listStatus, DataUiStatus.loaded);
      expect(provider.advices.map((a) => a.referenceNo), [
        'ADV/2026/0001',
        'ADV/2026/0002',
      ]);
      expect(repo.adviceQueries.single.companyId, 7);
    });

    test('another company re-reads the register for it', () async {
      await provider.fetchUtils();
      await provider.selectCompany(8);

      expect(provider.selectedCompanyId, 8);
      expect(repo.adviceQueries.last.companyId, 8);
      // Beta has no letters.
      expect(provider.listStatus, DataUiStatus.empty);

      // Choosing the company already selected changes nothing.
      final calls = repo.adviceQueries.length;
      await provider.selectCompany(8);
      expect(repo.adviceQueries, hasLength(calls));
    });

    test('a user who cannot read the company list sees every letter', () async {
      repo.companiesError = ApiException(statusCode: 403, message: 'no');
      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.loaded);
      expect(provider.companies, isEmpty);
      expect(provider.selectedCompanyId, isNull);
      expect(repo.adviceQueries.single.companyId, isNull);
      expect(provider.advices, hasLength(2));
    });

    test('any other failure to load companies is an error', () async {
      repo.companiesError = ApiException(statusCode: 500, message: 'boom');
      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.error);
      expect(provider.utilsError, 'boom');
      expect(repo.adviceQueries, isEmpty);
    });

    test('the filters go to the server and are counted', () async {
      await provider.fetchUtils();
      await provider.setStatus('ISSUED');
      await provider.setDateRange(from: '2026-11-01');
      await provider.setDateRange(to: '2026-11-30');
      await provider.handleSearch('  0002 ');

      final query = repo.adviceQueries.last;
      expect(query.status, 'ISSUED');
      expect(query.fromDate, '2026-11-01');
      expect(query.toDate, '2026-11-30');
      expect(query.search, '0002');
      expect(provider.activeFilterCount, 3);
      expect(provider.isFiltered, isTrue);
      expect(provider.advices.single.referenceNo, 'ADV/2026/0002');
    });

    test('searching for what is already searched asks nothing', () async {
      await provider.fetchUtils();
      await provider.handleSearch('0002');
      final calls = repo.adviceQueries.length;
      await provider.handleSearch('0002 ');
      expect(repo.adviceQueries, hasLength(calls));
    });

    test(
      'resetting the filters returns to the first company, unfiltered',
      () async {
        await provider.fetchUtils();
        await provider.selectCompany(8);
        await provider.setStatus('DRAFT');
        await provider.handleSearch('x');

        await provider.resetFilters();

        expect(provider.selectedCompanyId, 7);
        expect(provider.activeFilterCount, 0);
        expect(provider.searchQuery, isEmpty);
        expect(repo.adviceQueries.last.status, isNull);
        expect(provider.advices, hasLength(2));
      },
    );

    test('a failure is shown and can be retried', () async {
      repo.advicesHandler = (_) async =>
          throw ApiException(statusCode: 500, message: 'down');
      await provider.fetchUtils();
      expect(provider.listStatus, DataUiStatus.error);
      expect(provider.listError, 'down');

      repo.advicesHandler = null;
      await provider.fetchAdvices();
      expect(provider.listStatus, DataUiStatus.loaded);
    });

    test('a slower earlier answer never overwrites a newer one', () async {
      await provider.fetchUtils();
      final first = Completer<List<BankAdviceSummary>>();
      final second = Completer<List<BankAdviceSummary>>();
      final gates = [first, second];
      repo.advicesHandler = (_) => gates.removeAt(0).future;

      final slow = provider.setStatus('DRAFT');
      final fast = provider.setStatus('ISSUED');
      second.complete([BankAdviceSummary.fromJson(adviceSummaryJson(id: 9))]);
      await fast;
      first.complete([BankAdviceSummary.fromJson(adviceSummaryJson(id: 1))]);
      await slow;

      expect(provider.advices.single.id, 9);
    });

    test('resetting the provider forgets the last visit', () async {
      await provider.fetchUtils();
      await provider.setStatus('DRAFT');

      provider.resetDataAndState();

      expect(provider.advices, isEmpty);
      expect(provider.statusFilter, isEmpty);
      expect(provider.utilsStatus, DataUiStatus.initial);
      expect(provider.listStatus, DataUiStatus.initial);
    });
  });

  group('a letter', () {
    BankAdviceDetailsProvider open({
      bool update = true,
      bool delete = true,
      bool disbursement = true,
    }) => BankAdviceDetailsProvider(
      repository: repo,
      adviceId: 1,
      permissions: BankAdvicePermissions()
        ..view = true
        ..update = update
        ..delete = delete
        ..disbursement = disbursement,
    );

    test('loads the letter with its schedule', () async {
      final provider = open();
      addTearDown(provider.dispose);
      await provider.fetch();

      expect(provider.status, DataUiStatus.loaded);
      expect(provider.advice!.lines, hasLength(2));
      expect(provider.canOpenDisbursement, isTrue);
    });

    test('a failure to load is an error with the server message', () async {
      final provider = BankAdviceDetailsProvider(
        repository: _GoneRepository(),
        adviceId: 1,
      );
      addTearDown(provider.dispose);
      await provider.fetch();
      expect(provider.status, DataUiStatus.error);
      expect(provider.error, 'gone');
    });

    group('what may be done to it', () {
      Future<BankAdviceDetailsProvider> loaded(
        String status, {
        bool update = true,
        bool delete = true,
      }) async {
        repo.details[1] = adviceJson(status: status);
        final provider = open(update: update, delete: delete);
        addTearDown(provider.dispose);
        await provider.fetch();
        return provider;
      }

      test('a draft can be issued, cancelled and deleted', () async {
        final provider = await loaded('DRAFT');
        expect(provider.canIssue, isTrue);
        expect(provider.canCancel, isTrue);
        expect(provider.canDelete, isTrue);
      });

      test('an issued letter can be withdrawn but not deleted', () async {
        final provider = await loaded('ISSUED');
        expect(provider.canIssue, isFalse);
        expect(provider.canCancel, isTrue);
        expect(provider.canDelete, isFalse);
      });

      test('a letter that has been paid against can do nothing', () async {
        final provider = await loaded('DISBURSED');
        expect(provider.canIssue, isFalse);
        expect(provider.canCancel, isFalse);
        expect(provider.canDelete, isFalse);
      });

      test('a cancelled letter can do nothing', () async {
        final provider = await loaded('CANCELLED');
        expect(provider.canCancel, isFalse);
        expect(provider.canIssue, isFalse);
      });

      test('without the permissions there are no actions at all', () async {
        final provider = await loaded('DRAFT', update: false, delete: false);
        expect(provider.canIssue, isFalse);
        expect(provider.canCancel, isFalse);
        expect(provider.canDelete, isFalse);
      });
    });

    testWidgets('issuing re-reads the letter and warns about what the bank '
        'cannot credit', (tester) async {
      await _host(tester);
      repo.issueWarnings = ['1 employee(s) have no bank account number.'];
      final provider = open();
      addTearDown(provider.dispose);
      await provider.fetch();

      final ok = await provider.issue();
      await _showToasts(tester);

      expect(ok, isTrue);
      expect(repo.calls, contains('issue:1'));
      expect(provider.advice!.isIssued, isTrue);
      expect(provider.acting, isFalse);
      expect(
        find.text('1 employee(s) have no bank account number.'),
        findsOneWidget,
      );
      await _settleToasts(tester);
    });

    testWidgets('cancelling re-reads the letter', (tester) async {
      await _host(tester);
      final provider = open();
      addTearDown(provider.dispose);
      await provider.fetch();

      expect(await provider.cancel(), isTrue);
      expect(provider.advice!.isCancelled, isTrue);
      await _settleToasts(tester);
    });

    testWidgets('a refusal is toasted and leaves the letter as it was', (
      tester,
    ) async {
      await _host(tester);
      repo.actionError = ApiException(
        statusCode: 400,
        message: 'Reverse the payroll disbursement first.',
      );
      final provider = open();
      addTearDown(provider.dispose);
      await provider.fetch();

      expect(await provider.cancel(), isFalse);
      await _showToasts(tester);
      expect(
        find.text('Reverse the payroll disbursement first.'),
        findsOneWidget,
      );
      expect(provider.advice!.isDraft, isTrue);
      expect(provider.acting, isFalse);
      await _settleToasts(tester);
    });

    testWidgets('deleting a draft reports success', (tester) async {
      await _host(tester);
      final provider = open();
      addTearDown(provider.dispose);
      await provider.fetch();

      expect(await provider.delete(), isTrue);
      expect(repo.calls, contains('delete-advice:1'));
      await _settleToasts(tester);
    });

    test('opening the letter asks the repository for its PDF', () async {
      final provider = open();
      addTearDown(provider.dispose);
      await provider.fetch();
      await provider.openLetter();
      expect(repo.calls, contains('letter:1'));
    });
  });

  group('the layouts', () {
    late BankAdviceTemplatesProvider provider;

    setUp(() => provider = BankAdviceTemplatesProvider(repository: repo));
    tearDown(() => provider.dispose());

    test(
      'load the first company\'s layouts and the editor catalogue',
      () async {
        await provider.fetchUtils();

        expect(provider.selectedCompanyId, 7);
        expect(provider.templatesStatus, DataUiStatus.loaded);
        expect(provider.templates.map((t) => t.name), [
          'Standard',
          'Short Form',
        ]);
        expect(provider.catalogueStatus, DataUiStatus.loaded);
        expect(provider.catalogue!.scheduleColumns, isNotEmpty);
      },
    );

    test('a company with none is empty', () async {
      await provider.fetchUtils();
      await provider.selectCompany(8);
      expect(provider.templatesStatus, DataUiStatus.empty);
    });

    test(
      'a failed catalogue is fetched again when the editor needs it',
      () async {
        repo.catalogue = {'placeholders': []};
        await provider.fetchUtils();
        expect(repo.catalogueFetches, 1);

        // A catalogue that did load is not fetched twice.
        expect(await provider.ensureCatalogue(), isNotNull);
        expect(repo.catalogueFetches, 1);
      },
    );

    testWidgets('make default, duplicate and delete act, then re-read', (
      tester,
    ) async {
      await _host(tester);
      await provider.fetchUtils();
      final second = provider.templates[1];

      expect(await provider.setDefaultTemplate(second), isTrue);
      expect(provider.templates.singleWhere((t) => t.isDefault).id, 2);

      expect(await provider.duplicateTemplate(second), isTrue);
      expect(provider.templates, hasLength(3));

      expect(await provider.deleteTemplate(second), isTrue);
      expect(provider.templates.map((t) => t.id), isNot(contains(2)));
      expect(provider.busyTemplateId, isNull);
      await _settleToasts(tester);
    });

    testWidgets('a layout that issued letters are printed from stays', (
      tester,
    ) async {
      await _host(tester);
      repo.actionError = ApiException(
        statusCode: 400,
        message: '3 issued advice(s) are rendered from this template.',
      );
      await provider.fetchUtils();

      expect(await provider.deleteTemplate(provider.templates.first), isFalse);
      await _showToasts(tester);
      expect(
        find.textContaining('3 issued advice(s) are rendered'),
        findsOneWidget,
      );
      expect(provider.templates, hasLength(2));
      await _settleToasts(tester);
    });
  });

  group('the layout editor', () {
    BankAdviceTemplateEditorProvider editor({
      BankAdviceTemplateModel? template,
      bool canSave = true,
    }) => BankAdviceTemplateEditorProvider(
      repository: repo,
      companyId: 7,
      catalogue: bankTestCatalogue(),
      template: template,
      canSave: canSave,
      typingDebounce: _debounce,
      changeDebounce: _debounce,
    );

    List<String> types(BankAdviceTemplateEditorProvider p) => [
      for (final b in p.blocks) b.type,
    ];

    test(
      'a new layout starts from the catalogue and previews at once',
      () async {
        final provider = editor();
        addTearDown(provider.dispose);

        expect(provider.isNew, isTrue);
        expect(types(provider), [
          'ref_date',
          'subject',
          'body',
          'schedule_table',
          'signatory_block',
        ]);
        expect(provider.isDirty, isFalse);
        expect(provider.showLetterhead, isFalse);
        expect(provider.numberFormat, BankAdviceNumberFormat.southAsian);
        expect(provider.accentColorHex, kBankAdviceAccentColor);

        await pumpEventQueue();
        expect(repo.previewPayloads, hasLength(1));
        expect(provider.hasPreview, isTrue);
      },
    );

    test('blocks are seeded from the catalogue\'s own defaults', () async {
      final provider = editor();
      addTearDown(provider.dispose);

      // The schedule in the catalogue lists three columns; the local mirror has
      // seven. The catalogue wins.
      final table = provider.blocks.firstWhere(
        (b) => b.type == 'schedule_table',
      );
      expect(table.list('columns'), ['serial', 'employee_name', 'amount']);
      expect(table.flag('show_totals'), isTrue);

      final id = provider.addBlock('note')!;
      expect(provider.blocks.last.id, id);
      expect(provider.blocks.last.text('text'), '');
    });

    test('the local defaults stand in for a catalogue without them', () async {
      final provider = BankAdviceTemplateEditorProvider(
        repository: repo,
        companyId: 7,
        catalogue: TemplateCatalogue.fromJson(
          {...bankCatalogueJson()}..remove('block_schema'),
        ),
        canSave: true,
      );
      addTearDown(provider.dispose);

      final table = provider.blocks.firstWhere(
        (b) => b.type == 'schedule_table',
      );
      expect(table.list('columns'), contains('account_number'));
    });

    test('a singleton on the page is no longer offered', () async {
      final provider = editor();
      addTearDown(provider.dispose);

      expect(provider.addableBlockTypes, isNot(contains('schedule_table')));
      expect(provider.addableBlockTypes, isNot(contains('subject')));
      expect(
        provider.addableBlockTypes,
        containsAll(['note', 'spacer', 'recipient']),
      );
      expect(provider.addBlock('schedule_table'), isNull);

      provider.removeBlock(
        provider.blocks.firstWhere((b) => b.type == 'schedule_table').id,
      );
      expect(provider.addableBlockTypes, contains('schedule_table'));
    });

    test('an existing layout loads its own meta and blocks', () async {
      final provider = editor(
        template: BankAdviceTemplateModel.fromJson(
          bankTemplateJson(
            name: 'Mine',
            accent: '#be123c',
            numberFormat: 'INTERNATIONAL',
            letterhead: true,
            blocks: [
              {'type': 'schedule_table', 'heading': 'Staff'},
            ],
          ),
        ),
      );
      addTearDown(provider.dispose);

      expect(provider.name, 'Mine');
      expect(provider.accentColorHex, '#be123c');
      expect(provider.numberFormat, BankAdviceNumberFormat.international);
      expect(provider.showLetterhead, isTrue);
      // Keys the stored block lacks come from the defaults.
      expect(provider.blocks.single.text('heading'), 'Staff');
      expect(provider.blocks.single.flag('show_totals'), isTrue);
    });

    test(
      'the number format changes every figure, so it asks the server',
      () async {
        final provider = editor();
        addTearDown(provider.dispose);
        await pumpEventQueue();
        repo.previewPayloads.clear();

        provider.setNumberFormat(BankAdviceNumberFormat.international);
        expect(provider.isDirty, isTrue);
        await _settle();

        expect(repo.previewPayloads, hasLength(1));
        expect(
          repo.previewPayloads.single['number_format'],
          BankAdviceNumberFormat.international,
        );
      },
    );

    test(
      'the letterhead, the accent and the font size need no round trip',
      () async {
        final provider = editor();
        addTearDown(provider.dispose);
        await pumpEventQueue();
        repo.previewPayloads.clear();

        provider.setShowLetterhead(true);
        provider.setAccentColor('#0f766e');
        provider.setBodyFontSize(11);
        await _settle();

        expect(provider.isDirty, isTrue);
        expect(repo.previewPayloads, isEmpty);
      },
    );

    test('the same number format again changes nothing', () async {
      final provider = editor();
      addTearDown(provider.dispose);
      provider.setNumberFormat(BankAdviceNumberFormat.southAsian);
      expect(provider.isDirty, isFalse);
    });

    test(
      'the preview payload is the draft, with the format and no module',
      () async {
        final provider = editor();
        addTearDown(provider.dispose);
        provider.setName('  Draft one ');

        final payload = provider.buildPreviewPayload();
        expect(payload['company'], 7);
        expect(payload['name'], 'Draft one');
        expect(payload['number_format'], 'SOUTH_ASIAN');
        expect(payload['show_letterhead'], false);
        expect(payload.containsKey('module'), isFalse);
        expect(payload.containsKey('show_company_logo'), isFalse);
        expect((payload['blocks'] as List), hasLength(5));
      },
    );

    testWidgets('create sends the whole draft', (tester) async {
      await _host(tester);
      final provider = editor();
      addTearDown(provider.dispose);
      provider.setName('  Standard  ');
      provider.setDescription('d');
      provider.setActive(false);
      provider.setAccentColor('#0f766e');
      provider.setBodyFontSize(9.5);
      provider.setShowLetterhead(true);
      provider.setNumberFormat(BankAdviceNumberFormat.international);

      final saved = await provider.save();
      await _settleToasts(tester);

      expect(saved, isNotNull);
      expect(provider.isDirty, isFalse);
      final payload = repo.createdTemplates.single;
      expect(payload['company'], 7);
      expect(payload['name'], 'Standard');
      expect(payload['description'], 'd');
      expect(payload['is_active'], false);
      expect(payload['accent_color'], '#0f766e');
      expect(payload['body_font_size'], 9.5);
      expect(payload['show_letterhead'], true);
      expect(payload['number_format'], 'INTERNATIONAL');
      expect((payload['blocks'] as List).first, {
        'type': 'ref_date',
        'show_ref': true,
        'ref_label': 'Ref',
        'show_date': true,
        'date_label': 'Date',
      });
    });

    testWidgets('editing an existing layout patches it', (tester) async {
      await _host(tester);
      final provider = editor(
        template: BankAdviceTemplateModel.fromJson(bankTemplateJson(id: 12)),
      );
      addTearDown(provider.dispose);
      provider.setName('Renamed');

      final saved = await provider.save();
      await _settleToasts(tester);

      expect(saved, isA<BankAdviceTemplateModel>());
      expect(repo.createdTemplates, isEmpty);
      expect(repo.updatedTemplates.single.$1, 12);
      expect(repo.updatedTemplates.single.$2['name'], 'Renamed');
    });

    testWidgets('a nameless layout is refused locally', (tester) async {
      await _host(tester);
      final provider = editor();
      addTearDown(provider.dispose);

      expect(await provider.save(), isNull);
      await _settleToasts(tester);
      expect(provider.nameError, isNotNull);
      expect(repo.createdTemplates, isEmpty);
    });

    testWidgets('a refusal keeps the draft dirty so it can be tried again', (
      tester,
    ) async {
      await _host(tester);
      repo.saveError = ApiException(statusCode: 400, message: 'name taken');
      final provider = editor();
      addTearDown(provider.dispose);
      provider.setName('Standard');

      expect(await provider.save(), isNull);
      await _settleToasts(tester);
      expect(provider.isDirty, isTrue);
      expect(provider.saving, isFalse);

      repo.saveError = null;
      expect(await provider.save(), isNotNull);
      await _settleToasts(tester);
    });

    test('a viewer cannot save', () async {
      final provider = editor(canSave: false);
      addTearDown(provider.dispose);
      provider.setName('x');
      expect(await provider.save(), isNull);
      expect(repo.createdTemplates, isEmpty);
    });

    test('the sample PDF is for a layout that was saved', () async {
      final unsaved = editor();
      addTearDown(unsaved.dispose);
      await unsaved.openSamplePdf();
      expect(repo.calls, isNot(contains(startsWith('pdf:'))));

      final saved = editor(
        template: BankAdviceTemplateModel.fromJson(bankTemplateJson(id: 5)),
      );
      addTearDown(saved.dispose);
      await saved.openSamplePdf();
      expect(repo.calls, contains('pdf:5'));
    });
  });
}
