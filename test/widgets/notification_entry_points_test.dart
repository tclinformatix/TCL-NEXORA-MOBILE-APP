import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_navigation.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/routes/navigation_history.dart';

import '../helpers/notification_fixtures.dart';
import '../helpers/workspace_fixtures.dart';

Future<WorkspaceHarness> open(
  WidgetTester tester, {
  FakeNotificationRepository? notifications,
}) async {
  usePhoneView(tester, size: const Size(420, 900));
  AppNavigation.history = NavigationHistory(maxEntries: 50)
    ..reset([const HistoryEntry(AppRoutes.dashboardsAnalytics)]);
  final harness = WorkspaceHarness(notificationRepository: notifications);
  await tester.pumpWidget(harness.app());
  await tester.pumpAndSettle();
  return harness;
}

Future<void> openDrawer(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Open navigation menu'));
  await tester.pumpAndSettle();
}

void main() {
  tearDown(() {
    AppNavigation.history = NavigationHistory(maxEntries: 50);
  });

  group('the workspace bar', () {
    testWidgets('has the bell beside the approvals, counting what is unread', (
      tester,
    ) async {
      final repo = FakeNotificationRepository(
        items: [for (var i = 1; i <= 3; i++) fakeNotification(i)],
      );
      final harness = await open(tester, notifications: repo);
      expect(find.byTooltip('Notifications'), findsOneWidget);

      await harness.notifications.loadUnreadCount();
      await tester.pump();

      final bell = find.byTooltip('Notifications, 3 unread');
      final approvals = find.byTooltip('Approvals waiting on you');
      expect(bell, findsOneWidget);
      expect(
        find.descendant(of: bell, matching: find.text('3')),
        findsOneWidget,
      );
      // Side by side on the bar, the bell first.
      expect(
        tester.getCenter(bell).dx,
        lessThan(tester.getCenter(approvals).dx),
      );
      expect(tester.getCenter(bell).dy, tester.getCenter(approvals).dy);
    });

    testWidgets('the bell opens the notifications screen', (tester) async {
      await open(tester);
      await tester.tap(find.byTooltip('Notifications'));
      await tester.pumpAndSettle();

      expect(AppNavigation.history.current?.route, AppRoutes.notifications);
      expect(find.byTooltip('Mark all as read'), findsOneWidget);
    });
  });

  group('the drawer', () {
    testWidgets('has theme, settings and notifications in that order', (
      tester,
    ) async {
      await open(tester);
      await openDrawer(tester);

      final theme = find.byTooltip('Switch to dark theme');
      final settings = find.byTooltip('Settings');
      final notifications = find.byTooltip('Notifications');
      expect(theme, findsOneWidget);
      expect(settings, findsOneWidget);
      // The drawer's, and the bar's behind it.
      expect(notifications, findsNWidgets(2));

      final themeX = tester.getCenter(theme).dx;
      final settingsX = tester.getCenter(settings).dx;
      final notificationsX = tester.getCenter(notifications.last).dx;
      expect(themeX, lessThan(settingsX));
      expect(settingsX, lessThan(notificationsX));
      // All on one row.
      expect(tester.getCenter(theme).dy, tester.getCenter(settings).dy);
    });

    testWidgets('the theme button switches the theme and says what is next', (
      tester,
    ) async {
      final harness = await open(tester);
      await openDrawer(tester);

      await tester.tap(find.byTooltip('Switch to dark theme'));
      await tester.pumpAndSettle();
      expect(harness.deviceTheme.dark, isTrue);
      // The drawer stays open, showing the way back.
      expect(find.byTooltip('Switch to light theme'), findsOneWidget);

      await tester.tap(find.byTooltip('Switch to light theme'));
      await tester.pumpAndSettle();
      expect(harness.deviceTheme.dark, isFalse);
    });

    testWidgets('the bell opens the notifications and shows what is unread', (
      tester,
    ) async {
      final repo = FakeNotificationRepository(
        items: [fakeNotification(1), fakeNotification(2)],
      );
      final harness = await open(tester, notifications: repo);
      await harness.notifications.loadUnreadCount();
      await openDrawer(tester);

      final bell = find.byTooltip('Notifications, 2 unread');
      // One on the bar behind the drawer, one in it.
      expect(bell, findsNWidgets(2));
      await tester.tap(bell.last);
      await tester.pumpAndSettle();

      expect(AppNavigation.history.current?.route, AppRoutes.notifications);
      expect(find.text('Notification 1'), findsOneWidget);
    });
  });
}
