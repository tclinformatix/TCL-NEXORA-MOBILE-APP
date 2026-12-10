import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/permission_models.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/providers/requisitionManagementProviders/approved_requisition_list_provider.dart';
import 'package:nexora/providers/requisitionManagementProviders/daily_site_requisition_provider.dart';
import 'package:nexora/providers/requisitionManagementProviders/requisition_list_provider.dart';
import 'package:nexora/providers/requisitionManagementProviders/requisition_summarizer_provider.dart';
import 'package:nexora/repositories/requisitionManagementRepositories/requisition_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/services/download_manager.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import 'my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;
import 'requisition_fixtures.dart';

/// Denies by action (`'create'`) or by one feature's action
/// (`'daily-site-requisitions:create'`).
class RequisitionPermissions extends FakePermissionsProvider {
  RequisitionPermissions(Set<String> denied) : super(denied: denied);

  @override
  Future<List<PermissionResult>> bulkCheckPermissions({
    required List<PermissionCheckRequest> requests,
    required String userId,
    String? companyId,
    bool forceRefresh = false,
  }) async => [
    for (final r in requests)
      PermissionResult(
        feature: r.feature,
        action: r.action,
        allowed:
            !denied.contains(r.action) &&
            !denied.contains('${r.feature}:${r.action}'),
        details: PermissionResultDetails(source: 'test'),
      ),
  ];
}

/// Pumps [home] on a phone-wide, very tall screen with the requisition
/// providers over [api]. Pushed named routes show their name and argument.
Future<void> openRequisitionPage(
  WidgetTester tester,
  FakeRequisitionApi api,
  Widget home, {
  Set<String> denied = const {},
  FakeDownloadManager? downloads,
}) async {
  tester.view.physicalSize = const Size(420, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final repository = RequisitionRepository(apiService: api);
  final downloader = downloads ?? FakeDownloadManager();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
        ChangeNotifierProvider<PermissionsProvider>.value(
          value: RequisitionPermissions(denied),
        ),
        Provider<ApiService>.value(value: api),
        Provider<RequisitionRepository>.value(value: repository),
        Provider<DownloadManager>.value(value: downloader),
        ChangeNotifierProvider(
          create: (_) => DailySiteRequisitionProvider(
            repository: repository,
            downloadManager: downloader,
            now: () => DateTime(2026, 12, 10, 9),
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => RequisitionSummarizerProvider(
            repository: repository,
            downloadManager: downloader,
            now: () => DateTime(2026, 12, 10, 9),
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => RequisitionListProvider(repository: repository),
        ),
        ChangeNotifierProvider(
          create: (_) =>
              ApprovedRequisitionListProvider(repository: repository),
        ),
      ],
      child: ToastificationWrapper(
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          navigatorKey: AppRoutes.navigatorKey,
          home: home,
          onGenerateRoute: (settings) => MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => Scaffold(
              body: Text('opened ${settings.name} ${settings.arguments}'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Lets a toast show and leave, so no timer outlives the test.
Future<void> settleToasts(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 2));
  await tester.pumpAndSettle();
}

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Opens the expandable button if it is shut, then picks [tooltip] from it.
Future<void> tapFabAction(WidgetTester tester, String tooltip) async {
  // The expandable button stays open after an action is picked from it.
  if (find.byTooltip('Collapse Actions').evaluate().isEmpty &&
      find.byTooltip('Open Actions').evaluate().isNotEmpty) {
    await tap(tester, find.byTooltip('Open Actions'));
  }
  await tap(tester, find.byTooltip(tooltip));
}

/// Switches to a tab of the details page.
Future<void> openTab(WidgetTester tester, String title) async {
  final tab = find.descendant(
    of: find.byType(TabBar),
    matching: find.text(title),
  );
  await tester.ensureVisible(tab);
  await tester.pumpAndSettle();
  await tap(tester, tab);
}
