import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/requisitionManagement/daily_site_models.dart';
import 'package:nexora/providers/requisitionManagementProviders/daily_site_requisition_provider.dart';
import 'package:nexora/repositories/requisitionManagementRepositories/requisition_repository.dart';
import 'package:nexora/routes/app_navigation.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/requisitionManagement/daily_site_requisition_screen.dart';
import 'package:nexora/screens/requisitionManagement/modals/daily_site_modals.dart';
import 'package:nexora/screens/requisitionManagement/utils/daily_site_widgets.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:provider/provider.dart';

import '../helpers/daily_site_fixtures.dart';
import '../helpers/requisition_fixtures.dart';
import '../helpers/requisition_test_app.dart';

Future<void> _open(
  WidgetTester tester,
  FakeDailySiteApi api, {
  Set<String> denied = const {},
  FakeDownloadManager? downloads,
}) => openRequisitionPage(
  tester,
  api,
  const DailySiteRequisitionScreen(),
  denied: denied,
  downloads: downloads,
);

/// The query of the latest request for the sheet.
Map<String, dynamic> _lastQuery(FakeDailySiteApi api) =>
    api.callsTo(ApiEndpoints.dailySiteLines).last.query;

DailySiteRequisitionProvider _provider(WidgetTester tester) => tester
    .element(find.byType(DailySiteRequisitionScreen))
    .read<DailySiteRequisitionProvider>();

/// The card of the line titled [title].
Finder _card(String title) => find.ancestor(
  of: find.text(title),
  matching: find.byType(DailySiteLineCard),
);

Future<void> _lineMenu(WidgetTester tester, String title, String action) async {
  await tap(
    tester,
    find.descendant(of: _card(title), matching: find.byTooltip('Line actions')),
  );
  await tap(tester, find.text(action).last);
}

/// Opens the dropdown showing [placeholder] and picks [option].
Future<void> _pick(
  WidgetTester tester,
  String placeholder,
  String option,
) async {
  await tap(tester, find.text(placeholder).last);
  await tap(tester, find.text(option).last);
}

/// The text input labelled [label].
Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is CustomTextFormField && w.label == label,
  ),
  matching: find.byType(TextFormField),
);

Future<void> _enter(WidgetTester tester, String label, String text) async {
  await tester.enterText(_field(label), text);
  await tester.pumpAndSettle();
}

/// Taps [button] and expects a toast saying [message].
Future<void> _expectToast(
  WidgetTester tester,
  Finder button,
  String message,
) async {
  await tester.tap(button);
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(find.text(message), findsOneWidget);
  await settleToasts(tester);
}

Finder _button(String label) => find.ancestor(
  of: find.text(label),
  matching: find.bySubtype<ButtonStyleButton>(),
);

/// Types into an open dropdown's search box and waits out its debounce.
Future<void> _searchDropdown(
  WidgetTester tester,
  String hint,
  String text,
) async {
  await tester.enterText(
    find.ancestor(of: find.text(hint), matching: find.byType(TextField)).last,
    text,
  );
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
}

Future<void> _openAdd(WidgetTester tester, FakeDailySiteApi api) async {
  await _open(tester, api);
  await tapFabAction(tester, "Add to Today's Sheet");
}

Future<void> _pickLine(WidgetTester tester) async {
  await _pick(tester, 'Select Project', 'Rampura (RMP)');
  await _pick(tester, 'Select Requisition', 'REQ-2026-001');
  await _pick(tester, 'Select Line', 'Line 1 · Portland Cement');
}

void main() {
  group('the sheet', () {
    testWidgets("opens on today's lines, grouped with their totals", (
      tester,
    ) async {
      final api = FakeDailySiteApi();
      await _open(tester, api);

      expect(_lastQuery(api), {'company_id': 'co-1', 'date': '2026-12-10'});
      expect(find.text('Tanvir Ltd'), findsOneWidget);
      expect(find.text('Thu, 10 Dec 2026 · Today'), findsOneWidget);
      expect(find.text('Grand Total · 2 projects · 3 lines'), findsOneWidget);
      expect(find.text('14,800'), findsOneWidget);
      expect(find.text('13,800'), findsOneWidget);

      expect(find.text('Rampura Tower'), findsOneWidget);
      expect(find.text('2 lines · 1 partially staged'), findsOneWidget);
      expect(find.text('Gulshan Heights'), findsOneWidget);
      expect(find.text('Fuel · 1'), findsOneWidget);
      expect(find.text('BOQ Item · 1'), findsOneWidget);
      expect(find.text('Overhead · 1'), findsOneWidget);

      expect(find.text('Diesel'), findsOneWidget);
      expect(find.text('Generator diesel'), findsOneWidget);
      expect(find.text('Urgent delivery'), findsOneWidget);
      expect(find.text('Staged 100 ltr @ 110'), findsOneWidget);
      expect(find.text('Staged 6 bag @ 500'), findsOneWidget);
      expect(find.text('Partial of 10 bag'), findsOneWidget);
      // A line without an item goes by its requisition number, once.
      expect(find.text('REQ-2026-003'), findsOneWidget);
      expect(find.text('Staged 1'), findsOneWidget);
    });

    testWidgets('a project shuts over its lines and opens again', (
      tester,
    ) async {
      await _open(tester, FakeDailySiteApi());

      await tap(tester, find.text('Rampura Tower'));
      expect(find.text('Diesel'), findsNothing);
      expect(find.text('REQ-2026-003'), findsOneWidget);

      await tap(tester, find.text('Rampura Tower'));
      expect(find.text('Diesel'), findsOneWidget);
    });

    testWidgets('tapping a line opens its requisition', (tester) async {
      await _open(tester, FakeDailySiteApi());

      await tap(tester, find.text('Portland Cement'));

      expect(
        find.text('opened ${AppRoutes.requisitionDetails} r-2'),
        findsOneWidget,
      );
    });

    testWidgets('an empty day says so in the middle of the screen', (
      tester,
    ) async {
      await _open(tester, FakeDailySiteApi(sheet: []));

      final message = find.text('Nothing is on the 10 Dec 2026 sheet.');
      expect(message, findsOneWidget);
      final y = tester.getCenter(message).dy;
      expect(y, greaterThan(1000));
      expect(y, lessThan(1700));
      // Nothing to export or tick.
      await tap(tester, find.byTooltip('Open Actions'));
      expect(find.byTooltip('Export Sheet'), findsNothing);
      expect(find.byTooltip('Select Lines'), findsNothing);
    });

    testWidgets('a failed load can be retried', (tester) async {
      final api = FakeDailySiteApi()
        ..failures[ApiEndpoints.dailySiteLines] = 'Sheet unavailable';
      await _open(tester, api);
      expect(find.text('Sheet unavailable'), findsOneWidget);

      api.failures.clear();
      await tap(tester, find.text('Retry'));

      expect(find.text('Rampura Tower'), findsOneWidget);
    });

    testWidgets('failed filters can be retried', (tester) async {
      final api = FakeDailySiteApi()..failingUtils.add('static');
      await _open(tester, api);
      expect(find.text('Utils unavailable'), findsOneWidget);
      expect(api.callsTo(ApiEndpoints.dailySiteLines), isEmpty);

      api.failingUtils.clear();
      await tap(tester, find.text('Retry'));

      expect(find.text('Rampura Tower'), findsOneWidget);
    });

    testWidgets('pulling down fetches the sheet again', (tester) async {
      final api = FakeDailySiteApi();
      await _open(tester, api);
      api.sheet = [];

      await tester.fling(
        find.text('Rampura Tower'),
        const Offset(0, 900),
        1000,
      );
      await tester.pumpAndSettle();

      expect(api.callsTo(ApiEndpoints.dailySiteLines), hasLength(2));
      expect(find.text('Nothing is on the 10 Dec 2026 sheet.'), findsOneWidget);
    });

    testWidgets('says so when the user has no company', (tester) async {
      await _open(tester, FakeDailySiteApi()..noCompanies = true);

      expect(find.text('No company is available to you.'), findsOneWidget);
    });

    testWidgets("links to the same day's top sheet", (tester) async {
      AppNavigation.reset();
      AppNavigation.routeTableOverride = {
        AppRoutes.requisitionSummarizer: (context) =>
            Text('top sheet ${ModalRoute.of(context)!.settings.arguments}'),
      };
      addTearDown(() => AppNavigation.routeTableOverride = null);
      await _open(tester, FakeDailySiteApi());
      await tap(tester, find.byTooltip('Previous day'));

      await tap(tester, find.byTooltip('Requisition Summarizer'));

      expect(find.text('top sheet 2026-12-09'), findsOneWidget);
    });

    testWidgets('offers no top sheet to those who cannot open it', (
      tester,
    ) async {
      await _open(
        tester,
        FakeDailySiteApi(),
        denied: {'requisition-summarizer:view'},
      );

      expect(find.text('Rampura Tower'), findsOneWidget);
      expect(find.byTooltip('Requisition Summarizer'), findsNothing);
    });

    testWidgets('opens on the day a link names', (tester) async {
      final api = FakeDailySiteApi();
      await openRequisitionPage(tester, api, const Scaffold());

      AppRoutes.navigatorKey.currentState!.push(
        MaterialPageRoute<void>(
          settings: const RouteSettings(arguments: '2026-12-07'),
          builder: (_) => const DailySiteRequisitionScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(_lastQuery(api)['date'], '2026-12-07');
    });

    testWidgets('without view permission nothing is fetched', (tester) async {
      final api = FakeDailySiteApi();
      await _open(tester, api, denied: {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(api.calls, isEmpty);
    });

    testWidgets('with view alone there is nothing to do but look', (
      tester,
    ) async {
      await _open(
        tester,
        FakeDailySiteApi(),
        denied: {
          'create',
          'update',
          'delete',
          'export',
          'audit-view',
          'audit-view-model',
        },
      );

      expect(find.text('Diesel'), findsOneWidget);
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.byTooltip('Line actions'), findsNothing);
      await tester.longPress(find.text('Diesel'));
      await tester.pumpAndSettle();
      expect(find.byType(Checkbox), findsNothing);
    });
  });

  group('choosing the day', () {
    testWidgets('steps back and forth and returns to today', (tester) async {
      final api = FakeDailySiteApi();
      await _open(tester, api);

      await tap(tester, find.byTooltip('Previous day'));
      expect(_lastQuery(api)['date'], '2026-12-09');
      expect(find.text('Wed, 9 Dec 2026'), findsOneWidget);

      await tap(tester, find.text('Today'));
      expect(_lastQuery(api)['date'], '2026-12-10');

      await tap(tester, find.byTooltip('Next day'));
      expect(_lastQuery(api)['date'], '2026-12-11');
    });

    testWidgets('takes a day from the calendar', (tester) async {
      final api = FakeDailySiteApi();
      await _open(tester, api);

      await tap(tester, find.text('Thu, 10 Dec 2026 · Today'));
      await tap(tester, find.text('3'));
      await tap(tester, find.text('OK'));

      expect(_lastQuery(api)['date'], '2026-12-03');
    });
  });

  group('searching and filtering', () {
    testWidgets('searches after a pause and clears', (tester) async {
      final api = FakeDailySiteApi();
      await _open(tester, api);

      await tester.enterText(find.byType(TextFormField).first, 'REQ-2026');
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(_lastQuery(api)['search'], 'REQ-2026');

      await tap(tester, find.byTooltip('Clear search'));
      expect(_lastQuery(api).containsKey('search'), isFalse);
    });

    testWidgets('narrows by project and header type, and resets', (
      tester,
    ) async {
      final api = FakeDailySiteApi();
      await _open(tester, api);

      await tap(tester, find.byTooltip('Daily Site Filters'));
      await _pick(tester, 'All Projects', 'Gulshan (GLS)');
      expect(_lastQuery(api)['project_id'], 'GLS');
      await _pick(tester, 'All Header Types', 'Overhead');
      expect(_lastQuery(api)['header_type'], 'OVERHEAD');
      expect(_provider(tester).activeFilterCount, 2);

      await tap(tester, find.text('Reset Filters'));
      expect(_lastQuery(api), {'company_id': 'co-1', 'date': '2026-12-10'});
    });

    testWidgets('says so when nothing matches', (tester) async {
      final api = FakeDailySiteApi();
      await _open(tester, api);

      api.sheet = [];
      await _provider(tester).selectHeaderType('FUEL');
      await tester.pumpAndSettle();

      expect(find.text('No lines match these filters.'), findsOneWidget);
    });

    testWidgets('searches the projects and loads more of them', (tester) async {
      final api = FakeDailySiteApi()..paged = true;
      await _open(tester, api);
      await tap(tester, find.byTooltip('Daily Site Filters'));
      await tap(tester, find.text('All Projects'));
      expect(find.text('Gulshan (GLS)'), findsNothing);

      await tap(tester, find.text('Load More'));
      expect(find.text('Gulshan (GLS)'), findsOneWidget);

      await _searchDropdown(tester, 'Search projects', 'Ramp');
      expect(
        api.callsTo(ApiEndpoints.dailySiteUtils).last.query,
        containsPair('projects_search', 'Ramp'),
      );
    });

    testWidgets('works against an ERP without the utils refactor', (
      tester,
    ) async {
      final api = FakeDailySiteApi(legacy: true);
      await _open(tester, api);

      await tap(tester, find.byTooltip('Daily Site Filters'));
      await _pick(tester, 'All Projects', 'Rampura (RMP)');

      expect(_lastQuery(api)['project_id'], 'RMP');
    });
  });

  group('adding a line', () {
    testWidgets("puts it on today's sheet and shows today", (tester) async {
      final api = FakeDailySiteApi();
      await _open(tester, api);
      await tap(tester, find.byTooltip('Previous day'));
      await tapFabAction(tester, "Add to Today's Sheet");

      await _pickLine(tester);
      expect(find.text('Line amount 5,000'), findsOneWidget);
      await _pick(tester, 'Select Header Type', 'BOQ Item');
      await _enter(tester, 'Paid Amount', '250');
      await _enter(tester, 'Remarks', ' Cash advance ');
      await tap(tester, _button('Add Line'));

      expect(api.callsTo(ApiEndpoints.dailySiteLineCreate).single.data, {
        'header_type': 'BOQ_ITEM',
        'requisition_line': '11',
        'paid': 250.0,
        'remarks': 'Cash advance',
      });
      await settleToasts(tester);
      expect(find.byType(DailySiteAddModal), findsNothing);
      expect(_lastQuery(api)['date'], '2026-12-10');
    });

    testWidgets('says what is missing before sending', (tester) async {
      final api = FakeDailySiteApi();
      await _openAdd(tester, api);

      await _expectToast(
        tester,
        _button('Add Line'),
        'Select a requisition line',
      );
      await _pickLine(tester);
      await _expectToast(tester, _button('Add Line'), 'Select a header type');
      await _pick(tester, 'Select Header Type', 'Fuel');
      await _enter(tester, 'Paid Amount', '');
      await _expectToast(tester, _button('Add Line'), 'Enter the paid amount');
      await _enter(tester, 'Paid Amount', '6000');
      await _expectToast(
        tester,
        _button('Add Line'),
        'Paid amount cannot be greater than the line amount',
      );
      expect(api.callsTo(ApiEndpoints.dailySiteLineCreate), isEmpty);
    });

    testWidgets('stays open with the reason when the server refuses', (
      tester,
    ) async {
      const reason = 'Its requisition must be in SUBMITTED status.';
      final api = FakeDailySiteApi()
        ..failures[ApiEndpoints.dailySiteLineCreate] = reason;
      await _openAdd(tester, api);
      await _pickLine(tester);
      await _pick(tester, 'Select Header Type', 'Fuel');

      await _expectToast(tester, _button('Add Line'), reason);

      expect(find.byType(DailySiteAddModal), findsOneWidget);
    });

    testWidgets('pages and searches its projects and requisitions', (
      tester,
    ) async {
      final api = FakeDailySiteApi()..paged = true;
      await _openAdd(tester, api);

      await tap(tester, find.text('Select Project'));
      await tap(tester, find.text('Load More'));
      await _searchDropdown(tester, 'Search projects', 'Ramp');
      await tap(tester, find.text('Rampura (RMP)').last);

      await tap(tester, find.text('Select Requisition'));
      await tap(tester, find.text('Load More'));
      expect(find.text('REQ-2026-002'), findsWidgets);
      await _searchDropdown(tester, 'Search requisitions', '001');

      final queries = [
        for (final call in api.callsTo(ApiEndpoints.dailySiteUtils)) call.query,
      ];
      expect(queries, contains(containsPair('projects_search', 'Ramp')));
      expect(
        queries.last,
        allOf(
          containsPair('requisitions_search', '001'),
          containsPair('project_code', 'RMP'),
        ),
      );
    });

    testWidgets('can be closed without adding anything', (tester) async {
      final api = FakeDailySiteApi();
      await _openAdd(tester, api);

      await tap(tester, find.byTooltip('Close').last);

      expect(find.byType(DailySiteAddModal), findsNothing);
      expect(api.callsTo(ApiEndpoints.dailySiteLineCreate), isEmpty);
    });

    testWidgets('retries whatever failed to load', (tester) async {
      final api = FakeDailySiteApi();
      await _open(tester, api);
      api.failingUtils.add('projects');
      await tapFabAction(tester, "Add to Today's Sheet");
      expect(find.text('Could not load projects. Retry'), findsOneWidget);

      api.failingUtils
        ..clear()
        ..add('requisitions');
      await tap(tester, find.text('Could not load projects. Retry'));
      await _pick(tester, 'Select Project', 'Rampura (RMP)');
      expect(find.text('Could not load requisitions. Retry'), findsOneWidget);

      api.failingUtils
        ..clear()
        ..add('requisition_lines');
      await tap(tester, find.text('Could not load requisitions. Retry'));
      await _pick(tester, 'Select Requisition', 'REQ-2026-001');
      expect(
        find.text('Could not load the requisition lines. Retry'),
        findsOneWidget,
      );

      api.failingUtils.clear();
      await tap(
        tester,
        find.text('Could not load the requisition lines. Retry'),
      );
      await _pick(tester, 'Select Line', 'Line 1 · Portland Cement');
      expect(find.text('Line amount 5,000'), findsOneWidget);
    });
  });

  group('editing a line', () {
    testWidgets('follows the quantity and sends the changes', (tester) async {
      final api = FakeDailySiteApi();
      await _open(tester, api);
      await _lineMenu(tester, 'Portland Cement', 'Edit');

      expect(find.text('REQ-2026-002 · 10 bag requisitioned'), findsOneWidget);
      expect(find.text('Amount 3,000'), findsOneWidget);
      await _enter(tester, 'Staged Quantity', '8');
      expect(find.text('Amount 4,000'), findsOneWidget);
      await _enter(tester, 'Paid Amount', '1500');
      expect(find.text('Due 2,500'), findsOneWidget);
      await _enter(tester, 'Approved Amount', '3500');
      await _enter(tester, 'Remarks', 'Part today');
      await tap(tester, _button('Save Changes'));

      expect(api.callsTo(ApiEndpoints.dailySiteLineUpdate('2')).single.data, {
        'staged_quantity': 8.0,
        'paid': 1500.0,
        'approved_amount': 3500.0,
        'remarks': 'Part today',
      });
      await settleToasts(tester);
      expect(find.byType(DailySiteEditModal), findsNothing);
      expect(find.text('Part today'), findsOneWidget);
    });

    testWidgets('refuses quantities and payments that do not fit', (
      tester,
    ) async {
      final api = FakeDailySiteApi();
      await _open(tester, api);
      await _lineMenu(tester, 'Portland Cement', 'Edit');
      final save = _button('Save Changes');

      await _enter(tester, 'Staged Quantity', '0');
      await _expectToast(
        tester,
        save,
        'Staged quantity must be greater than zero',
      );
      await _enter(tester, 'Staged Quantity', '11');
      await _expectToast(
        tester,
        save,
        'Staged quantity cannot exceed the requisitioned 10',
      );
      await _enter(tester, 'Staged Quantity', '2');
      await _enter(tester, 'Paid Amount', '');
      await _expectToast(tester, save, 'Enter the paid amount');
      await _enter(tester, 'Paid Amount', '1001');
      await _expectToast(
        tester,
        save,
        'Paid amount cannot exceed the staged amount',
      );
      await _enter(tester, 'Paid Amount', '0');
      await _enter(tester, 'Approved Amount', '.');
      await _expectToast(tester, save, 'Enter a valid approved amount');
      expect(api.callsTo(ApiEndpoints.dailySiteLineUpdate('2')), isEmpty);
    });

    testWidgets('stays open when saving fails', (tester) async {
      final api = FakeDailySiteApi()
        ..failures[ApiEndpoints.dailySiteLineUpdate('2')] = 'Sheet is locked';
      await _open(tester, api);
      await _lineMenu(tester, 'Portland Cement', 'Edit');

      await _expectToast(tester, _button('Save Changes'), 'Sheet is locked');

      expect(find.byType(DailySiteEditModal), findsOneWidget);
    });
  });

  group('removing a line', () {
    testWidgets('asks first, then takes it off the sheet', (tester) async {
      final api = FakeDailySiteApi();
      await _open(tester, api);
      await _lineMenu(tester, 'Portland Cement', 'Remove');

      expect(
        find.textContaining(
          'Remove Portland Cement (REQ-2026-002) from the 10 Dec 2026 sheet?',
        ),
        findsOneWidget,
      );
      await tap(tester, _button('Delete').last);

      expect(api.callsTo(ApiEndpoints.dailySiteLineDelete('2')), hasLength(1));
      await settleToasts(tester);
      expect(find.text('Portland Cement'), findsNothing);
      expect(find.text('Grand Total · 2 projects · 2 lines'), findsOneWidget);
    });

    testWidgets('keeps it when the server refuses', (tester) async {
      final api = FakeDailySiteApi()
        ..failures[ApiEndpoints.dailySiteLineDelete('2')] = 'Not allowed';
      await _open(tester, api);
      await _lineMenu(tester, 'Portland Cement', 'Remove');

      await _expectToast(tester, _button('Delete').last, 'Not allowed');

      expect(find.text('Portland Cement'), findsOneWidget);
    });
  });

  group('deleting several lines', () {
    testWidgets('ticks lines, a project or everything', (tester) async {
      await _open(tester, FakeDailySiteApi());

      await tester.longPress(find.text('Diesel'));
      await tester.pumpAndSettle();
      expect(find.text('1 selected'), findsOneWidget);
      expect(find.text('Delete (1)'), findsOneWidget);
      // While ticking, the cards offer nothing else.
      expect(find.byTooltip('Line actions'), findsNothing);

      await tap(tester, find.text('Portland Cement'));
      expect(find.text('2 selected'), findsOneWidget);
      await tap(tester, find.text('Portland Cement'));
      expect(find.text('1 selected'), findsOneWidget);

      await tap(tester, find.text('Select All'));
      expect(find.text('3 selected'), findsOneWidget);
      await tap(tester, find.text('Deselect All'));
      expect(find.text('0 selected'), findsOneWidget);

      // The project's own box takes its two lines.
      final projectBox = find.descendant(
        of: find.ancestor(
          of: find.text('Rampura Tower'),
          matching: find.byType(Card),
        ),
        matching: find.byType(Checkbox),
      );
      await tap(tester, projectBox);
      expect(find.text('2 selected'), findsOneWidget);
      await tap(tester, projectBox);
      expect(find.text('0 selected'), findsOneWidget);

      await tap(tester, find.text('Cancel'));
      expect(find.byType(Checkbox), findsNothing);
    });

    testWidgets('says what will go, then deletes it', (tester) async {
      final api = FakeDailySiteApi();
      await _open(tester, api);
      await tapFabAction(tester, 'Select Lines');
      await tap(tester, find.text('Diesel'));
      await tap(tester, find.text('REQ-2026-003'));

      await tap(tester, find.text('Delete (2)'));
      expect(
        find.textContaining(
          'They come off the 10 Dec 2026 sheet for 2 projects: 11,800, '
          'of which 1,000 is already paid.',
        ),
        findsOneWidget,
      );
      await tap(tester, _button('Delete').last);

      expect(api.callsTo(ApiEndpoints.dailySiteBulkDelete).single.data, {
        'ids': [1, 3],
      });
      await settleToasts(tester);
      expect(find.text('Diesel'), findsNothing);
      expect(find.text('Gulshan Heights'), findsNothing);
      expect(find.text('Portland Cement'), findsOneWidget);
      expect(find.byType(Checkbox), findsNothing);
    });

    testWidgets('keeps the ticks when the server refuses', (tester) async {
      final api = FakeDailySiteApi()
        ..failures[ApiEndpoints.dailySiteBulkDelete] = 'No access to line 1';
      await _open(tester, api);
      await tester.longPress(find.text('Diesel'));
      await tester.pumpAndSettle();
      await tap(tester, find.text('Delete (1)'));

      await _expectToast(tester, _button('Delete').last, 'No access to line 1');

      expect(find.text('1 selected'), findsOneWidget);
    });

    testWidgets('stops at the most the server takes at once', (tester) async {
      final api = FakeDailySiteApi(
        sheet: [
          {
            'project_id': 'p-1',
            'project_name': 'Rampura Tower',
            'header_types': [
              {
                'header_type': 'FUEL',
                'header_type_display': 'Fuel',
                'line_items': [
                  for (var i = 1; i <= 501; i++) dailyLineJson(id: i),
                ],
              },
            ],
          },
        ],
      );
      await _open(tester, api);
      // The test font is far wider than the app's, which a three-digit
      // count would push past a phone's width.
      tester.view.physicalSize = const Size(800, 2600);
      await tester.pumpAndSettle();
      final provider = _provider(tester);
      provider
        ..enterSelectionMode()
        ..toggleSelectAll();
      await tester.pumpAndSettle();

      expect(await provider.deleteSelected(), isFalse);
      // The toast has to be on screen before it can be waited out.
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('Delete at most 500 lines at once'), findsOneWidget);
      await settleToasts(tester);

      expect(api.callsTo(ApiEndpoints.dailySiteBulkDelete), isEmpty);
    });

    testWidgets('another day starts with nothing ticked', (tester) async {
      await _open(tester, FakeDailySiteApi());
      await tester.longPress(find.text('Diesel'));
      await tester.pumpAndSettle();

      await tap(tester, find.byTooltip('Previous day'));

      expect(find.byType(Checkbox), findsNothing);
    });
  });

  group('exporting', () {
    for (final (title, path, extension) in [
      ('PDF', 'pdf', 'pdf'),
      ('Excel', 'excel', 'xlsx'),
      ('Image', 'image', 'png'),
    ]) {
      testWidgets('downloads the day as $title', (tester) async {
        final downloads = FakeDownloadManager();
        await _open(tester, FakeDailySiteApi(), downloads: downloads);
        await tapFabAction(tester, 'Export Sheet');
        expect(
          find.text('10 Dec 2026 · All Projects · every header type'),
          findsOneWidget,
        );

        await tap(tester, find.text(title));
        await settleToasts(tester);

        final download = downloads.downloads.single;
        expect(
          download.url,
          'https://erp.test${ApiEndpoints.dailySiteExport(path)}'
          '?date=2026-12-10',
        );
        expect(download.fileName, startsWith('Daily_Site_Requisition_'));
        expect(download.fileName, endsWith('.$extension'));
      });
    }

    testWidgets('keeps to the chosen project', (tester) async {
      final downloads = FakeDownloadManager();
      await _open(tester, FakeDailySiteApi(), downloads: downloads);
      await _provider(tester).selectProject('RMP');
      await tester.pumpAndSettle();

      await tapFabAction(tester, 'Export Sheet');
      expect(
        find.text('10 Dec 2026 · Project RMP · every header type'),
        findsOneWidget,
      );
      await tap(tester, find.text('PDF'));
      await settleToasts(tester);

      expect(downloads.downloads.single.url, contains('project_code=RMP'));
    });

    testWidgets('says when the download fails', (tester) async {
      final downloads = FakeDownloadManager()..fails = true;
      await _open(tester, FakeDailySiteApi(), downloads: downloads);
      await tapFabAction(tester, 'Export Sheet');

      await _expectToast(
        tester,
        find.text('PDF'),
        'Network error. Please check your connection and try again.',
      );
    });
  });

  group('history', () {
    testWidgets("shows a line's changes", (tester) async {
      final api = FakeDailySiteApi();
      await _open(tester, api);

      await _lineMenu(tester, 'Diesel', 'View History');

      expect(find.text('Line History'), findsOneWidget);
      expect(api.callsTo(ApiEndpoints.dailySiteLineHistory('1')), hasLength(1));
      expect(find.text('1 Total Changes'), findsOneWidget);
      expect(
        find.textContaining('Karim Ahmed', findRichText: true),
        findsWidgets,
      );
    });

    testWidgets('says why a history could not load', (tester) async {
      final api = FakeDailySiteApi()
        ..failures[ApiEndpoints.dailySiteLineHistory('1')] = 'No audit access';
      await _open(tester, api);

      await _lineMenu(tester, 'Diesel', 'View History');

      expect(find.text('No audit access'), findsOneWidget);
    });

    testWidgets('opens the history of every line', (tester) async {
      final api = FakeDailySiteApi();
      await _open(tester, api);

      await tapFabAction(tester, 'View All Sheet History');

      expect(api.callsTo(ApiEndpoints.dailySiteModelHistory), isNotEmpty);
    });
  });

  group('the line model', () {
    test('prices a staged quantity as the server does', () {
      const priced = DailySiteLine(
        id: '1',
        requestedQuantity: 10,
        unitPrice: 500,
        lineTotal: 4900,
      );
      expect(priced.amountFor(10), 4900);
      expect(priced.amountFor(4), 2000);

      const unpriced = DailySiteLine(
        id: '2',
        requestedQuantity: 4,
        lineTotal: 800,
      );
      expect(unpriced.amountFor(1), 200);

      const noQuantity = DailySiteLine(id: '3', lineTotal: 800);
      expect(noQuantity.amountFor(1), 800);
    });

    test('reads a bare array as well as the data envelope', () {
      expect(dailySiteProjects(dailySheetJson()), hasLength(2));
      expect(dailySiteProjects({'data': dailySheetJson()}), hasLength(2));
      expect(dailySiteProjects({'message': 'nothing'}), isEmpty);
    });
  });

  group('the provider', () {
    DailySiteRequisitionProvider build(FakeDailySiteApi api) =>
        DailySiteRequisitionProvider(
          repository: RequisitionRepository(apiService: api),
          downloadManager: FakeDownloadManager(),
          now: () => DateTime(2026, 3, 1),
        );

    test('brings the day and filters back after navigating away', () {
      final provider = build(FakeDailySiteApi())
        ..restoreNavigationState({
          'date': '2026-02-14',
          'project': 'RMP',
          'headerType': 'FUEL',
          'search': 'diesel',
        });

      expect(provider.date, '2026-02-14');
      expect(provider.selectedProjectCode, 'RMP');
      expect(provider.selectedHeaderType, 'FUEL');
      expect(provider.captureNavigationState(), {
        'date': '2026-02-14',
        'project': 'RMP',
        'headerType': 'FUEL',
        'search': 'diesel',
      });

      provider.resetDataAndState();
      expect(provider.date, '2026-03-01');
      expect(provider.activeFilterCount, 0);
    });

    test('steps across a month boundary', () async {
      final provider = build(FakeDailySiteApi());

      await provider.shiftDate(-1);

      expect(provider.date, '2026-02-28');
    });
  });
}
