import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/requisitionManagement/summarizer_models.dart';
import 'package:nexora/providers/requisitionManagementProviders/requisition_summarizer_provider.dart';
import 'package:nexora/repositories/requisitionManagementRepositories/requisition_repository.dart';
import 'package:nexora/routes/app_navigation.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/requisitionManagement/modals/summarizer_insights_modal.dart';
import 'package:nexora/screens/requisitionManagement/modals/top_sheet_edit_modal.dart';
import 'package:nexora/screens/requisitionManagement/requisition_summarizer_screen.dart';
import 'package:nexora/screens/requisitionManagement/utils/summarizer_widgets.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:provider/provider.dart';

import '../helpers/requisition_fixtures.dart';
import '../helpers/requisition_test_app.dart';
import '../helpers/summarizer_fixtures.dart';

Future<void> _open(
  WidgetTester tester,
  FakeSummarizerApi api, {
  Set<String> denied = const {},
  FakeDownloadManager? downloads,
}) => openRequisitionPage(
  tester,
  api,
  const RequisitionSummarizerScreen(),
  denied: denied,
  downloads: downloads,
);

/// The query of the latest request for the sheet.
Map<String, dynamic> _lastQuery(FakeSummarizerApi api) =>
    api.callsTo(ApiEndpoints.topSheetList).last.query;

/// What the latest run was asked for.
Map<String, dynamic>? _lastRun(FakeSummarizerApi api) =>
    api.callsTo(ApiEndpoints.topSheetSummarize).last.data;

RequisitionSummarizerProvider _provider(WidgetTester tester) => tester
    .element(find.byType(RequisitionSummarizerScreen))
    .read<RequisitionSummarizerProvider>();

/// The card of the project named [name].
Finder _card(String name) =>
    find.ancestor(of: find.text(name), matching: find.byType(TopSheetCard));

Future<void> _rowMenu(WidgetTester tester, String name, String action) async {
  await tap(
    tester,
    find.descendant(
      of: _card(name),
      matching: find.byTooltip('Summary actions'),
    ),
  );
  await tester.tap(find.text(action).last);
  await _frames(tester);
}

/// A few frames. A running summary animates for as long as it runs, so there
/// is nothing to settle to.
Future<void> _frames(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Picks [tooltip] from the open actions button without waiting for the run
/// it may start.
Future<void> _startFromFab(WidgetTester tester, String tooltip) async {
  await tap(tester, find.byTooltip('Open Actions'));
  await tester.tap(find.byTooltip(tooltip));
  await tester.pump();
}

/// Moves the fake clock on to the next time the run is asked about.
Future<void> _nextPoll(
  WidgetTester tester, [
  Duration after = RequisitionSummarizerProvider.fastPoll,
]) async {
  await tester.pump(after);
  await tester.pump();
}

Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is CustomTextFormField && w.label == label,
  ),
  matching: find.byType(TextFormField),
);

Finder _button(String label) => find.ancestor(
  of: find.text(label),
  matching: find.bySubtype<ButtonStyleButton>(),
);

/// Stands in for the site requisitions page, showing the day it was given.
void _stubDailySite() {
  AppNavigation.routeTableOverride = {
    AppRoutes.dailySiteRequisitions: (context) =>
        Text('daily site ${ModalRoute.of(context)!.settings.arguments}'),
  };
  addTearDown(() => AppNavigation.routeTableOverride = null);
}

void main() {
  setUp(AppNavigation.reset);

  group('the top sheet', () {
    testWidgets("opens on today's summaries with their totals", (tester) async {
      final api = FakeSummarizerApi();
      await _open(tester, api);

      expect(_lastQuery(api), {'company_id': 'co-1', 'date': '2026-12-10'});
      expect(api.callsTo(ApiEndpoints.summarizerUtils).single.query, {
        'static': 'true',
      });
      expect(find.text('Tanvir Ltd'), findsOneWidget);
      expect(find.text('Grand Total · 3 projects'), findsOneWidget);
      expect(find.text('14,800'), findsOneWidget);
      expect(find.text('13,800'), findsOneWidget);
      expect(find.text('1 new to summarize'), findsOneWidget);
      expect(find.text('Diesel 100 ltr at 110 = 11,000.'), findsOneWidget);
      expect(
        find.text('Remarks: Urgent delivery', findRichText: true),
        findsOneWidget,
      );
    });

    testWidgets('marks how each summary came to be', (tester) async {
      await _open(tester, FakeSummarizerApi());

      Finder on(String name, String label) =>
          find.descendant(of: _card(name), matching: find.text(label));
      expect(on('Gulshan Heights', 'Edited manually'), findsOneWidget);
      expect(on('Gulshan Heights', 'Lines changed'), findsOneWidget);
      expect(on('Banani Plaza', 'Exact figures'), findsOneWidget);
      expect(on('Rampura Tower', 'Lines changed'), findsNothing);
    });

    testWidgets('says when a row has nothing written, or failed', (
      tester,
    ) async {
      await _open(
        tester,
        FakeSummarizerApi(
          rows: [topSheetRowJson(id: 1, particulars: null, status: 'FAILED')],
        ),
      );

      expect(find.text('No summary written'), findsOneWidget);
      expect(find.text('Not updated'), findsOneWidget);
    });

    testWidgets('offers to generate what is waiting', (tester) async {
      final api = FakeSummarizerApi(rows: [], unsummarized: 2);
      await _open(tester, api);

      expect(
        find.text(
          '2 projects have site requisitions on 10 Dec 2026 waiting to be '
          'summarized.',
        ),
        findsOneWidget,
      );
      await tester.tap(_button('Generate Summaries'));
      await tester.pump();

      expect(_lastRun(api), {'date': '2026-12-10', 'force': false});
      expect(find.text('Warming up the summarizer...'), findsOneWidget);
      _provider(tester).stopPolling();
    });

    testWidgets('does not offer to generate without the permission', (
      tester,
    ) async {
      await _open(
        tester,
        FakeSummarizerApi(rows: [], unsummarized: 1),
        denied: {'top-sheet:create'},
      );

      expect(
        find.textContaining('1 project has site requisitions'),
        findsOneWidget,
      );
      expect(find.text('Generate Summaries'), findsNothing);
    });

    testWidgets('a day with nothing on it leads to the site requisitions', (
      tester,
    ) async {
      _stubDailySite();
      await _open(tester, FakeSummarizerApi(rows: [], unsummarized: 0));

      expect(
        find.text('There are no site requisitions on 10 Dec 2026 yet.'),
        findsOneWidget,
      );
      await tap(tester, _button('Open Daily Site Requisitions'));

      expect(find.text('daily site 2026-12-10'), findsOneWidget);
    });

    testWidgets("links to the same day's site requisitions", (tester) async {
      _stubDailySite();
      await _open(tester, FakeSummarizerApi());

      await tap(tester, find.byTooltip('Daily Site Requisitions'));

      expect(find.text('daily site 2026-12-10'), findsOneWidget);
    });

    testWidgets('retries a sheet that failed to load', (tester) async {
      final api = FakeSummarizerApi()
        ..failures[ApiEndpoints.topSheetList] = 'Top sheet unavailable';
      await _open(tester, api);

      expect(find.text('Top sheet unavailable'), findsOneWidget);
      api.failures.clear();
      await tap(tester, find.text('Retry'));

      expect(find.text('Rampura Tower'), findsOneWidget);
    });

    testWidgets('retries a company that failed to load', (tester) async {
      final api = FakeSummarizerApi()
        ..failures[ApiEndpoints.summarizerUtils] = 'Utils unavailable';
      await _open(tester, api);

      expect(find.text('Utils unavailable'), findsOneWidget);
      api.failures.clear();
      await tap(tester, find.text('Retry'));

      expect(find.text('Rampura Tower'), findsOneWidget);
    });

    testWidgets('says so when the user has no company', (tester) async {
      await _open(tester, FakeSummarizerApi()..noCompanies = true);

      expect(find.text('No company is available to you.'), findsOneWidget);
    });

    testWidgets('pulling down fetches the sheet again', (tester) async {
      final api = FakeSummarizerApi();
      await _open(tester, api);
      api.rows = [topSheetRowJson(id: 9, name: 'New Project')];

      await tester.fling(
        find.text('Rampura Tower'),
        const Offset(0, 900),
        1000,
      );
      await tester.pumpAndSettle();

      expect(find.text('New Project'), findsOneWidget);
    });
  });

  group('permissions', () {
    for (final feature in ['requisition-summarizer', 'top-sheet']) {
      testWidgets('without $feature view nothing is fetched', (tester) async {
        final api = FakeSummarizerApi();
        await _open(tester, api, denied: {'$feature:view'});

        expect(find.byType(NoPermissionDialog), findsOneWidget);
        expect(api.calls, isEmpty);
      });
    }

    testWidgets('a viewer is offered nothing but the sheet', (tester) async {
      final api = FakeSummarizerApi();
      await _open(
        tester,
        api,
        denied: {
          'create',
          'update',
          'export',
          'audit-view',
          'audit-view-model',
          'daily-site-requisitions:view',
        },
      );

      expect(find.text('Rampura Tower'), findsOneWidget);
      expect(find.byTooltip('Summary actions'), findsNothing);
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.byTooltip('Daily Site Requisitions'), findsNothing);
      // The run's status is only answered to those who may start one.
      expect(api.statusCalls, 0);
    });
  });

  group('choosing the day', () {
    testWidgets('steps to the days either side and back to today', (
      tester,
    ) async {
      final api = FakeSummarizerApi();
      await _open(tester, api);

      await tap(tester, find.byTooltip('Previous day'));
      expect(_lastQuery(api)['date'], '2026-12-09');
      expect(api.callsTo(ApiEndpoints.topSheetSummarizeStatus).last.query, {
        'date': '2026-12-09',
      });

      await tap(tester, find.byTooltip('Next day'));
      await tap(tester, find.byTooltip('Next day'));
      expect(_lastQuery(api)['date'], '2026-12-11');

      await tap(tester, find.text('Today'));
      expect(_lastQuery(api)['date'], '2026-12-10');
    });

    testWidgets('picks one from the calendar', (tester) async {
      final api = FakeSummarizerApi();
      await _open(tester, api);

      await tap(tester, find.textContaining('10 Dec 2026'));
      await tap(tester, find.text('3').last);
      await tap(tester, find.text('OK'));

      expect(_lastQuery(api)['date'], '2026-12-03');
    });

    testWidgets('opens on the day a link names', (tester) async {
      final api = FakeSummarizerApi();
      await openRequisitionPage(tester, api, const Scaffold());

      AppRoutes.navigatorKey.currentState!.push(
        MaterialPageRoute<void>(
          settings: const RouteSettings(arguments: '2026-12-07'),
          builder: (_) => const RequisitionSummarizerScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(_lastQuery(api)['date'], '2026-12-07');
    });

    testWidgets('searches the summaries', (tester) async {
      final api = FakeSummarizerApi();
      await _open(tester, api);

      await tester.enterText(find.byType(TextFormField), 'banani');
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(_lastQuery(api)['search'], 'banani');
      expect(find.text('Grand Total · 1 project'), findsOneWidget);
      expect(find.text('Rampura Tower'), findsNothing);

      await tester.enterText(find.byType(TextFormField), 'nothing like it');
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('No summaries match your search.'), findsOneWidget);

      await tap(tester, find.byTooltip('Clear search'));
      expect(_lastQuery(api).containsKey('search'), isFalse);
      expect(find.text('Rampura Tower'), findsOneWidget);
    });
  });

  group('generating', () {
    testWidgets('follows the run and says what it did', (tester) async {
      final api = FakeSummarizerApi();
      await _open(tester, api);
      api.jobs = [
        runningJobJson(),
        runningJobJson(done: 3, completed: [1]),
        finishedJobJson(),
      ];
      final loads = api.callsTo(ApiEndpoints.topSheetList).length;

      await _startFromFab(tester, 'Update Changed Summaries');
      expect(_lastRun(api), {'date': '2026-12-10', 'force': false});
      expect(find.text('Warming up the summarizer...'), findsOneWidget);

      await _nextPoll(tester, RequisitionSummarizerProvider.firstPollDelay);
      expect(find.text('Writing the top sheet...'), findsOneWidget);
      expect(find.text('25%'), findsOneWidget);
      expect(
        find.text('1/4 lines written · CPU mode · 1m 15s · about 45s left'),
        findsOneWidget,
      );
      expect(find.text('Writing'), findsOneWidget);
      expect(find.text('Queued'), findsOneWidget);

      // A project finishing brings its row in.
      await _nextPoll(tester);
      expect(find.text('75%'), findsOneWidget);
      expect(api.callsTo(ApiEndpoints.topSheetList).length, loads + 1);

      await _nextPoll(tester);
      await _frames(tester);
      expect(
        find.text('Top sheet ready: 2 written, 1 unchanged'),
        findsOneWidget,
      );
      expect(find.byType(SummarizeProgressCard), findsNothing);
      expect(api.callsTo(ApiEndpoints.topSheetList).length, loads + 2);
      await settleToasts(tester);
    });

    testWidgets('can rewrite every summary', (tester) async {
      final api = FakeSummarizerApi();
      await _open(tester, api);
      api.jobs = [runningJobJson()];

      await _startFromFab(tester, 'Rewrite Every Summary');

      expect(_lastRun(api), {'date': '2026-12-10', 'force': true});
      _provider(tester).stopPolling();
    });

    testWidgets('can regenerate one summary', (tester) async {
      final api = FakeSummarizerApi();
      await _open(tester, api);
      api.jobs = [runningJobJson()];

      await _rowMenu(tester, 'Banani Plaza', 'Regenerate Summary');

      expect(_lastRun(api), {
        'date': '2026-12-10',
        'force': true,
        'header_ids': [3],
      });
      _provider(tester).stopPolling();
    });

    testWidgets('asks before replacing a summary written by hand', (
      tester,
    ) async {
      final api = FakeSummarizerApi();
      await _open(tester, api);
      api.jobs = [runningJobJson()];

      await _rowMenu(tester, 'Gulshan Heights', 'Regenerate Summary');
      expect(
        find.textContaining('Gulshan Heights was edited by hand'),
        findsOneWidget,
      );
      await tap(tester, find.text('Cancel'));
      expect(api.callsTo(ApiEndpoints.topSheetSummarize), isEmpty);

      await _rowMenu(tester, 'Gulshan Heights', 'Regenerate Summary');
      await tester.tap(_button('Regenerate'));
      await _frames(tester);

      expect(_lastRun(api)?['header_ids'], [2]);
      _provider(tester).stopPolling();
    });

    testWidgets('says why a run could not start', (tester) async {
      final api = FakeSummarizerApi()
        ..failures[ApiEndpoints.topSheetSummarize] =
            'Summarization is already in progress';
      await _open(tester, api);

      await _startFromFab(tester, 'Update Changed Summaries');
      await _frames(tester);

      expect(find.text('Summarization is already in progress'), findsOneWidget);
      expect(find.byType(SummarizeProgressCard), findsNothing);
      await settleToasts(tester);
    });

    testWidgets('picks up a run somebody else started', (tester) async {
      final api = FakeSummarizerApi();
      await _open(tester, api);
      api.jobs = [runningJobJson()];

      await tester.tap(find.byTooltip('Previous day'));
      await _frames(tester);

      expect(find.byType(SummarizeProgressCard), findsOneWidget);
      // Nothing can be started or exported over it, which leaves the history
      // as the only action.
      expect(find.byTooltip('View All Summary History'), findsOneWidget);
      expect(find.byTooltip('Open Actions'), findsNothing);
      _provider(tester).stopPolling();
    });

    testWidgets('does not announce a run that finished earlier', (
      tester,
    ) async {
      final api = FakeSummarizerApi()..jobs = [finishedJobJson()];
      await _open(tester, api);

      expect(find.textContaining('Top sheet ready'), findsNothing);
      expect(find.byType(SummarizeProgressCard), findsNothing);
      expect(api.statusCalls, 1);
    });

    for (final (state, message, toast) in [
      ('FAILED', 'The worker stopped', 'The worker stopped'),
      ('FAILED', '', 'Summarizing failed'),
      ('PARTIAL', '', 'Top sheet ready: 1 written, 1 failed'),
    ]) {
      testWidgets('reports a $state run as "$toast"', (tester) async {
        final api = FakeSummarizerApi();
        await _open(tester, api);
        api.jobs = [
          finishedJobJson(
            state: state,
            message: message,
            written: 1,
            reused: 0,
            failed: 1,
          ),
        ];

        await _startFromFab(tester, 'Update Changed Summaries');
        await _nextPoll(tester, RequisitionSummarizerProvider.firstPollDelay);
        await _frames(tester);

        expect(find.text(toast), findsOneWidget);
        await settleToasts(tester);
      });
    }

    testWidgets('asks less often while nothing moves', (tester) async {
      final api = FakeSummarizerApi();
      await _open(tester, api);
      api.jobs = [runningJobJson()];
      await _startFromFab(tester, 'Update Changed Summaries');
      await _nextPoll(tester, RequisitionSummarizerProvider.firstPollDelay);
      await _nextPoll(tester);
      final asked = api.statusCalls;

      // Unchanged, so the next question waits longer than the fast interval.
      await _nextPoll(tester);
      expect(api.statusCalls, asked);
      await _nextPoll(tester, const Duration(milliseconds: 600));
      expect(api.statusCalls, asked + 1);
      _provider(tester).stopPolling();
    });

    testWidgets('keeps asking after a question goes unanswered', (
      tester,
    ) async {
      final api = FakeSummarizerApi();
      await _open(tester, api);
      api.failures[ApiEndpoints.topSheetSummarizeStatus] = 'Busy';
      await _startFromFab(tester, 'Update Changed Summaries');
      await _nextPoll(tester, RequisitionSummarizerProvider.firstPollDelay);
      expect(find.byType(SummarizeProgressCard), findsOneWidget);

      api.failures.clear();
      api.jobs = [finishedJobJson()];
      await _nextPoll(tester, RequisitionSummarizerProvider.slowPoll);
      await _frames(tester);

      expect(find.byType(SummarizeProgressCard), findsNothing);
      await settleToasts(tester);
    });

    testWidgets('stops asking while the app is in the background', (
      tester,
    ) async {
      final api = FakeSummarizerApi();
      await _open(tester, api);
      api.jobs = [runningJobJson()];
      await _startFromFab(tester, 'Update Changed Summaries');
      await _nextPoll(tester, RequisitionSummarizerProvider.firstPollDelay);
      final asked = api.statusCalls;

      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump(const Duration(minutes: 1));
      expect(api.statusCalls, asked);

      for (final state in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump();
      expect(api.statusCalls, asked + 1);
      _provider(tester).stopPolling();
    });

    testWidgets('stops asking once the page is left', (tester) async {
      final api = FakeSummarizerApi();
      await _open(tester, api);
      api.jobs = [runningJobJson()];
      await _startFromFab(tester, 'Update Changed Summaries');
      await _nextPoll(tester, RequisitionSummarizerProvider.firstPollDelay);
      final asked = api.statusCalls;

      AppRoutes.navigatorKey.currentState!.pushReplacementNamed('/elsewhere');
      await tester.pumpAndSettle();
      await tester.pump(const Duration(minutes: 1));

      expect(api.statusCalls, asked);
    });

    testWidgets("another day does not show this day's run", (tester) async {
      final api = FakeSummarizerApi();
      await _open(tester, api);
      api.jobs = [runningJobJson(), idleJobJson()];
      await _startFromFab(tester, 'Update Changed Summaries');
      await _nextPoll(tester, RequisitionSummarizerProvider.firstPollDelay);
      expect(find.byType(SummarizeProgressCard), findsOneWidget);

      await tap(tester, find.byTooltip('Previous day'));

      expect(find.byType(SummarizeProgressCard), findsNothing);
    });
  });

  group('editing a summary', () {
    Future<void> openEdit(WidgetTester tester, FakeSummarizerApi api) async {
      await _open(tester, api);
      await _rowMenu(tester, 'Rampura Tower', 'Edit');
      await tester.pumpAndSettle();
    }

    testWidgets('saves the particulars and remarks', (tester) async {
      final api = FakeSummarizerApi();
      await openEdit(tester, api);

      await tester.enterText(_field('Particulars'), ' Diesel for the week ');
      await tester.enterText(_field('Remarks'), 'Checked');
      await tester.tap(_button('Save Changes'));
      await _frames(tester);
      expect(find.text('Summary updated'), findsOneWidget);
      await settleToasts(tester);

      expect(api.callsTo(ApiEndpoints.topSheetRowUpdate('1')).single.data, {
        'particulars': 'Diesel for the week',
        'remarks': 'Checked',
      });
      expect(find.byType(TopSheetEditModal), findsNothing);
      expect(find.text('Diesel for the week'), findsOneWidget);
      expect(find.text('Edited manually'), findsNWidgets(2));
    });

    testWidgets('stays open when the server refuses', (tester) async {
      final api = FakeSummarizerApi()
        ..failures[ApiEndpoints.topSheetRowUpdate('1')] = 'Not allowed';
      await openEdit(tester, api);

      await tester.tap(_button('Save Changes'));
      await _frames(tester);
      expect(find.text('Not allowed'), findsOneWidget);
      await settleToasts(tester);

      expect(find.byType(TopSheetEditModal), findsOneWidget);
    });

    testWidgets('can be closed without saving', (tester) async {
      final api = FakeSummarizerApi();
      await openEdit(tester, api);

      await tap(tester, find.byTooltip('Close').last);

      expect(find.byType(TopSheetEditModal), findsNothing);
      expect(api.callsTo(ApiEndpoints.topSheetRowUpdate('1')), isEmpty);
    });
  });

  group('exporting', () {
    for (final (label, path, extension) in [
      ('PDF', 'pdf', 'pdf'),
      ('Excel', 'excel', 'xlsx'),
      ('Image', 'image', 'png'),
    ]) {
      testWidgets('downloads the top sheet as $label', (tester) async {
        final downloads = FakeDownloadManager();
        await _open(tester, FakeSummarizerApi(), downloads: downloads);

        await tapFabAction(tester, 'Export Top Sheet');
        expect(find.text('10 Dec 2026 · All Projects'), findsOneWidget);
        await tester.tap(find.text(label));
        await _frames(tester);
        await settleToasts(tester);

        final download = downloads.downloads.single;
        expect(
          download.url,
          'https://erp.test/requisition-management/'
          'daily-site-requisition-top-sheet-export/$path/?date=2026-12-10',
        );
        expect(download.fileName, startsWith('Top_Sheet_2026-12-10_'));
        expect(download.fileName, endsWith('.$extension'));
      });
    }

    testWidgets('says when the download fails', (tester) async {
      await _open(
        tester,
        FakeSummarizerApi(),
        downloads: FakeDownloadManager()..fails = true,
      );

      await tapFabAction(tester, 'Export Top Sheet');
      await tester.tap(find.text('PDF'));
      await _frames(tester);

      expect(
        find.text('Network error. Please check your connection and try again.'),
        findsOneWidget,
      );
      await settleToasts(tester);
    });
  });

  group('history', () {
    testWidgets("shows a summary's changes", (tester) async {
      await _open(tester, FakeSummarizerApi());

      await _rowMenu(tester, 'Rampura Tower', 'View History');
      await tester.pumpAndSettle();

      expect(find.text('1 Total Changes'), findsOneWidget);
      expect(
        find.textContaining('Karim Ahmed', findRichText: true),
        findsWidgets,
      );
    });

    testWidgets('says why a history could not load', (tester) async {
      final api = FakeSummarizerApi()
        ..failures[ApiEndpoints.topSheetRowHistory('1')] = 'No audit access';
      await _open(tester, api);

      await _rowMenu(tester, 'Rampura Tower', 'View History');
      await tester.pumpAndSettle();

      expect(find.text('No audit access'), findsOneWidget);
    });

    testWidgets('opens the history of every summary', (tester) async {
      final api = FakeSummarizerApi();
      await _open(tester, api);

      await tapFabAction(tester, 'View All Summary History');

      expect(api.callsTo(ApiEndpoints.topSheetModelHistory), isNotEmpty);
    });
  });

  group('insights', () {
    Future<void> openInsights(
      WidgetTester tester,
      FakeSummarizerApi api,
    ) async {
      await _open(tester, api);
      await tap(tester, find.byTooltip('Summarizer Insights'));
    }

    Finder inSheet(String text) => find.descendant(
      of: find.byType(SummarizerInsightsModal),
      matching: find.text(text),
    );

    testWidgets("shows the day's figures", (tester) async {
      final api = FakeSummarizerApi();
      await openInsights(tester, api);

      expect(api.callsTo(ApiEndpoints.summarizerAnalytics).single.query, {
        'company_id': 'co-1',
        'date': '2026-12-10',
      });
      expect(inSheet('৳14,800'), findsOneWidget);
      expect(inSheet('3 projects · 5 lines'), findsOneWidget);
      expect(inSheet('6.8% settled'), findsOneWidget);
      expect(inSheet('▲ 48% vs 30-day daily average'), findsOneWidget);
      expect(inSheet('2/3'), findsOneWidget);
      expect(
        inSheet('1 out of date · 1 with exact figures · 1 failed'),
        findsOneWidget,
      );
      expect(inSheet('Rampura'), findsOneWidget);
      expect(inSheet('৳11,000'), findsOneWidget);
      expect(
        inSheet('1 of 5 lines staged below the requisitioned quantity'),
        findsOneWidget,
      );
    });

    testWidgets('switches what the thirty days show', (tester) async {
      await openInsights(tester, FakeSummarizerApi());

      await tap(tester, inSheet('Paid'));
      await tap(tester, inSheet('Due'));

      expect(tester.takeException(), isNull);
    });

    testWidgets('has an empty state for each part', (tester) async {
      await openInsights(
        tester,
        FakeSummarizerApi()..analytics = emptyAnalyticsJson(),
      );

      for (final text in [
        'No 30-day average yet',
        'Nothing staged yet',
        'Nothing was requisitioned in these 30 days.',
        'No lines staged for this date.',
        'No projects on this date.',
        'Nothing staged for this date.',
      ]) {
        expect(inSheet(text), findsOneWidget, reason: text);
      }
    });

    testWidgets('retries figures that failed to load', (tester) async {
      final api = FakeSummarizerApi()
        ..failures[ApiEndpoints.summarizerAnalytics] = 'Insights unavailable';
      await openInsights(tester, api);

      expect(inSheet('Insights unavailable'), findsOneWidget);
      api.failures.clear();
      await tap(tester, inSheet('Retry'));

      expect(inSheet('৳14,800'), findsOneWidget);
      await tap(tester, find.byTooltip('Close').last);
      expect(find.byType(SummarizerInsightsModal), findsNothing);
    });
  });

  group('models', () {
    test('reads a status from a server that only says pending', () {
      final job = SummarizeJob.fromJson({'status': 'PENDING'});
      expect(job.isRunning, isTrue);
      expect(job.state, 'RUNNING');
      expect(job.progress, isNull);
      expect(job.remainingSeconds, isNull);
      expect(SummarizeJob.fromJson({'status': 'SUCCESS'}).state, 'IDLE');
    });

    test('words what a run did', () {
      expect(const SummarizeJob().outcome, 'nothing to do');
      expect(
        const SummarizeJob(kept: 2, fallback: 1).outcome,
        '2 manual edits kept, 1 kept exact figures',
      );
    });

    test('words a duration', () {
      expect(summarizeDuration(12.4), '12s');
      expect(summarizeDuration(95), '1m 35s');
    });

    test('compares a day with its average only when it can', () {
      expect(const SummarizerAnalytics(amount: 5).versusAverage, isNull);
      expect(
        const SummarizerAnalytics(
          amount: 50,
          averageDailyAmount: 100,
        ).versusAverage,
        -50,
      );
    });
  });

  group('the provider', () {
    RequisitionSummarizerProvider build() => RequisitionSummarizerProvider(
      repository: RequisitionRepository(apiService: FakeSummarizerApi()),
      downloadManager: FakeDownloadManager(),
      now: () => DateTime(2026, 12, 1),
    );

    test('brings the day and search back after navigating away', () async {
      final left = build();
      await left.selectDate('2026-11-20');
      await left.handleSearch('cement');

      final returned = build()
        ..restoreNavigationState(left.captureNavigationState()!);

      expect(returned.date, '2026-11-20');
      expect(returned.search, 'cement');
    });

    test('steps across a month boundary', () async {
      final provider = build();
      await provider.shiftDate(-1);
      expect(provider.date, '2026-11-30');
    });

    test('ignores a day it cannot read', () {
      final provider = build()..openOn('next Tuesday');
      expect(provider.date, '2026-12-01');
    });
  });
}
