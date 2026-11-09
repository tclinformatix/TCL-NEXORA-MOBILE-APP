import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/payroll/bank_advice_models.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/payrollProviders/bank_advice_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/payrollRepositories/bank_advice_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/payroll/bank_advice_details_screen.dart';
import 'package:nexora/screens/payroll/bank_advice_screen.dart';
import 'package:nexora/screens/payroll/bank_advice_template_editor_screen.dart';
import 'package:nexora/screens/payroll/bank_advice_templates_screen.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/bank_advice_fixtures.dart';
import '../helpers/my_advance_fixtures.dart' show FakeAuthProvider;

/// What a pushed route was opened with.
Object? _routeArgs;
String? _routeName;

/// The toast manager is global: let any toast a test raised expire.
Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

/// A toast animates in; it is on screen after about 600 ms of frames.
Future<void> _showToasts(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<FakeBankAdviceRepository> _open(
  WidgetTester tester,
  Widget home, {
  FakeBankAdviceRepository? repository,
  Set<String> denied = const {},
  Set<String> deniedFeatures = const {},
}) async {
  tester.view.physicalSize = const Size(420, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  _routeArgs = null;
  _routeName = null;

  // The test font is far wider than the real one, so rows that fit on a phone
  // overflow here; nothing else is excused.
  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().contains('overflowed')) return;
    original?.call(details);
  };
  addTearDown(() => FlutterError.onError = original);

  final repo = repository ?? FakeBankAdviceRepository();
  Route<void>? page(RouteSettings settings, String label) => MaterialPageRoute(
    settings: settings,
    builder: (_) {
      _routeName = settings.name;
      _routeArgs = settings.arguments;
      return Scaffold(appBar: AppBar(), body: Text(label));
    },
  );

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<BankAdviceRepository>.value(value: repo),
        ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
        ChangeNotifierProvider<PermissionsProvider>.value(
          value: FeatureGatedPermissions(
            denied: denied,
            deniedFeatures: deniedFeatures,
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => BankAdviceProvider(repository: repo),
        ),
      ],
      child: ToastificationWrapper(
        child: MaterialApp(
          navigatorKey: AppRoutes.navigatorKey,
          onGenerateRoute: (settings) => switch (settings.name) {
            AppRoutes.bankAdviceDetails => page(settings, 'letter page'),
            AppRoutes.payrollDisbursementDetails => page(
              settings,
              'disbursement page',
            ),
            AppRoutes.bankAdviceTemplates => page(settings, 'templates page'),
            AppRoutes.bankAdviceTemplateEditor => page(settings, 'editor page'),
            _ => null,
          },
          home: home,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

Finder _searchField() => find.descendant(
  of: find.byWidgetPredicate(
    (w) =>
        w is CustomTextFormField && w.hint == 'Search by reference number...',
  ),
  matching: find.byType(TextField),
);

void main() {
  group('the register', () {
    testWidgets('lists every letter with its status, amount and bank', (
      tester,
    ) async {
      await _open(tester, const BankAdviceScreen());

      expect(find.text('ADV/2026/0001'), findsOneWidget);
      expect(find.text('ADV/2026/0002'), findsOneWidget);
      expect(find.text('Draft'), findsOneWidget);
      expect(find.text('Issued'), findsOneWidget);
      expect(
        find.textContaining('120,000.00', findRichText: true),
        findsNWidgets(2),
      );
      expect(find.text('City Bank · Gulshan'), findsNWidgets(2));
      expect(find.text('Head Office'), findsNWidgets(2));
      expect(find.text('Acme Ltd'), findsOneWidget);
      // Raising a letter belongs to the payroll run, and the page says so.
      expect(find.textContaining('Generate Bank Advice'), findsOneWidget);
    });

    testWidgets('opening a letter goes to its page with its id', (
      tester,
    ) async {
      await _open(tester, const BankAdviceScreen());

      await tester.tap(find.text('ADV/2026/0002'));
      await tester.pumpAndSettle();

      expect(_routeName, AppRoutes.bankAdviceDetails);
      expect(_routeArgs, 2);
    });

    testWidgets('coming back re-reads the register', (tester) async {
      final repo = await _open(tester, const BankAdviceScreen());
      final before = repo.adviceQueries.length;

      await tester.tap(find.text('ADV/2026/0001'));
      await tester.pumpAndSettle();
      AppRoutes.navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();

      expect(repo.adviceQueries.length, greaterThan(before));
    });

    testWidgets('searching asks the server for the reference, after a pause', (
      tester,
    ) async {
      final repo = await _open(tester, const BankAdviceScreen());

      await tester.enterText(_searchField(), '0002');
      await tester.pump(const Duration(milliseconds: 300));
      expect(repo.adviceQueries.last.search, isNull);

      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      expect(repo.adviceQueries.last.search, '0002');
      expect(find.text('ADV/2026/0001'), findsNothing);
      expect(find.text('ADV/2026/0002'), findsOneWidget);
    });

    testWidgets('a search that matches nothing says so', (tester) async {
      await _open(tester, const BankAdviceScreen());

      await tester.enterText(_searchField(), 'nope');
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(find.text('No Results Found'), findsOneWidget);
      expect(find.text('No advices match these filters.'), findsOneWidget);
    });

    testWidgets('an empty register explains where letters come from', (
      tester,
    ) async {
      final repo = FakeBankAdviceRepository()..advices = [];
      await _open(tester, const BankAdviceScreen(), repository: repo);

      expect(find.text('No Bank Advices'), findsOneWidget);
      expect(
        find.textContaining('raised from an approved payroll run'),
        findsOneWidget,
      );
    });

    testWidgets('a failed list can be retried', (tester) async {
      final repo = FakeBankAdviceRepository();
      var fail = true;
      repo.advicesHandler = (query) async {
        if (fail) throw Exception('network');
        return const [];
      };
      await _open(tester, const BankAdviceScreen(), repository: repo);

      expect(find.text('Could not load the bank advices'), findsOneWidget);
      fail = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Could not load the bank advices'), findsNothing);
    });

    testWidgets('the Templates icon needs payroll-settings, and opens them', (
      tester,
    ) async {
      await _open(tester, const BankAdviceScreen());
      expect(find.byTooltip('Bank advice templates'), findsOneWidget);

      await tester.tap(find.byTooltip('Bank advice templates'));
      await tester.pumpAndSettle();
      expect(_routeName, AppRoutes.bankAdviceTemplates);
    });

    testWidgets('without payroll-settings there is no Templates icon', (
      tester,
    ) async {
      await _open(
        tester,
        const BankAdviceScreen(),
        deniedFeatures: {'payroll-settings'},
      );
      expect(find.text('ADV/2026/0001'), findsOneWidget);
      expect(find.byTooltip('Bank advice templates'), findsNothing);
    });

    testWidgets('a user without the company list still sees their letters', (
      tester,
    ) async {
      final repo = FakeBankAdviceRepository()
        ..companiesError = ApiException(statusCode: 403, message: 'Forbidden');
      await _open(tester, const BankAdviceScreen(), repository: repo);

      expect(find.text('ADV/2026/0001'), findsOneWidget);
      expect(repo.adviceQueries.single.companyId, isNull);
    });

    testWidgets('without view permission the page says so', (tester) async {
      final repo = await _open(
        tester,
        const BankAdviceScreen(),
        denied: {'view'},
      );

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(find.text('ADV/2026/0001'), findsNothing);
      expect(repo.adviceQueries, isEmpty);
    });

    testWidgets('the filter drawer offers status and a date range', (
      tester,
    ) async {
      await _open(tester, const BankAdviceScreen());

      await tester.tap(find.byTooltip('Bank Advice Filters'));
      await tester.pumpAndSettle();

      expect(find.text('Company', findRichText: true), findsWidgets);
      expect(find.text('Status', findRichText: true), findsWidgets);
      expect(find.text('Date from', findRichText: true), findsOneWidget);
      expect(find.text('Date to', findRichText: true), findsOneWidget);
    });
  });

  group('a letter', () {
    Future<FakeBankAdviceRepository> open(
      WidgetTester tester, {
      String status = 'DRAFT',
      Set<String> denied = const {},
      Set<String> deniedFeatures = const {},
      FakeBankAdviceRepository? repository,
    }) {
      final repo = repository ?? FakeBankAdviceRepository();
      repo.details[1] = adviceJson(status: status);
      return _open(
        tester,
        const BankAdviceDetailsScreen(adviceId: 1),
        repository: repo,
        denied: denied,
        deniedFeatures: deniedFeatures,
      );
    }

    Future<void> openMenu(WidgetTester tester) async {
      await tester.tap(find.byTooltip('More actions'));
      await tester.pumpAndSettle();
    }

    testWidgets('shows the letter, the payroll it belongs to and the total', (
      tester,
    ) async {
      await open(tester);

      expect(find.text('ADV/2026/0001'), findsWidgets);
      expect(find.text('Details'), findsOneWidget);
      expect(find.text('Schedule (2)'), findsOneWidget);
      expect(find.text('City Bank'), findsOneWidget);
      expect(find.text('0011-223344'), findsOneWidget);
      expect(find.text('The Manager'), findsOneWidget);
      expect(find.text('Grace Hopper'), findsOneWidget);
      expect(find.text('Standard'), findsOneWidget);
      expect(find.text('Oct 2026'), findsOneWidget);
      expect(find.text('Not disbursed yet'), findsOneWidget);

      // The total is at the foot of a long page.
      await tester.scrollUntilVisible(
        find.text('120,000.00'),
        300,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('120,000.00'), findsOneWidget);
      expect(find.text('One lakh twenty thousand taka only'), findsOneWidget);
    });

    testWidgets('warns about the employee the bank cannot credit', (
      tester,
    ) async {
      await open(tester);
      expect(
        find.textContaining('1 employee has no bank account number'),
        findsOneWidget,
      );
    });

    testWidgets('a letter with every account number has no warning', (
      tester,
    ) async {
      final repo = FakeBankAdviceRepository();
      repo.details[1] = adviceJson(lines: [adviceLineJson()]);
      await _open(
        tester,
        const BankAdviceDetailsScreen(adviceId: 1),
        repository: repo,
      );
      expect(find.textContaining('no bank account number'), findsNothing);
    });

    testWidgets('the schedule lists each employee, marking the missing '
        'account', (tester) async {
      await open(tester);

      await tester.tap(find.text('Schedule (2)'));
      await tester.pumpAndSettle();

      expect(find.text('Ada Lovelace'), findsOneWidget);
      expect(find.text('Alan Turing'), findsOneWidget);
      expect(find.text('A/C: 1234567890'), findsOneWidget);
      expect(find.text('A/C: Missing'), findsOneWidget);
      expect(find.text('40,000.00'), findsOneWidget);
      expect(find.text('Total · 2 employees'), findsOneWidget);
    });

    testWidgets('a draft offers every action in the overflow menu', (
      tester,
    ) async {
      await open(tester);
      await openMenu(tester);

      for (final label in [
        'Open letter',
        'Mark as issued',
        'Cancel advice',
        'Delete',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
    });

    testWidgets('an issued letter can be withdrawn, not issued or deleted', (
      tester,
    ) async {
      await open(tester, status: 'ISSUED');

      // Two actions: plain icons, no menu.
      expect(find.byTooltip('More actions'), findsNothing);
      expect(find.byTooltip('Open letter'), findsOneWidget);
      expect(find.byTooltip('Cancel advice'), findsOneWidget);
      expect(find.byTooltip('Mark as issued'), findsNothing);
      expect(find.byTooltip('Delete'), findsNothing);
    });

    testWidgets('a letter paid against has only the PDF', (tester) async {
      await open(tester, status: 'DISBURSED');
      expect(find.byTooltip('Open letter'), findsOneWidget);
      expect(find.byTooltip('Cancel advice'), findsNothing);
    });

    testWidgets('without update and delete there is only the PDF', (
      tester,
    ) async {
      await open(tester, denied: {'update', 'delete'});
      expect(find.byTooltip('Open letter'), findsOneWidget);
      expect(find.byTooltip('More actions'), findsNothing);
      expect(find.byTooltip('Cancel advice'), findsNothing);
    });

    testWidgets('opening the letter asks for its PDF', (tester) async {
      final repo = await open(tester, status: 'ISSUED');
      await tester.tap(find.byTooltip('Open letter'));
      await tester.pumpAndSettle();
      expect(repo.calls, contains('letter:1'));
    });

    testWidgets('issuing asks first, then freezes the letter and warns', (
      tester,
    ) async {
      final repo = FakeBankAdviceRepository()
        ..issueWarnings = ['1 employee(s) have no bank account number.'];
      await open(tester, repository: repo);

      await openMenu(tester);
      await tester.tap(find.text('Mark as issued'));
      await tester.pumpAndSettle();

      expect(find.textContaining('The figures are frozen'), findsOneWidget);
      expect(repo.calls, isNot(contains('issue:1')));

      await tester.tap(
        find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.text('Mark as Issued'),
            )
            .last,
      );
      await _showToasts(tester);

      expect(repo.calls, contains('issue:1'));
      expect(
        find.text('1 employee(s) have no bank account number.'),
        findsOneWidget,
      );
      // The page re-read the letter: it is issued now.
      expect(find.byTooltip('Mark as issued'), findsNothing);
      await _settleToasts(tester);
    });

    testWidgets('cancelling asks first, then withdraws the letter', (
      tester,
    ) async {
      final repo = await open(tester, status: 'ISSUED');

      await tester.tap(find.byTooltip('Cancel advice'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('reference number stays used'),
        findsOneWidget,
      );

      await tester.tap(
        find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.text('Cancel Advice'),
            )
            .last,
      );
      await _showToasts(tester);

      expect(repo.calls, contains('cancel:1'));
      expect(find.text('Cancelled'), findsWidgets);
      expect(find.byTooltip('Cancel advice'), findsNothing);
      await _settleToasts(tester);
    });

    testWidgets('deleting a draft asks first, deletes and leaves the page', (
      tester,
    ) async {
      final repo = await open(tester);

      await openMenu(tester);
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Nothing has been given to the bank'),
        findsOneWidget,
      );

      await tester.tap(
        find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.text('Delete'),
            )
            .last,
      );
      await _showToasts(tester);

      expect(repo.calls, contains('delete-advice:1'));
      await _settleToasts(tester);
      await tester.pumpAndSettle();
      expect(find.byType(BankAdviceDetailsScreen), findsNothing);
    });

    testWidgets('a refusal is shown and the letter stays', (tester) async {
      final repo = FakeBankAdviceRepository()
        ..actionError = ApiException(
          statusCode: 400,
          message: 'Reverse the payroll disbursement first.',
        );
      await open(tester, status: 'ISSUED', repository: repo);

      await tester.tap(find.byTooltip('Cancel advice'));
      await tester.pumpAndSettle();
      await tester.tap(
        find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.text('Cancel Advice'),
            )
            .last,
      );
      await _showToasts(tester);

      expect(
        find.text('Reverse the payroll disbursement first.'),
        findsOneWidget,
      );
      expect(find.byTooltip('Cancel advice'), findsOneWidget);
      await _settleToasts(tester);
    });

    testWidgets('a disburser can open the run in Payroll Disbursement', (
      tester,
    ) async {
      await open(tester, status: 'ISSUED');

      await tester.ensureVisible(find.text('Open in Disbursement'));
      await tester.tap(find.text('Open in Disbursement'));
      await tester.pumpAndSettle();

      expect(_routeName, AppRoutes.payrollDisbursementDetails);
      expect(_routeArgs, 40);
    });

    testWidgets('the payroll run is not in the app yet, and says so', (
      tester,
    ) async {
      await open(tester);

      await tester.ensureVisible(find.text('Open Payroll Run'));
      await tester.tap(find.text('Open Payroll Run'));
      await _showToasts(tester);

      expect(
        find.text('The payroll run is not available in the app yet.'),
        findsOneWidget,
      );
      await _settleToasts(tester);
    });

    testWidgets('a letter is readable through the disbursement feature alone', (
      tester,
    ) async {
      // The server lets a disburser read the letter they pay against; the
      // check passes while any of the three features grants view.
      await open(
        tester,
        deniedFeatures: {'bank-advice', 'payroll-run-management'},
      );
      expect(find.text('Schedule (2)'), findsOneWidget);
      // ...but not touch it.
      expect(find.byTooltip('Open letter'), findsOneWidget);
    });

    testWidgets('without view permission the page says so', (tester) async {
      await open(tester, denied: {'view'});
      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(find.text('Schedule (2)'), findsNothing);
    });

    testWidgets('a letter that cannot be loaded can be retried', (
      tester,
    ) async {
      final repo = _FailingOnce();
      await _open(
        tester,
        const BankAdviceDetailsScreen(adviceId: 1),
        repository: repo,
      );
      expect(find.text('Could not load the bank advice'), findsOneWidget);

      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Schedule (2)'), findsOneWidget);
    });
  });

  group('the layouts', () {
    Future<FakeBankAdviceRepository> open(
      WidgetTester tester, {
      FakeBankAdviceRepository? repository,
      Set<String> denied = const {},
      Set<String> deniedFeatures = const {},
    }) => _open(
      tester,
      const BankAdviceTemplatesScreen(),
      repository: repository,
      denied: denied,
      deniedFeatures: deniedFeatures,
    );

    testWidgets('lists each layout with what tells it apart', (tester) async {
      await open(tester);

      expect(find.text('Bank Advice Templates'), findsOneWidget);
      expect(find.text('Acme Ltd'), findsOneWidget);
      expect(find.text('Standard'), findsOneWidget);
      expect(find.text('Short Form'), findsOneWidget);
      expect(find.text('Default'), findsOneWidget);
      expect(find.text('Inactive'), findsOneWidget);
      expect(find.text('5 blocks'), findsNWidgets(2));
      expect(find.textContaining('Lakh / Crore'), findsNWidgets(2));
      expect(find.text('Edit Template'), findsNWidgets(2));
    });

    testWidgets('a company with none gets an invitation to make one', (
      tester,
    ) async {
      final repo = FakeBankAdviceRepository()..templates = [];
      await open(tester, repository: repo);

      expect(find.text('No bank advice templates yet'), findsOneWidget);
      expect(find.text('New Template'), findsOneWidget);
      // The empty state has its own button, so there is no FAB.
      expect(find.byType(FloatingActionButton), findsNothing);
    });

    testWidgets('New opens the editor with the catalogue and create rights', (
      tester,
    ) async {
      await open(tester);

      await tester.tap(find.byTooltip('New Template'));
      await tester.pumpAndSettle();

      expect(_routeName, AppRoutes.bankAdviceTemplateEditor);
      final args = _routeArgs as BankAdviceTemplateEditorArgs;
      expect(args.companyId, 7);
      expect(args.template, isNull);
      expect(args.canSave, isTrue);
      expect(args.catalogue.scheduleColumns, isNotEmpty);
    });

    testWidgets('Edit opens the editor on that layout', (tester) async {
      await open(tester);

      await tester.tap(find.text('Edit Template').first);
      await tester.pumpAndSettle();

      final args = _routeArgs as BankAdviceTemplateEditorArgs;
      expect(args.template!.name, 'Standard');
    });

    testWidgets('without create there is no FAB; without update it is View', (
      tester,
    ) async {
      await open(tester, denied: {'create', 'update'});

      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.text('Edit Template'), findsNothing);
      expect(find.text('View Template'), findsNWidgets(2));

      await tester.tap(find.text('View Template').first);
      await tester.pumpAndSettle();
      expect((_routeArgs as BankAdviceTemplateEditorArgs).canSave, isFalse);
    });

    testWidgets('the menu offers Make default only where it applies', (
      tester,
    ) async {
      await open(tester);

      // Standard is the default; Short Form is inactive: neither can be made
      // the default.
      await tester.tap(find.byTooltip('Template actions').first);
      await tester.pumpAndSettle();
      expect(find.text('Sample PDF'), findsOneWidget);
      expect(find.text('Duplicate'), findsOneWidget);
      expect(find.text('Make default'), findsNothing);
    });

    testWidgets('Duplicate and the sample PDF act', (tester) async {
      final repo = await open(tester);

      await tester.tap(find.byTooltip('Template actions').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sample PDF'));
      await tester.pumpAndSettle();
      expect(repo.calls, contains('pdf:1'));

      await tester.tap(find.byTooltip('Template actions').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Duplicate'));
      await _showToasts(tester);
      expect(repo.calls, contains('duplicate:1'));
      expect(find.text('copy'), findsOneWidget);
      await _settleToasts(tester);
    });

    testWidgets('Delete asks first, then removes the layout', (tester) async {
      final repo = await open(tester);

      await tester.tap(find.byTooltip('Template actions').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Delete Bank Advice Template'), findsOneWidget);
      expect(repo.calls, isNot(contains('delete:2')));

      await tester.tap(
        find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.text('Delete'),
            )
            .last,
      );
      await _showToasts(tester);

      expect(repo.calls, contains('delete:2'));
      expect(find.text('Short Form'), findsNothing);
      await _settleToasts(tester);
    });

    testWidgets('without payroll-settings the page says so', (tester) async {
      await open(tester, deniedFeatures: {'payroll-settings'});
      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(find.text('Standard'), findsNothing);
    });

    testWidgets('the company comes from the filter drawer', (tester) async {
      await open(tester);

      await tester.tap(find.byTooltip('Bank Advice Template Filters'));
      await tester.pumpAndSettle();
      expect(find.text('Company', findRichText: true), findsWidgets);
    });
  });
}

/// A repository whose first read of the letter fails.
class _FailingOnce extends FakeBankAdviceRepository {
  bool _failed = false;

  @override
  Future<BankAdviceModel> fetchAdvice(int id) async {
    if (!_failed) {
      _failed = true;
      throw ApiException(statusCode: 500, message: 'boom');
    }
    return super.fetchAdvice(id);
  }
}
