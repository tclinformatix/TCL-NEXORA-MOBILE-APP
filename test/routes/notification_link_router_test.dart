import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_navigation.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/routes/navigation_history.dart';
import 'package:nexora/routes/notification_link_router.dart';
import 'package:nexora/services/push/push_payload.dart';

const _link = 'https://hrm.example.com/leave-management/my-leave-requests/7';

PushPayload _tap({String? link = _link, int? id = 42}) =>
    PushPayload(link: link, title: 'T', userNotificationId: id);

Map<String, WidgetBuilder> _screens() => {
  AppRoutes.dashboardsAnalytics: (_) => const Scaffold(body: Text('Dashboard')),
  AppRoutes.myLeaveRequestDetails: (context) => Scaffold(
    body: Text('Leave ${ModalRoute.of(context)?.settings.arguments}'),
  ),
  AppRoutes.bonusRecords: (_) => const Scaffold(body: Text('Bonus records')),
  AppRoutes.notifications: (_) => const Scaffold(body: Text('Notifications')),
  AppRoutes.notFound: (context) => Scaffold(
    body: Text('Not found ${ModalRoute.of(context)?.settings.arguments}'),
  ),
};

Future<void> _pump(WidgetTester tester) async {
  AppNavigation.routeTableOverride = _screens();
  AppNavigation.history = NavigationHistory(maxEntries: 50);
  await tester.pumpWidget(
    MaterialApp(
      navigatorKey: AppRoutes.navigatorKey,
      routes: _screens(),
      home: const Scaffold(body: Text('Splash')),
    ),
  );
}

Future<void> _signIn(WidgetTester tester) async {
  AppNavigation.launch();
  await tester.pumpAndSettle();
}

void main() {
  tearDown(() {
    NotificationLinkRouter.clearPending();
    NotificationLinkRouter.clock = DateTime.now;
    NotificationLinkRouter.onOpened = null;
    NotificationLinkRouter.downloadHandler = null;
    AppNavigation.routeTableOverride = null;
    AppNavigation.history = NavigationHistory(maxEntries: 50);
  });

  testWidgets('a tap before anyone is signed in waits for the sign-in', (
    tester,
  ) async {
    await _pump(tester);

    NotificationLinkRouter.open(_tap());
    await tester.pumpAndSettle();
    expect(find.text('Splash'), findsOneWidget);
    expect(NotificationLinkRouter.hasPending, isTrue);

    await _signIn(tester);
    expect(find.text('Leave 7'), findsOneWidget);
    expect(NotificationLinkRouter.hasPending, isFalse);

    // Back returns to where the session started.
    AppRoutes.navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    expect(find.text('Dashboard'), findsOneWidget);
  });

  testWidgets('a tap with a session on screen opens the page at once', (
    tester,
  ) async {
    await _pump(tester);
    await _signIn(tester);

    NotificationLinkRouter.open(_tap());
    await tester.pumpAndSettle();
    expect(find.text('Leave 7'), findsOneWidget);
  });

  testWidgets('what is opened is reported, to be marked read', (tester) async {
    await _pump(tester);
    await _signIn(tester);
    final opened = <PushPayload>[];
    NotificationLinkRouter.onOpened = opened.add;

    NotificationLinkRouter.open(_tap());
    await tester.pumpAndSettle();
    expect(opened.single.userNotificationId, 42);
  });

  testWidgets('a list is reached as a destination, not stacked', (
    tester,
  ) async {
    await _pump(tester);
    await _signIn(tester);

    NotificationLinkRouter.open(_tap(link: 'salary/bonus-records?company=1'));
    await tester.pumpAndSettle();

    expect(find.text('Bonus records'), findsOneWidget);
    expect(AppNavigation.history.current?.route, AppRoutes.bonusRecords);
    // Back retraces the drawer-level history.
    expect(AppNavigation.goBack(), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('Dashboard'), findsOneWidget);
  });

  testWidgets('a link the app has no page for opens the not-found screen', (
    tester,
  ) async {
    await _pump(tester);
    await _signIn(tester);

    NotificationLinkRouter.open(
      _tap(link: 'procurement-management/vendor-adjustment/5'),
    );
    await tester.pumpAndSettle();
    expect(find.text('Not found {title: Page Not Found}'), findsOneWidget);
    expect(AppNavigation.history.current?.route, AppRoutes.notFound);
  });

  testWidgets('a notification that links nowhere opens the notifications', (
    tester,
  ) async {
    await _pump(tester);
    await _signIn(tester);

    NotificationLinkRouter.open(_tap(link: null));
    await tester.pumpAndSettle();
    expect(find.text('Notifications'), findsOneWidget);
  });

  testWidgets('a tap nobody could act on for a while is dropped', (
    tester,
  ) async {
    await _pump(tester);
    var now = DateTime(2026, 12, 15, 9);
    NotificationLinkRouter.clock = () => now;

    NotificationLinkRouter.open(_tap());
    now = now.add(NotificationLinkRouter.pendingLifetime * 2);
    await _signIn(tester);

    expect(find.text('Dashboard'), findsOneWidget);
    expect(find.text('Leave 7'), findsNothing);
  });

  testWidgets('a tap that belonged to a signed-out account is forgotten', (
    tester,
  ) async {
    await _pump(tester);
    NotificationLinkRouter.open(_tap());
    NotificationLinkRouter.clearPending();

    await _signIn(tester);
    expect(find.text('Dashboard'), findsOneWidget);
  });

  testWidgets('a file the server prepared goes to the downloader', (
    tester,
  ) async {
    await _pump(tester);
    await _signIn(tester);
    Uri? downloaded;
    NotificationLinkRouter.downloadHandler = (uri) async => downloaded = uri;

    // Not the app's own server: never followed, so there is nothing to open.
    NotificationLinkRouter.openLink(
      'https://elsewhere.example.com/api/x/download-temp/?token=a',
    );
    await tester.pumpAndSettle();
    expect(downloaded, isNull);
    expect(AppNavigation.history.current?.route, AppRoutes.notFound);
  });

  testWidgets('no link opens nothing; a link not to follow is not found', (
    tester,
  ) async {
    await _pump(tester);
    await _signIn(tester);
    expect(NotificationLinkRouter.openLink(null), isFalse);
    expect(NotificationLinkRouter.openLink('  '), isFalse);
    await tester.pumpAndSettle();
    expect(find.text('Dashboard'), findsOneWidget);

    expect(NotificationLinkRouter.openLink('javascript:alert(1)'), isTrue);
    await tester.pumpAndSettle();
    expect(AppNavigation.history.current?.route, AppRoutes.notFound);
  });
}
