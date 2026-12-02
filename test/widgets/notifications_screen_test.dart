import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_navigation.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/routes/navigation_history.dart';
import 'package:nexora/screens/notifications/notifications_screen.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';

import '../helpers/notification_fixtures.dart';
import '../helpers/workspace_fixtures.dart';

const _leaveLink =
    'https://hrm.example.com/leave-management/my-leave-requests/7?company=1';

/// Now, as the list sees it: what it calls "today" in these tests.
final _today = DateTime.now();

Future<WorkspaceHarness> open(
  WidgetTester tester,
  FakeNotificationRepository repository,
) async {
  usePhoneView(tester, size: const Size(420, 900));
  AppNavigation.history = NavigationHistory(maxEntries: 50)
    ..reset([const HistoryEntry(AppRoutes.dashboardsAnalytics)]);
  final harness = WorkspaceHarness(notificationRepository: repository);
  await tester.pumpWidget(
    harness.app(
      home: const NotificationsScreen(),
      routes: {
        AppRoutes.myLeaveRequestDetails: (context) => Scaffold(
          body: Text('Leave ${ModalRoute.of(context)?.settings.arguments}'),
        ),
      },
    ),
  );
  await tester.pumpAndSettle();
  return harness;
}

void main() {
  tearDown(() {
    AppNavigation.history = NavigationHistory(maxEntries: 50);
  });

  testWidgets('lists them by day, with the unread ones set apart', (
    tester,
  ) async {
    final repo = FakeNotificationRepository(
      items: [
        fakeNotification(1, title: 'Leave approved', createdAt: _today),
        fakeNotification(
          2,
          title: 'Payslip ready',
          read: true,
          createdAt: _today.subtract(const Duration(days: 1)),
        ),
        fakeNotification(
          3,
          title: 'Old news',
          read: true,
          createdAt: _today.subtract(const Duration(days: 40)),
        ),
      ],
    );
    await open(tester, repo);

    expect(find.text('Leave approved'), findsOneWidget);
    expect(find.text('TODAY'), findsOneWidget);
    expect(find.text('YESTERDAY'), findsOneWidget);
    expect(find.text('EARLIER'), findsOneWidget);
    // Only the unread one has the dot.
    expect(find.byKey(const ValueKey('unread-dot')), findsOneWidget);
    expect(find.text('Unread (1)'), findsOneWidget);
  });

  testWidgets('opening an unread one marks it read and goes to its page', (
    tester,
  ) async {
    final repo = FakeNotificationRepository(
      items: [fakeNotification(1, title: 'Leave approved', link: _leaveLink)],
    );
    await open(tester, repo);

    await tester.tap(find.text('Leave approved'));
    await tester.pumpAndSettle();

    expect(repo.calls, contains('read:1'));
    expect(find.text('Leave 7'), findsOneWidget);

    AppRoutes.navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('unread-dot')), findsNothing);
    expect(find.text('Unread'), findsOneWidget);
  });

  testWidgets('one that leads nowhere is only marked read', (tester) async {
    final repo = FakeNotificationRepository(
      items: [fakeNotification(1, title: 'Welcome')],
    );
    await open(tester, repo);

    await tester.tap(find.text('Welcome'));
    await tester.pumpAndSettle();

    expect(repo.calls, contains('read:1'));
    expect(find.text('Welcome'), findsOneWidget);
  });

  testWidgets(
    'the Unread tab holds the unread, and loses one when it is read',
    (tester) async {
      final repo = FakeNotificationRepository(
        items: [
          fakeNotification(1, title: 'Fresh'),
          fakeNotification(2, title: 'Seen', read: true),
        ],
      );
      await open(tester, repo);

      await tester.tap(find.textContaining('Unread'));
      await tester.pumpAndSettle();
      expect(find.text('Fresh'), findsOneWidget);
      expect(find.text('Seen'), findsNothing);

      await tester.tap(find.text('Fresh'));
      await tester.pumpAndSettle();
      expect(find.text('All caught up!'), findsOneWidget);
    },
  );

  testWidgets('Mark all as read reads everything', (tester) async {
    final repo = FakeNotificationRepository(
      items: [fakeNotification(1), fakeNotification(2)],
    );
    final harness = await open(tester, repo);
    expect(harness.notifications.unreadCount, 2);

    await tester.tap(find.byTooltip('Mark all as read'));
    await tester.pumpAndSettle();

    expect(repo.calls, contains('read:all'));
    expect(harness.notifications.unreadCount, 0);
    expect(find.byKey(const ValueKey('unread-dot')), findsNothing);
    // Nothing left to read: the action is off.
    final button = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.done_all_rounded),
    );
    expect(button.onPressed, isNull);
  });

  group('the date filters', () {
    final old = _today.subtract(const Duration(days: 40));

    FakeNotificationRepository server() => FakeNotificationRepository(
      items: [
        fakeNotification(1, title: 'Fresh', createdAt: _today),
        fakeNotification(2, title: 'Old news', read: true, createdAt: old),
      ],
    );

    Future<void> openDrawer(WidgetTester tester) async {
      await tester.tap(find.byTooltip('Filters'));
      await tester.pumpAndSettle();
    }

    /// Opens the Start Date picker and takes the day it offers: today.
    Future<void> pickStartToday(WidgetTester tester) async {
      await tester.tap(find.byType(CustomTextFormField).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
    }

    bool badged(WidgetTester tester) => tester
        .widget<Badge>(
          find.descendant(
            of: find.byTooltip('Filters'),
            matching: find.byType(Badge),
          ),
        )
        .isLabelVisible;

    testWidgets('open from the app bar, with both dates to choose', (
      tester,
    ) async {
      await open(tester, server());
      expect(badged(tester), isFalse);

      await openDrawer(tester);

      expect(find.byType(CustomTextFormField), findsNWidgets(2));
      expect(find.text('Reset Filters'), findsOneWidget);
    });

    testWidgets('a day chosen narrows the list and shows on the badge', (
      tester,
    ) async {
      final repo = server();
      final harness = await open(tester, repo);
      expect(find.text('Old news'), findsOneWidget);

      await openDrawer(tester);
      await pickStartToday(tester);

      expect(harness.notifications.range.start, isNotNull);
      expect(repo.calls.last, startsWith('fetch:1:all:'));
      expect(badged(tester), isTrue);
      expect(find.text('Fresh'), findsOneWidget);
      expect(find.text('Old news'), findsNothing);
    });

    testWidgets('nothing in the days says so, and Reset brings it all back', (
      tester,
    ) async {
      final repo = FakeNotificationRepository(
        items: [fakeNotification(1, title: 'Old news', createdAt: old)],
      );
      await open(tester, repo);

      await openDrawer(tester);
      await pickStartToday(tester);
      expect(find.text('Nothing in these dates'), findsOneWidget);

      await tester.tap(find.text('Reset Filters'));
      await tester.pumpAndSettle();
      expect(find.text('Old news'), findsOneWidget);
      expect(badged(tester), isFalse);
    });
  });

  testWidgets('says so when there is nothing yet', (tester) async {
    await open(tester, FakeNotificationRepository());
    expect(find.text('No notifications yet'), findsOneWidget);
  });

  testWidgets('a failure can be retried', (tester) async {
    final repo = FakeNotificationRepository(items: [fakeNotification(1)])
      ..failing = true;
    await open(tester, repo);
    expect(find.text('Server is down'), findsOneWidget);

    repo.failing = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Notification 1'), findsOneWidget);
  });

  testWidgets('the next page is read as the end comes near', (tester) async {
    final repo = FakeNotificationRepository(
      items: [for (var i = 1; i <= 12; i++) fakeNotification(i, read: true)],
      perPage: 5,
    );
    await open(tester, repo);
    expect(repo.calls.where((c) => c == 'fetch:2:all'), isEmpty);

    await tester.dragUntilVisible(
      find.text('Notification 5'),
      find.byType(ListView),
      const Offset(0, -200),
    );
    await tester.fling(find.byType(ListView), const Offset(0, -1500), 3000);
    await tester.pumpAndSettle();

    expect(repo.calls, contains('fetch:2:all'));
    expect(find.text('Notification 6'), findsOneWidget);
  });
}
