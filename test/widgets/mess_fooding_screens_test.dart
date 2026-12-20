import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/messFooding/mess_fooding_header_models.dart';
import 'package:nexora/models/permission_models.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/messFoodingProviders/mess_fooding_collection_provider.dart';
import 'package:nexora/providers/messFoodingProviders/mess_fooding_config_provider.dart';
import 'package:nexora/providers/messFoodingProviders/mess_fooding_disbursement_provider.dart';
import 'package:nexora/providers/messFoodingProviders/mess_fooding_header_details_provider.dart';
import 'package:nexora/providers/messFoodingProviders/mess_fooding_header_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/messFoodingRepositories/mess_fooding_collection_repository.dart';
import 'package:nexora/repositories/messFoodingRepositories/mess_fooding_config_repository.dart';
import 'package:nexora/repositories/messFoodingRepositories/mess_fooding_disbursement_repository.dart';
import 'package:nexora/repositories/messFoodingRepositories/mess_fooding_header_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/messFooding/modals/mess_fooding_summary_export_modal.dart';
import 'package:nexora/screens/messFooding/mess_fooding_config_screen.dart';
import 'package:nexora/screens/messFooding/modals/mess_fooding_bulk_action_modals.dart';
import 'package:nexora/screens/messFooding/mess_fooding_management_details_screen.dart';
import 'package:nexora/screens/messFooding/mess_fooding_management_screen.dart';
import 'package:nexora/screens/messFooding/modals/mess_fooding_config_modals.dart';
import 'package:nexora/screens/messFooding/modals/mess_fooding_entry_modals.dart';
import 'package:nexora/screens/messFooding/modals/mess_fooding_header_modals.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:nexora/widgets/general/selection_mode_widgets.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import 'package:nexora/utils/api_exception.dart';
import '../helpers/mess_fooding_fixtures.dart';
import '../helpers/my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;

/// Denies by action (like [FakePermissionsProvider]) and, for the details page
/// whose tabs are other features, by `feature|action`.
class _Permissions extends FakePermissionsProvider {
  final Set<String> deniedPairs;

  _Permissions({super.denied, this.deniedPairs = const {}});

  @override
  Future<List<PermissionResult>> bulkCheckPermissions({
    required List<PermissionCheckRequest> requests,
    required String userId,
    String? companyId,
    bool forceRefresh = false,
  }) async => [
    for (final request in requests)
      PermissionResult(
        feature: request.feature,
        action: request.action,
        allowed:
            !denied.contains(request.action) &&
            !deniedPairs.contains('${request.feature}|${request.action}'),
        details: PermissionResultDetails(source: 'test'),
      ),
  ];
}

class _Fakes {
  final FakeMessFoodingConfigRepository config;
  final FakeMessFoodingHeaderRepository header;
  final FakeMessFoodingDisbursementRepository disbursement;
  final FakeMessFoodingCollectionRepository collection;

  _Fakes({
    FakeMessFoodingConfigRepository? config,
    FakeMessFoodingHeaderRepository? header,
    FakeMessFoodingDisbursementRepository? disbursement,
    FakeMessFoodingCollectionRepository? collection,
  }) : config = config ?? FakeMessFoodingConfigRepository(),
       header = header ?? FakeMessFoodingHeaderRepository(),
       disbursement = disbursement ?? FakeMessFoodingDisbursementRepository(),
       collection = collection ?? FakeMessFoodingCollectionRepository();
}

Widget _app(
  _Fakes fakes, {
  required Widget home,
  Set<String> denied = const {},
  Set<String> deniedPairs = const {},
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
      ChangeNotifierProvider<PermissionsProvider>.value(
        value: _Permissions(denied: denied, deniedPairs: deniedPairs),
      ),
      Provider<MessFoodingConfigRepository>.value(value: fakes.config),
      Provider<MessFoodingHeaderRepository>.value(value: fakes.header),
      Provider<MessFoodingDisbursementRepository>.value(
        value: fakes.disbursement,
      ),
      Provider<MessFoodingCollectionRepository>.value(value: fakes.collection),
      ChangeNotifierProvider(
        create: (_) => MessFoodingConfigProvider(repository: fakes.config),
      ),
      ChangeNotifierProvider(
        create: (_) => MessFoodingHeaderProvider(repository: fakes.header),
      ),
      ChangeNotifierProvider(
        create: (_) => MessFoodingHeaderDetailsProvider(
          repository: fakes.header,
          collectionRepository: fakes.collection,
        ),
      ),
      ChangeNotifierProvider(
        create: (_) =>
            MessFoodingDisbursementProvider(repository: fakes.disbursement),
      ),
      ChangeNotifierProvider(
        create: (_) =>
            MessFoodingCollectionProvider(repository: fakes.collection),
      ),
    ],
    child: ToastificationWrapper(
      child: MaterialApp(
        navigatorKey: AppRoutes.navigatorKey,
        home: home,
        // A list's create opens the new header's page; say so instead of
        // building the whole details screen.
        onGenerateRoute: (settings) => MaterialPageRoute(
          settings: settings,
          builder: (_) => Scaffold(body: Text('opened ${settings.arguments}')),
        ),
      ),
    ),
  );
}

void _sizeFor(WidgetTester tester) {
  tester.view.physicalSize = const Size(420, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<_Fakes> _openConfig(
  WidgetTester tester, {
  _Fakes? fakes,
  Set<String> denied = const {},
}) async {
  _sizeFor(tester);
  final f = fakes ?? _Fakes();
  await tester.pumpWidget(
    _app(f, home: const MessFoodingConfigScreen(), denied: denied),
  );
  await tester.pumpAndSettle();
  return f;
}

Future<_Fakes> _openManagement(
  WidgetTester tester, {
  _Fakes? fakes,
  Set<String> denied = const {},
}) async {
  _sizeFor(tester);
  final f = fakes ?? _Fakes();
  await tester.pumpWidget(
    _app(f, home: const MessFoodingManagementScreen(), denied: denied),
  );
  await tester.pumpAndSettle();
  return f;
}

/// The details page is pushed over a blank one so its back button, and the pop
/// after a delete, have somewhere to go.
Future<_Fakes> _openDetails(
  WidgetTester tester, {
  _Fakes? fakes,
  Set<String> denied = const {},
  Set<String> deniedPairs = const {},
}) async {
  _sizeFor(tester);
  final f = fakes ?? _Fakes();
  await tester.pumpWidget(
    _app(
      f,
      denied: denied,
      deniedPairs: deniedPairs,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    const MessFoodingManagementDetailsScreen(headerId: 1),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return f;
}

/// The toast manager is global: let any toast a test raised expire.
Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is CustomTextFormField && w.label == label,
  ),
  matching: find.byType(TextField),
);

Future<void> _pick(WidgetTester tester, String hint, String option) async {
  // The sheet is on top of the page, whose own text may repeat the hint.
  await tester.tap(find.text(hint).last);
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

Finder _submitIn(Type form) => find.descendant(
  of: find.byType(form),
  matching: find.bySubtype<ElevatedButton>(),
);

Finder _dialogButton(String label) =>
    find.descendant(of: find.byType(AlertDialog), matching: find.text(label));

final _menuButtons = find.byWidgetPredicate((w) => w is PopupMenuButton);

/// The collection tab's floating actions collapse to a lone Add button only
/// when every bulk action is denied (the umbrella and one per format).
const _noBulk = {
  'bulk_upload',
  'bulk-upload-excel',
  'bulk-upload-csv',
  'bulk-upload-json',
};

/// A header card's own menu (the app bar has one of its own: More).
final _headerCardMenus = find.descendant(
  of: find.byType(MessFoodingHeaderListCard),
  matching: _menuButtons,
);

/// [_openManagement] for selection mode. `SelectionModeBar` is a few pixels too
/// wide for the test font at this width; that layout is the shared bar's own
/// concern, so only overflow reports are ignored (any other error still fails).
Future<_Fakes> _openSelecting(
  WidgetTester tester, {
  _Fakes? fakes,
  Set<String> denied = const {},
}) {
  final onError = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().contains('overflowed')) return;
    onError?.call(details);
  };
  addTearDown(() => FlutterError.onError = onError);
  return _openManagement(tester, fakes: fakes, denied: denied);
}

/// A toast cannot be asserted after `pumpAndSettle` (it animates until it
/// closes): pump a few frames by hand, assert, then `_settleToasts`.
Future<void> _pumpToast(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

MessFoodingHeaderProvider _headerProvider(WidgetTester tester) =>
    Provider.of<MessFoodingHeaderProvider>(
      tester.element(find.byType(MessFoodingManagementScreen)),
      listen: false,
    );

/// Filters by a pay period (what the filter drawer's pick does), which is what
/// makes the multi-select available.
Future<void> _filterByPayPeriod(WidgetTester tester) async {
  await _headerProvider(tester).selectPayPeriod(9);
  await tester.pumpAndSettle();
}

Future<void> _startMultiSelect(WidgetTester tester) async {
  await tester.tap(find.byTooltip('More'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Multi-Select'));
  await tester.pumpAndSettle();
}

/// Opens the actions menu: the FAB is the widget's corner button, not its
/// centre (the widget spans the whole expanded menu).
Future<void> _expandFab(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byType(ExpandableFab),
      matching: find.byType(FloatingActionButton),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _openTab(WidgetTester tester, String label) async {
  // The tab bar scrolls, and the last tab starts off-screen on a phone.
  final tab = find.descendant(
    of: find.byType(TabBar),
    matching: find.text(label),
  );
  await tester.ensureVisible(tab);
  await tester.pumpAndSettle();
  await tester.tap(tab);
  await tester.pumpAndSettle();
}

void main() {
  group('config screen', () {
    testWidgets('lists the company\'s configs as cards', (tester) async {
      await _openConfig(tester);

      expect(find.text('Mess Fooding Config'), findsOneWidget);
      expect(find.text('Tanvir Constructions'), findsWidgets);
      expect(find.text('Annex'), findsOneWidget);
      expect(find.text('Head Office'), findsOneWidget);
    });

    testWidgets('asks for the first company\'s list with no filters', (
      tester,
    ) async {
      final fakes = await _openConfig(tester);

      final query = fakes.config.listQueries.single;
      expect(query['company_id'], 7);
      expect(query['location_id'], isNull);
      expect(query['search'], isNull);
      expect(query['page_size'], 30);
    });

    testWidgets('says so when there are none', (tester) async {
      await _openConfig(
        tester,
        fakes: _Fakes(config: FakeMessFoodingConfigRepository(configs: [])),
      );

      expect(find.text('No Mess Fooding Configs Found'), findsOneWidget);
      expect(find.text('Create Mess Fooding Config'), findsWidgets);
    });

    testWidgets('without view permission nothing is asked for', (tester) async {
      final fakes = await _openConfig(tester, denied: const {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(find.text('Annex'), findsNothing);
      expect(fakes.config.listQueries, isEmpty);
    });

    testWidgets('tapping a card opens what the row carries', (tester) async {
      await _openConfig(tester);

      await tester.tap(find.text('Annex'));
      await tester.pumpAndSettle();

      expect(find.byType(MessFoodingConfigDetailsModal), findsOneWidget);
      expect(find.text('Mess Fooding Information'), findsOneWidget);
    });

    testWidgets('the card menu has delete and history, and no edit', (
      tester,
    ) async {
      await _openConfig(tester);

      await tester.tap(_menuButtons.first);
      await tester.pumpAndSettle();

      expect(find.text('Delete'), findsOneWidget);
      expect(find.text('View History'), findsOneWidget);
      expect(find.text('Edit'), findsNothing);
    });

    testWidgets('has no menu when neither action is permitted', (tester) async {
      await _openConfig(tester, denied: const {'delete', 'audit-view'});

      expect(_menuButtons, findsNothing);
      expect(find.text('Annex'), findsOneWidget);
    });

    testWidgets('delete asks first, then deletes and reloads', (tester) async {
      final fakes = await _openConfig(tester);
      final asked = fakes.config.listQueries.length;

      await tester.tap(_menuButtons.first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Delete Mess Fooding Config'), findsOneWidget);
      expect(fakes.config.deleted, isEmpty);

      await tester.tap(_dialogButton('Delete'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(fakes.config.deleted, [2]);
      expect(fakes.config.listQueries, hasLength(asked + 1));
      expect(find.text('Annex'), findsNothing);
      await _settleToasts(tester);
    });

    group('create', () {
      // Only create is permitted among the FAB's actions, so it is a plain FAB.
      const onlyCreate = {'audit-view-model'};

      testWidgets('sends the picked location for the filtered company', (
        tester,
      ) async {
        final fakes = await _openConfig(tester, denied: onlyCreate);

        await tester.tap(find.byTooltip('Create Mess Fooding Config'));
        await tester.pumpAndSettle();
        expect(find.byType(MessFoodingConfigFormModal), findsOneWidget);

        await _pick(tester, 'Select Location', 'AX - Annex');
        await tester.tap(_submitIn(MessFoodingConfigFormModal));
        await tester.pumpAndSettle(const Duration(milliseconds: 100));

        expect(fakes.config.created.single, {'company': 7, 'location': 2});
        expect(find.byType(MessFoodingConfigFormModal), findsNothing);
        await _settleToasts(tester);
      });

      testWidgets('needs a location', (tester) async {
        final fakes = await _openConfig(tester, denied: onlyCreate);

        await tester.tap(find.byTooltip('Create Mess Fooding Config'));
        await tester.pumpAndSettle();
        await tester.tap(_submitIn(MessFoodingConfigFormModal));
        await tester.pump();

        expect(fakes.config.created, isEmpty);
        expect(find.byType(MessFoodingConfigFormModal), findsOneWidget);
        await _settleToasts(tester);
      });

      testWidgets('no create permission means no create button', (
        tester,
      ) async {
        await _openConfig(tester, denied: const {'create', 'audit-view-model'});

        expect(find.byTooltip('Create Mess Fooding Config'), findsNothing);
      });
    });
  });

  group('management screen', () {
    testWidgets('lists the headers with what payroll collected', (
      tester,
    ) async {
      await _openManagement(tester);

      expect(find.text('Mess Fooding Management'), findsOneWidget);
      expect(find.text('Annex'), findsOneWidget);
      expect(find.text('Submitted'), findsOneWidget);
      expect(
        find.textContaining('৳4,500.00', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('1 voucher(s) posted'), findsOneWidget);
      expect(find.text('Draft'), findsOneWidget);
      expect(find.text('Not collected by payroll yet'), findsOneWidget);
    });

    testWidgets('asks for the first company\'s list with no filters', (
      tester,
    ) async {
      final fakes = await _openManagement(tester);

      final query = fakes.header.listQueries.single;
      expect(query['company_id'], 7);
      expect(query['status'], isNull);
      expect(query['mess_fooding_id'], isNull);
      expect(query['pay_period_id'], isNull);
    });

    testWidgets('without view permission nothing is asked for', (tester) async {
      final fakes = await _openManagement(tester, denied: const {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(fakes.header.listQueries, isEmpty);
    });

    testWidgets('tapping a header opens its page', (tester) async {
      await _openManagement(tester);

      await tester.tap(find.text('Annex'));
      await tester.pumpAndSettle();

      expect(find.text('opened 2'), findsOneWidget);
    });

    testWidgets('the card menu has the history only', (tester) async {
      await _openManagement(tester);

      await tester.tap(_headerCardMenus.first);
      await tester.pumpAndSettle();

      expect(find.text('View History'), findsOneWidget);
      expect(find.text('Delete'), findsNothing);
    });

    testWidgets('a card shows the header\'s money', (tester) async {
      final fakes = _Fakes(
        header: FakeMessFoodingHeaderRepository(
          headers: [
            messFoodingHeader(
              id: 1,
              disbursed: 15000,
              collectable: 5000,
              collected: 4500,
            ),
          ],
        ),
      );
      await _openManagement(tester, fakes: fakes);

      expect(
        find.textContaining('Disbursed: ৳15,000.00', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.textContaining('Payroll Due: ৳5,000.00', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.textContaining('Net Balance: ৳10,000.00', findRichText: true),
        findsOneWidget,
      );
    });

    group('multi-select', () {
      testWidgets('is not offered without submit or finalize', (tester) async {
        await _openManagement(tester, denied: const {'submit', 'finalize'});

        expect(find.byTooltip('More'), findsNothing);
      });

      testWidgets('needs a pay period first, and says so', (tester) async {
        await _openSelecting(tester);

        await tester.tap(find.byTooltip('More'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Multi-Select'));
        await _pumpToast(tester);

        expect(
          find.text('Filter by a pay period to select its headers'),
          findsOneWidget,
        );
        expect(find.byType(SelectionModeBar), findsNothing);
        await _settleToasts(tester);
      });

      testWidgets('with a pay period it lists what can be selected', (
        tester,
      ) async {
        await _openSelecting(tester);
        await _filterByPayPeriod(tester);

        await _startMultiSelect(tester);

        expect(find.byType(SelectionModeBar), findsOneWidget);
        expect(find.text('0 selected'), findsOneWidget);
        expect(find.byType(Checkbox), findsNWidgets(3));

        await tester.tap(find.text('Select All'));
        await tester.pumpAndSettle();

        expect(find.text('2 selected'), findsOneWidget);
        // One draft to submit, one submitted header to finalize.
        expect(find.text('Submit (1)'), findsOneWidget);
        expect(find.text('Finalize (1)'), findsOneWidget);
      });

      testWidgets('each button needs its own permission', (tester) async {
        await _openSelecting(tester, denied: const {'finalize'});
        await _filterByPayPeriod(tester);
        await _startMultiSelect(tester);

        await tester.tap(find.text('Select All'));
        await tester.pumpAndSettle();

        // Only the draft is selectable without `finalize`.
        expect(find.text('1 selected'), findsOneWidget);
        expect(find.text('Submit (1)'), findsOneWidget);
        expect(find.textContaining('Finalize ('), findsNothing);
      });

      testWidgets('a long press selects the header', (tester) async {
        await _openSelecting(tester);
        await _filterByPayPeriod(tester);

        await tester.longPress(find.text('Head Office'));
        await tester.pumpAndSettle();

        expect(find.text('1 selected'), findsOneWidget);
      });

      testWidgets('a long press without a pay period only explains', (
        tester,
      ) async {
        await _openSelecting(tester);

        await tester.longPress(find.text('Head Office'));
        await _pumpToast(tester);

        expect(find.byType(SelectionModeBar), findsNothing);
        expect(
          find.text('Filter by a pay period to select its headers'),
          findsOneWidget,
        );
        await _settleToasts(tester);
      });

      testWidgets('cancel leaves selection mode', (tester) async {
        await _openSelecting(tester);
        await _filterByPayPeriod(tester);
        await _startMultiSelect(tester);

        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        expect(find.byType(SelectionModeBar), findsNothing);
        expect(find.text('Mess Fooding Management'), findsOneWidget);
      });

      testWidgets('clearing the pay period leaves selection mode', (
        tester,
      ) async {
        await _openSelecting(tester);
        await _filterByPayPeriod(tester);
        await _startMultiSelect(tester);

        await _headerProvider(tester).selectPayPeriod(null);
        await tester.pumpAndSettle();

        expect(find.byType(SelectionModeBar), findsNothing);
      });

      testWidgets('submitting asks first, then reports each header', (
        tester,
      ) async {
        final fakes = await _openSelecting(tester);
        await _filterByPayPeriod(tester);
        await _startMultiSelect(tester);
        await tester.tap(find.text('Select All'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Submit (1)'));
        await tester.pumpAndSettle();

        expect(
          find.byType(MessFoodingBulkActionConfirmationModal),
          findsOneWidget,
        );
        expect(find.text('Bulk Submit Headers'), findsOneWidget);
        expect(find.text('Selected Headers (1)'), findsOneWidget);
        // Nothing has been sent yet.
        expect(fakes.header.bulkCalls, isEmpty);

        await tester.tap(find.text('Submit 1 Header'));
        await tester.pumpAndSettle(const Duration(milliseconds: 100));

        expect(fakes.header.bulkCalls.single.ids, [1]);
        expect(fakes.header.bulkCalls.single.companyId, 7);
        expect(find.byType(MessFoodingBulkActionResultsDialog), findsOneWidget);
        expect(find.text('Bulk Submit Results'), findsOneWidget);
        expect(find.text('Submitted for finalization.'), findsOneWidget);
        await _settleToasts(tester);

        await tester.tap(find.text('Close').last);
        await tester.pumpAndSettle();
        // Selection is over and the list shows the new status.
        expect(find.byType(SelectionModeBar), findsNothing);
        expect(find.text('Submitted'), findsNWidgets(2));
      });

      testWidgets('finalizing sends only the submitted headers', (
        tester,
      ) async {
        final fakes = await _openSelecting(tester);
        await _filterByPayPeriod(tester);
        await _startMultiSelect(tester);
        await tester.tap(find.text('Select All'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Finalize (1)'));
        await tester.pumpAndSettle();
        expect(find.text('Bulk Finalize Headers'), findsOneWidget);
        await tester.tap(find.text('Finalize 1 Header'));
        await tester.pumpAndSettle(const Duration(milliseconds: 100));

        expect(fakes.header.bulkCalls.single.ids, [2]);
        expect(
          fakes.header.bulkCalls.single.action,
          MessFoodingBulkAction.finalize,
        );
        await _settleToasts(tester);
      });

      testWidgets('cancelling the confirmation sends nothing', (tester) async {
        final fakes = await _openSelecting(tester);
        await _filterByPayPeriod(tester);
        await _startMultiSelect(tester);
        await tester.tap(find.text('Select All'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Submit (1)'));
        await tester.pumpAndSettle();

        await tester.tap(find.widgetWithText(OutlinedButton, 'Cancel'));
        await tester.pumpAndSettle();

        expect(fakes.header.bulkCalls, isEmpty);
        // The selection is still there to adjust.
        expect(find.byType(SelectionModeBar), findsOneWidget);
        expect(find.text('2 selected'), findsOneWidget);
      });

      testWidgets('a header the backend refused is listed as failed', (
        tester,
      ) async {
        final fakes = _Fakes();
        fakes.header.bulkRefusals[1] = 'No Employees added. Cannot submit';
        await _openSelecting(tester, fakes: fakes);
        await _filterByPayPeriod(tester);
        await _startMultiSelect(tester);
        await tester.tap(find.text('Select All'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Submit (1)'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Submit 1 Header'));
        await tester.pumpAndSettle(const Duration(milliseconds: 100));

        expect(find.text('No Employees added. Cannot submit'), findsOneWidget);
        expect(find.text('Failed'), findsNWidgets(2));
        await _settleToasts(tester);
      });

      testWidgets('a header another user moved is no longer selected', (
        tester,
      ) async {
        final fakes = await _openSelecting(tester);
        await _filterByPayPeriod(tester);
        await _startMultiSelect(tester);
        await tester.tap(find.text('Select All'));
        await tester.pumpAndSettle();
        expect(find.text('2 selected'), findsOneWidget);

        // Someone finalizes the submitted header; the page is reloaded.
        fakes.header.headers = [
          messFoodingHeader(id: 2, location: 'Annex', status: 'Finalized'),
          messFoodingHeader(id: 1),
        ];
        await _headerProvider(tester).fetchHeaders();
        await tester.pumpAndSettle();

        expect(find.text('1 selected'), findsOneWidget);
        expect(find.textContaining('Finalize ('), findsOneWidget);
        expect(find.text('Finalize (0)'), findsOneWidget);
      });
    });

    group('create', () {
      const onlyCreate = {'audit-view-model'};

      testWidgets('sends the picked setup and period, then opens the header', (
        tester,
      ) async {
        final fakes = await _openManagement(tester, denied: onlyCreate);

        await tester.tap(find.byTooltip('Create Mess Fooding Header'));
        await tester.pumpAndSettle();
        expect(find.byType(MessFoodingHeaderFormModal), findsOneWidget);

        await _pick(tester, 'Select Setup', 'Annex');
        await _pick(tester, 'Select Pay Period', 'June 2026');
        await tester.tap(_submitIn(MessFoodingHeaderFormModal));
        await tester.pumpAndSettle(const Duration(milliseconds: 100));

        expect(fakes.header.created.single, {
          'mess_fooding': 6,
          'pay_period': 8,
        });
        expect(find.text('opened 101'), findsOneWidget);
        await _settleToasts(tester);
      });

      testWidgets('needs both picks', (tester) async {
        final fakes = await _openManagement(tester, denied: onlyCreate);

        await tester.tap(find.byTooltip('Create Mess Fooding Header'));
        await tester.pumpAndSettle();
        await _pick(tester, 'Select Setup', 'Annex');
        await tester.tap(_submitIn(MessFoodingHeaderFormModal));
        await tester.pump();

        expect(fakes.header.created, isEmpty);
        expect(find.byType(MessFoodingHeaderFormModal), findsOneWidget);
        await _settleToasts(tester);
      });
    });
  });

  group('pay period summary export', () {
    Future<_Fakes> openExport(WidgetTester tester, {_Fakes? fakes}) async {
      final opened = await _openManagement(tester, fakes: fakes);
      await _filterByPayPeriod(tester);
      await tester.tap(find.byTooltip('More'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Export Summary PDF'));
      await tester.pumpAndSettle();
      return opened;
    }

    testWidgets('is offered only once a pay period is filtered', (
      tester,
    ) async {
      await _openManagement(tester);
      await tester.tap(find.byTooltip('More'));
      await tester.pumpAndSettle();

      expect(find.text('Multi-Select'), findsOneWidget);
      expect(find.text('Export Summary PDF'), findsNothing);
    });

    testWidgets('needs the export permission', (tester) async {
      await _openManagement(tester, denied: const {'export'});
      await _filterByPayPeriod(tester);
      await tester.tap(find.byTooltip('More'));
      await tester.pumpAndSettle();

      expect(find.text('Export Summary PDF'), findsNothing);
    });

    testWidgets('every location starts ticked and goes without ids', (
      tester,
    ) async {
      final fakes = await openExport(tester);
      expect(find.text('2 of 2 locations selected'), findsOneWidget);

      await tester.tap(find.text('Export PDF'));
      await _pumpToast(tester);

      expect(fakes.header.summaryExports.single.payPeriodId, 9);
      expect(fakes.header.summaryExports.single.headerIds, isNull);
      expect(find.text('Downloaded: summary.pdf'), findsOneWidget);
      expect(find.byType(MessFoodingSummaryExportModal), findsNothing);
      await _settleToasts(tester);
    });

    testWidgets('a narrowed pick names its headers', (tester) async {
      final fakes = await openExport(tester);

      await tester.tap(
        find.descendant(
          of: find.byType(MessFoodingSummaryExportModal),
          matching: find.text('Annex'),
        ),
      );
      await tester.pump();
      expect(find.text('1 of 2 locations selected'), findsOneWidget);
      await tester.tap(find.text('Export PDF'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(fakes.header.summaryExports.single.headerIds, [1]);
      await _settleToasts(tester);
    });

    testWidgets('nothing ticked cannot be exported', (tester) async {
      final fakes = await openExport(tester);

      await tester.tap(find.text('Deselect All'));
      await tester.pump();
      await tester.tap(find.text('Export PDF'));
      await tester.pump();

      expect(fakes.header.summaryExports, isEmpty);
    });

    testWidgets('a refusal is shown and the sheet stays', (tester) async {
      final fakes = _Fakes();
      fakes.header.exportError = ApiException(
        statusCode: 404,
        message: 'No mess fooding records found for the given filters.',
      );
      await openExport(tester, fakes: fakes);

      await tester.tap(find.text('Export PDF'));
      await _pumpToast(tester);

      expect(
        find.text('No mess fooding records found for the given filters.'),
        findsOneWidget,
      );
      expect(find.byType(MessFoodingSummaryExportModal), findsOneWidget);
      await _settleToasts(tester);
    });
  });

  group('details screen', () {
    testWidgets('shows the header, the summary and the payroll collections', (
      tester,
    ) async {
      final fakes = _Fakes(
        header: FakeMessFoodingHeaderRepository(
          detail: messFoodingHeaderDetail(
            collections: [payrollCollectionJson()],
          ),
        ),
      );
      await _openDetails(tester, fakes: fakes);

      expect(find.text('Mess Fooding Header'), findsOneWidget);
      expect(find.text('Head Office — July 2026'), findsOneWidget);
      expect(find.text('Header Information'), findsOneWidget);
      expect(find.text('Draft'), findsOneWidget);
      expect(find.text('Financial Summary'), findsOneWidget);
      expect(find.text('৳15,000.00'), findsOneWidget);
      expect(find.text('৳5,000.00'), findsOneWidget);
      expect(find.text('৳4,500.00'), findsWidgets);
      expect(find.text('৳10,000.00'), findsOneWidget);
      expect(find.text('July 2026 Payroll'), findsOneWidget);
      expect(find.text('৳500.00 short'), findsOneWidget);
      expect(find.text('JV-0042 · POSTED'), findsOneWidget);
    });

    testWidgets('says no payroll run has collected yet', (tester) async {
      await _openDetails(tester);

      expect(
        find.text('No payroll run has collected against this header yet.'),
        findsOneWidget,
      );
    });

    testWidgets('has a tab for each thing the user may see', (tester) async {
      await _openDetails(tester);

      final tabs = find.byType(TabBar);
      expect(
        find.descendant(of: tabs, matching: find.text('Details')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: tabs, matching: find.text('Collection Records')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: tabs, matching: find.text('Disbursements')),
        findsOneWidget,
      );
    });

    testWidgets(
      'without the collection feature there is no tab and no totals',
      (tester) async {
        final fakes = await _openDetails(
          tester,
          deniedPairs: const {'mess-fooding-collection|view'},
        );

        expect(
          find.descendant(
            of: find.byType(TabBar),
            matching: find.text('Collection Records'),
          ),
          findsNothing,
        );
        expect(find.text('Financial Summary'), findsNothing);
        expect(fakes.collection.listQueries, isEmpty);
      },
    );

    testWidgets('with neither feature the page is the details alone', (
      tester,
    ) async {
      await _openDetails(
        tester,
        deniedPairs: const {
          'mess-fooding-collection|view',
          'mess-fooding-disbursement|view',
        },
      );

      expect(find.byType(TabBar), findsNothing);
      expect(find.text('Header Information'), findsOneWidget);
    });

    testWidgets('without view permission nothing is shown', (tester) async {
      final fakes = _Fakes();
      await _openDetails(tester, fakes: fakes, denied: const {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(find.text('Header Information'), findsNothing);
    });

    testWidgets('a failed load says why', (tester) async {
      final fakes = _Fakes(
        header: FakeMessFoodingHeaderRepository()
          ..detailsError = messFoodingError('Requested object was not found.'),
      );
      await _openDetails(tester, fakes: fakes);

      expect(find.text('Requested object was not found.'), findsOneWidget);
    });

    group('workflow', () {
      testWidgets('submit asks first, then submits and moves the status on', (
        tester,
      ) async {
        final fakes = await _openDetails(tester);

        await tester.tap(find.byTooltip('Submit Header'));
        await tester.pumpAndSettle();
        expect(find.text('Submit Mess Fooding Header'), findsOneWidget);
        expect(fakes.header.submitted, isEmpty);

        await tester.tap(_dialogButton('Submit'));
        await tester.pumpAndSettle(const Duration(milliseconds: 100));

        expect(fakes.header.submitted, [1]);
        expect(find.text('Submitted'), findsOneWidget);
        // Submitting hands over to finalizing.
        expect(find.byTooltip('Submit Header'), findsNothing);
        expect(find.byTooltip('Finalize Header'), findsOneWidget);
        await _settleToasts(tester);
      });

      testWidgets('cancelling submits nothing', (tester) async {
        final fakes = await _openDetails(tester);

        await tester.tap(find.byTooltip('Submit Header'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        expect(fakes.header.submitted, isEmpty);
      });

      testWidgets('submit needs the permission and a draft header', (
        tester,
      ) async {
        await _openDetails(tester, denied: const {'submit'});
        expect(find.byTooltip('Submit Header'), findsNothing);
      });

      testWidgets('a submitted header offers finalize, not submit', (
        tester,
      ) async {
        final fakes = _Fakes(
          header: FakeMessFoodingHeaderRepository(
            detail: messFoodingHeaderDetail(
              status: 'Submitted',
              canSubmit: false,
              canFinalize: true,
              canEdit: false,
              canDelete: false,
            ),
          ),
        );
        await _openDetails(tester, fakes: fakes);

        expect(find.byTooltip('Submit Header'), findsNothing);
        await tester.tap(find.byTooltip('Finalize Header'));
        await tester.pumpAndSettle();
        await tester.tap(_dialogButton('Finalize'));
        await tester.pumpAndSettle(const Duration(milliseconds: 100));

        expect(fakes.header.finalized, [1]);
        expect(find.text('Finalized'), findsOneWidget);
        await _settleToasts(tester);
      });

      testWidgets('the PDF is exported for the pay period', (tester) async {
        final fakes = await _openDetails(tester);

        await tester.tap(find.byTooltip('Export PDF'));
        await tester.pumpAndSettle();

        expect(fakes.header.exports.single.payPeriodId, 9);
        expect(fakes.header.exports.single.headerId, 1);
        await _settleToasts(tester);
      });

      testWidgets('without the export permission there is no PDF action', (
        tester,
      ) async {
        await _openDetails(tester, denied: const {'export'});
        expect(find.byTooltip('Export PDF'), findsNothing);
      });
    });

    group('edit and delete', () {
      testWidgets('delete asks first, then deletes and leaves the page', (
        tester,
      ) async {
        final fakes = await _openDetails(tester);

        await _expandFab(tester);
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Delete Header'));
        await tester.pumpAndSettle();
        expect(find.text('Delete Mess Fooding Header'), findsOneWidget);

        await tester.tap(_dialogButton('Delete'));
        await tester.pumpAndSettle(const Duration(milliseconds: 100));

        expect(fakes.header.deleted, [1]);
        expect(find.text('Header Information'), findsNothing);
        await _settleToasts(tester);
      });

      testWidgets('a header that is no longer a draft cannot be changed', (
        tester,
      ) async {
        final fakes = _Fakes(
          header: FakeMessFoodingHeaderRepository(
            detail: messFoodingHeaderDetail(
              status: 'Submitted',
              canSubmit: false,
              canFinalize: true,
              canEdit: false,
              canDelete: false,
            ),
          ),
        );
        await _openDetails(tester, fakes: fakes);

        // Only the audit history is left among the floating actions.
        expect(find.byType(ExpandableFab), findsNothing);
        expect(find.byTooltip('Edit Header'), findsNothing);
        expect(find.byTooltip('Delete Header'), findsNothing);
      });

      testWidgets('edit sends the picked setup and period', (tester) async {
        final fakes = await _openDetails(tester);

        await _expandFab(tester);
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Edit Header'));
        await tester.pumpAndSettle();
        expect(find.byType(MessFoodingHeaderFormModal), findsOneWidget);

        await _pick(tester, 'July 2026', 'June 2026');
        await tester.tap(_submitIn(MessFoodingHeaderFormModal));
        await tester.pumpAndSettle(const Duration(milliseconds: 100));

        expect(fakes.header.updated.single.id, 1);
        expect(fakes.header.updated.single.data, {
          'mess_fooding': 5,
          'pay_period': 8,
        });
        await _settleToasts(tester);
      });
    });

    group('disbursements tab', () {
      testWidgets('lists the disbursements and their total', (tester) async {
        final fakes = await _openDetails(tester);

        await _openTab(tester, 'Disbursements');

        expect(find.text('Disbursement Summary'), findsOneWidget);
        expect(find.text('Jul 10, 2026'), findsOneWidget);
        expect(find.text('৳5,000.00'), findsWidgets);
        expect(find.text('Jul 05, 2026'), findsOneWidget);
        expect(find.text('৳10,000.00'), findsWidgets);
        expect(fakes.disbursement.listQueries.single['header_id'], 1);
        expect(fakes.disbursement.listQueries.single['company_id'], 7);
      });

      testWidgets(
        'adding one sends the typed amount and a date in the period',
        (tester) async {
          final fakes = await _openDetails(
            tester,
            denied: const {'audit-view-model'},
          );
          await _openTab(tester, 'Disbursements');

          await tester.tap(find.byTooltip('Add Disbursement'));
          await tester.pumpAndSettle();
          expect(find.byType(MessFoodingDisbursementFormModal), findsOneWidget);

          await tester.enterText(_field('Amount (৳)'), '1200');
          await tester.tap(_submitIn(MessFoodingDisbursementFormModal));
          await tester.pumpAndSettle(const Duration(milliseconds: 100));

          final sent = fakes.disbursement.created.single;
          expect(sent['mess_fooding_header'], 1);
          expect(sent['amount'], '1200.00');
          expect(
            (sent['date'] as String).compareTo('2026-07-01') >= 0 &&
                (sent['date'] as String).compareTo('2026-07-31') <= 0,
            isTrue,
          );
          await _settleToasts(tester);
        },
      );

      testWidgets('an amount is required', (tester) async {
        final fakes = await _openDetails(
          tester,
          denied: const {'audit-view-model'},
        );
        await _openTab(tester, 'Disbursements');

        await tester.tap(find.byTooltip('Add Disbursement'));
        await tester.pumpAndSettle();
        await tester.tap(_submitIn(MessFoodingDisbursementFormModal));
        await tester.pump();

        expect(fakes.disbursement.created, isEmpty);
        expect(find.byType(MessFoodingDisbursementFormModal), findsOneWidget);
        await _settleToasts(tester);
      });

      testWidgets('a closed pay period blocks the form up front', (
        tester,
      ) async {
        final fakes = _Fakes(
          header: FakeMessFoodingHeaderRepository(
            detail: messFoodingHeaderDetail(periodStatus: 'CLOSED'),
          ),
        );
        await _openDetails(
          tester,
          fakes: fakes,
          denied: const {'audit-view-model'},
        );
        await _openTab(tester, 'Disbursements');

        await tester.tap(find.byTooltip('Add Disbursement'));
        await tester.pumpAndSettle();

        expect(find.textContaining('is not open'), findsOneWidget);
        final button = tester.widget<ElevatedButton>(
          _submitIn(MessFoodingDisbursementFormModal),
        );
        expect(button.onPressed, isNull);
      });

      testWidgets('rows of a submitted header cannot be changed', (
        tester,
      ) async {
        final fakes = _Fakes(
          header: FakeMessFoodingHeaderRepository(
            detail: messFoodingHeaderDetail(
              status: 'Submitted',
              canSubmit: false,
              canFinalize: true,
              canEdit: false,
              canDelete: false,
            ),
          ),
        );
        await _openDetails(
          tester,
          fakes: fakes,
          denied: const {'audit-view-model'},
        );
        await _openTab(tester, 'Disbursements');

        expect(find.byTooltip('Add Disbursement'), findsNothing);
        await tester.tap(_menuButtons.first);
        await tester.pumpAndSettle();
        expect(find.text('Edit'), findsNothing);
        expect(find.text('Delete'), findsNothing);
        expect(find.text('View History'), findsOneWidget);
      });

      testWidgets('deleting one asks first and refreshes the summary', (
        tester,
      ) async {
        final fakes = await _openDetails(tester);
        await _openTab(tester, 'Disbursements');
        final askedTotals = fakes.collection.listQueries.length;

        await tester.tap(_menuButtons.first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();
        expect(find.text('Delete Disbursement'), findsOneWidget);
        await tester.tap(_dialogButton('Delete'));
        await tester.pumpAndSettle(const Duration(milliseconds: 100));

        expect(fakes.disbursement.deleted, [2]);
        // The header's totals are asked for again.
        expect(fakes.collection.listQueries.length, greaterThan(askedTotals));
        await _settleToasts(tester);
      });
    });

    group('collection records tab', () {
      testWidgets('lists the records with their employees and amounts', (
        tester,
      ) async {
        final fakes = await _openDetails(tester);

        await _openTab(tester, 'Collection Records');

        expect(find.text('Jane Doe'), findsOneWidget);
        expect(find.text('EMP-001'), findsOneWidget);
        expect(find.text('John Roe'), findsOneWidget);
        expect(find.text('৳200.00'), findsOneWidget);
        final query = fakes.collection.listQueries.last;
        expect(query['header_id'], 1);
        expect(query['company_id'], 7);
        expect(query['page_size'], 30);
      });

      testWidgets('adding one sends the picked employee and the amount', (
        tester,
      ) async {
        final fakes = await _openDetails(
          tester,
          denied: {'audit-view-model', ..._noBulk},
        );
        await _openTab(tester, 'Collection Records');

        await tester.tap(find.byTooltip('Add Collection Record'));
        await tester.pumpAndSettle();
        expect(find.byType(MessFoodingCollectionFormModal), findsOneWidget);
        // What is left of the disbursements is shown.
        expect(
          find.text('Remaining disbursement budget: ৳10,000.00'),
          findsOneWidget,
        );
        // The header's period is named, so people who left in it are offered.
        expect(
          fakes.collection.employeeQueries.single['pay_period_id'],
          isNotNull,
        );

        await _pick(tester, 'Select Employee', 'EMP-002 - John Roe');
        await tester.enterText(_field('Amount (৳)'), '75.5');
        await tester.tap(_submitIn(MessFoodingCollectionFormModal));
        await tester.pumpAndSettle(const Duration(milliseconds: 100));

        final sent = fakes.collection.created.single;
        expect(sent['mess_fooding_header'], 1);
        expect(sent['employee'], 'EMP-002');
        expect(sent['amount'], '75.50');
        await _settleToasts(tester);
      });

      testWidgets('an employee is required', (tester) async {
        final fakes = await _openDetails(
          tester,
          denied: {'audit-view-model', ..._noBulk},
        );
        await _openTab(tester, 'Collection Records');

        await tester.tap(find.byTooltip('Add Collection Record'));
        await tester.pumpAndSettle();
        await tester.enterText(_field('Amount (৳)'), '10');
        await tester.tap(_submitIn(MessFoodingCollectionFormModal));
        await tester.pump();

        expect(fakes.collection.created, isEmpty);
        await _settleToasts(tester);
      });

      testWidgets('editing fixes the employee and sends the date and amount', (
        tester,
      ) async {
        final fakes = await _openDetails(tester);
        await _openTab(tester, 'Collection Records');

        await tester.tap(_menuButtons.first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Edit'));
        await tester.pumpAndSettle();
        expect(find.byType(MessFoodingCollectionFormModal), findsOneWidget);
        // The record's own amount is handed back to the budget it comes from.
        expect(
          find.text('Remaining disbursement budget: ৳10,150.00'),
          findsOneWidget,
        );
        expect(fakes.collection.employeeQueries, isEmpty);

        await tester.enterText(_field('Amount (৳)'), '160');
        await tester.tap(_submitIn(MessFoodingCollectionFormModal));
        await tester.pumpAndSettle(const Duration(milliseconds: 100));

        final update = fakes.collection.updated.single;
        expect(update.id, 2);
        expect(update.data['amount'], '160.00');
        expect(update.data.containsKey('employee'), isFalse);
        await _settleToasts(tester);
      });

      testWidgets('bulk operations are offered with the bulk permission', (
        tester,
      ) async {
        await _openDetails(tester, denied: const {'audit-view-model'});
        await _openTab(tester, 'Collection Records');

        await _expandFab(tester);
        await tester.pumpAndSettle();
        expect(find.byTooltip('Bulk Operations'), findsOneWidget);
      });

      testWidgets('one format\'s permission is enough', (tester) async {
        await _openDetails(
          tester,
          denied: const {'audit-view-model'},
          deniedPairs: const {
            'mess-fooding-collection|bulk_upload',
            'mess-fooding-collection|bulk-upload-excel',
            'mess-fooding-collection|bulk-upload-json',
          },
        );
        await _openTab(tester, 'Collection Records');

        await _expandFab(tester);
        await tester.pumpAndSettle();
        expect(find.byTooltip('Bulk Operations'), findsOneWidget);
      });

      testWidgets('bulk operations are absent without any bulk permission', (
        tester,
      ) async {
        await _openDetails(
          tester,
          denied: const {
            'audit-view-model',
            'bulk_upload',
            'bulk-upload-excel',
            'bulk-upload-csv',
            'bulk-upload-json',
          },
        );
        await _openTab(tester, 'Collection Records');

        expect(find.byTooltip('Bulk Operations'), findsNothing);
      });

      testWidgets('the chooser offers the upload and its history', (
        tester,
      ) async {
        await _openDetails(tester, denied: const {'audit-view-model'});
        await _openTab(tester, 'Collection Records');
        await _expandFab(tester);

        await tester.tap(find.byTooltip('Bulk Operations'));
        await tester.pumpAndSettle();

        expect(find.text('Bulk Upload'), findsOneWidget);
        expect(find.text('Upload History'), findsOneWidget);
      });
    });
  });
}
