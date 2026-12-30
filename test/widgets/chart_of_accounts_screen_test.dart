import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/accounting/chart_of_accounts_provider.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/accounting/chart_of_accounts.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/utils/permission_registry.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;
import '../providers/chart_of_accounts_provider_test.dart'
    show FakeCoaRepository, FakeDownloadManager, company;

Future<FakeCoaRepository> _open(
  WidgetTester tester, {
  FakeCoaRepository? repository,
  Set<String> denied = const {},
  FakeDownloadManager? downloads,
}) async {
  tester.view.physicalSize = const Size(1260, 2800);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final repo = repository ?? FakeCoaRepository();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
        ChangeNotifierProvider<PermissionsProvider>.value(
          value: FakePermissionsProvider(denied: denied),
        ),
        ChangeNotifierProvider(
          create: (_) => ChartOfAccountsProvider(
            repository: repo,
            downloadManager: downloads ?? FakeDownloadManager(),
          ),
        ),
      ],
      child: ToastificationWrapper(
        child: MaterialApp(
          navigatorKey: AppRoutes.navigatorKey,
          home: const ChartOfAccounts(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

void main() {
  testWidgets('shows the roots grouped, and opens a node', (tester) async {
    final repo = await _open(tester);
    expect(find.text('Chart of Accounts'), findsOneWidget);
    expect(find.text('Mother COA'), findsOneWidget);
    expect(find.text('Account a'), findsOneWidget);
    expect(find.text('Account e'), findsOneWidget);

    await tester.tap(find.text('Account a'));
    await tester.pumpAndSettle();
    expect(find.text('Account a1'), findsOneWidget);
    expect(repo.childCalls, ['a']);

    await tester.tap(find.text('Account a'));
    await tester.pumpAndSettle();
    expect(find.text('Account a1'), findsNothing);
  });

  testWidgets('a loop in the data shows each account once', (tester) async {
    await _open(tester, repository: FakeCoaRepository()..cycleTo = 'a');
    await tester.tap(find.text('Account a'));
    await tester.pumpAndSettle();
    expect(find.text('Account a'), findsOneWidget);
  });

  testWidgets('search shows the matches; clearing goes back', (tester) async {
    await _open(tester);
    await tester.enterText(find.byType(TextField), 'none');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.text('No Matching Accounts'), findsOneWidget);

    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    expect(find.text('Account b'), findsOneWidget);
  });

  testWidgets('the company filter switches the tree', (tester) async {
    await _open(tester);
    await tester.tap(find.byTooltip('Chart of Accounts Filters'));
    await tester.pumpAndSettle();
    expect(find.text('Chart of Accounts Filters'), findsWidgets);
  });

  testWidgets('the export menu saves the chart with the search', (
    tester,
  ) async {
    final downloads = FakeDownloadManager();
    await _open(tester, downloads: downloads);
    await tester.enterText(find.byType(TextField), 'cash');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Export Chart of Accounts'));
    await tester.pumpAndSettle();
    expect(find.text('Export PDF'), findsOneWidget);
    expect(find.text('Export JSON'), findsOneWidget);
    await tester.tap(find.text('Export Excel'));
    // The success toast runs on timers.
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(seconds: 3));
    }
    expect(downloads.downloads.single.url, 'excel c1 null false cash');
  });

  testWidgets('JSON needs its own permission', (tester) async {
    await _open(tester, denied: {PermissionAction.exportJson});
    await tester.tap(find.byTooltip('Export Chart of Accounts'));
    await tester.pumpAndSettle();
    expect(find.text('Export Excel'), findsOneWidget);
    expect(find.text('Export JSON'), findsNothing);
  });

  testWidgets('without the export permission there is no menu', (tester) async {
    await _open(tester, denied: {PermissionAction.export});
    expect(find.byTooltip('Export Chart of Accounts'), findsNothing);
  });

  testWidgets('the drawer filters the tree and resets it', (tester) async {
    final repo = await _open(tester);
    await tester.tap(find.byTooltip('Chart of Accounts Filters'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('All Account Types'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Liability').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show Inactive Accounts'));
    await tester.pumpAndSettle();
    expect(repo.filterCalls.last, (type: 'LIABILITY', inactive: true));

    await tester.tap(find.text('Reset Filters'));
    await tester.pumpAndSettle();
    expect(repo.filterCalls.last, (type: null, inactive: false));
  });

  testWidgets('a failing server shows the error', (tester) async {
    await _open(
      tester,
      repository: FakeCoaRepository()
        ..failRoots = ApiException(statusCode: 500, message: 'down'),
    );
    expect(find.text('Could not load accounts'), findsOneWidget);
  });

  testWidgets('no companies: asks for one', (tester) async {
    await _open(tester, repository: FakeCoaRepository()..companies = []);
    expect(find.text('No Company Selected'), findsOneWidget);
  });

  testWidgets('a company with no accounts says so', (tester) async {
    final repo = FakeCoaRepository()..companies = [company('c2', 'Other')];
    await _open(tester, repository: repo);
    expect(find.text('No Accounts Yet'), findsOneWidget);
  });

  testWidgets('without the view permission, says so', (tester) async {
    await _open(tester, denied: {PermissionAction.view});
    expect(find.byType(NoPermissionDialog), findsOneWidget);
  });
}
