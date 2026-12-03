import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/notifications/notification_models.dart';
import 'package:nexora/providers/notificationProviders/notifications_provider.dart';
import 'package:nexora/services/push/push_payload.dart';
import 'package:nexora/utils/common_primitives.dart';

import '../helpers/notification_fixtures.dart';

NotificationsProvider provider(
  FakeNotificationRepository repository, {
  Stream<PushPayload>? pushes,
  Stream<Map<String, dynamic>>? live,
}) => NotificationsProvider(repository: repository, pushes: pushes, live: live);

/// What the server's `new_notification` message carries for [item].
Map<String, dynamic> arrival(AppNotification item) => {
  'type': 'new_notification',
  'notification': {
    'id': item.id,
    'read': item.read,
    'notification': {
      'id': item.notificationId,
      'notification_type': 'info',
      'title': item.title,
      'description': item.description,
      'created_at': item.createdAt?.toUtc().toIso8601String(),
    },
  },
};

List<int> ids(NotificationsProvider p, NotificationFilter filter) => [
  for (final item in p.feed(filter).items) item.id,
];

void main() {
  group('reading', () {
    test(
      'the first page, then the next ones as the reader gets there',
      () async {
        final repo = FakeNotificationRepository(
          items: [for (var i = 1; i <= 5; i++) fakeNotification(i)],
          perPage: 2,
        );
        final p = provider(repo);

        await p.load(NotificationFilter.all);
        expect(ids(p, NotificationFilter.all), [1, 2]);
        expect(p.feed(NotificationFilter.all).hasMore, isTrue);

        await p.loadMore(NotificationFilter.all);
        await p.loadMore(NotificationFilter.all);
        expect(ids(p, NotificationFilter.all), [1, 2, 3, 4, 5]);
        expect(p.feed(NotificationFilter.all).hasMore, isFalse);

        // Nothing left: no further read.
        await p.loadMore(NotificationFilter.all);
        expect(repo.calls.where((c) => c.startsWith('fetch')).length, 3);
      },
    );

    test(
      'a notification that arrived meanwhile does not repeat a row',
      () async {
        final repo = FakeNotificationRepository(
          items: [for (var i = 2; i <= 5; i++) fakeNotification(i)],
          perPage: 2,
        );
        final p = provider(repo);
        await p.load(NotificationFilter.all);
        // One newer message pushes row 3 onto the second page as well.
        repo.items = [fakeNotification(1), ...repo.items];
        await p.loadMore(NotificationFilter.all);
        expect(ids(p, NotificationFilter.all), [2, 3, 4]);
      },
    );

    test('an empty list is empty, not loaded', () async {
      final p = provider(FakeNotificationRepository());
      await p.load(NotificationFilter.all);
      expect(p.feed(NotificationFilter.all).status, DataUiStatus.empty);
    });

    test(
      'a failure says why, and a silent refresh keeps what was shown',
      () async {
        final repo = FakeNotificationRepository(items: [fakeNotification(1)]);
        final p = provider(repo);
        await p.load(NotificationFilter.all);

        repo.failing = true;
        await p.load(NotificationFilter.all, silent: true);
        expect(p.feed(NotificationFilter.all).status, DataUiStatus.loaded);
        expect(ids(p, NotificationFilter.all), [1]);

        await p.load(NotificationFilter.all);
        expect(p.feed(NotificationFilter.all).status, DataUiStatus.error);
        expect(p.feed(NotificationFilter.all).error, 'Server is down');
      },
    );

    test('the unread list sets the bell', () async {
      final repo = FakeNotificationRepository(
        items: [
          fakeNotification(1),
          fakeNotification(2, read: true),
          fakeNotification(3),
        ],
      );
      final p = provider(repo);
      await p.load(NotificationFilter.unread);
      expect(p.unreadCount, 2);
      expect(ids(p, NotificationFilter.unread), [1, 3]);
    });

    test(
      'an answer to an older request does not replace a newer one',
      () async {
        final repo = FakeNotificationRepository(items: [fakeNotification(1)]);
        final p = provider(repo);

        repo.gate = Completer<void>();
        final stale = p.load(NotificationFilter.all);
        // The list changes and is read again before the first answer lands.
        repo.items = [fakeNotification(1), fakeNotification(2)];
        final gate = repo.gate!;
        repo.gate = null;
        await p.load(NotificationFilter.all);
        expect(ids(p, NotificationFilter.all), [1, 2]);

        gate.complete();
        await stale;
        expect(ids(p, NotificationFilter.all), [1, 2]);
      },
    );
  });

  group('reading one', () {
    test('marks it read in both lists and lowers the count at once', () async {
      final repo = FakeNotificationRepository(
        items: [fakeNotification(1), fakeNotification(2)],
      );
      final p = provider(repo);
      await p.load(NotificationFilter.all);
      await p.load(NotificationFilter.unread);
      expect(p.unreadCount, 2);

      final done = p.markRead(p.feed(NotificationFilter.all).items.first);
      expect(p.unreadCount, 1);
      expect(p.feed(NotificationFilter.all).items.first.read, isTrue);
      expect(ids(p, NotificationFilter.unread), [2]);

      expect(await done, isTrue);
      expect(repo.calls, contains('read:1'));
    });

    test('puts it back when the server refuses', () async {
      final repo = FakeNotificationRepository(items: [fakeNotification(1)])
        ..failMarking = true;
      final p = provider(repo);
      await p.load(NotificationFilter.all);
      await p.load(NotificationFilter.unread);

      expect(
        await p.markRead(p.feed(NotificationFilter.all).items.first),
        isFalse,
      );
      expect(p.unreadCount, 1);
      expect(p.feed(NotificationFilter.all).items.first.read, isFalse);
      expect(ids(p, NotificationFilter.unread), [1]);
    });

    test(
      'a message that is on no loaded page still lowers the server\'s count',
      () async {
        final repo = FakeNotificationRepository(
          items: [fakeNotification(1), fakeNotification(2)],
        );
        final p = provider(repo);
        await p.loadUnreadCount();
        expect(p.unreadCount, 2);

        expect(await p.markReadIds([2]), isTrue);
        await pumpEventQueue();
        expect(p.unreadCount, 1);
      },
    );

    test(
      'a list the server answered before the mark landed still shows it read',
      () async {
        final repo = FakeNotificationRepository(
          items: [fakeNotification(1), fakeNotification(2)],
        );
        final p = provider(repo);
        // A tap on a tray notification marks it read...
        expect(await p.markReadIds([1]), isTrue);
        // ...while the refresh that coming back to the front started is
        // answered as the server stood before the mark.
        repo.items = [fakeNotification(1), fakeNotification(2)];
        await p.load(NotificationFilter.all);
        await p.load(NotificationFilter.unread);

        expect(p.feed(NotificationFilter.all).items.first.read, isTrue);
        expect(ids(p, NotificationFilter.unread), [2]);
        expect(p.unreadCount, 1);
      },
    );

    test('a mark the server refused is not kept', () async {
      final repo = FakeNotificationRepository(items: [fakeNotification(1)])
        ..failMarking = true;
      final p = provider(repo);
      expect(await p.markReadIds([1]), isFalse);

      await p.load(NotificationFilter.unread);
      expect(ids(p, NotificationFilter.unread), [1]);
    });

    test('emptying the unread list leaves it empty, not loaded', () async {
      final repo = FakeNotificationRepository(items: [fakeNotification(1)]);
      final p = provider(repo);
      await p.load(NotificationFilter.unread);
      await p.markReadIds([1]);
      expect(p.feed(NotificationFilter.unread).status, DataUiStatus.empty);
    });
  });

  group('reading all', () {
    test(
      'clears the count and the unread list, and the server is asked',
      () async {
        final repo = FakeNotificationRepository(
          items: [fakeNotification(1), fakeNotification(2, read: true)],
        );
        final p = provider(repo);
        await p.load(NotificationFilter.all);
        await p.load(NotificationFilter.unread);

        expect(await p.markAllRead(), isTrue);
        expect(p.unreadCount, 0);
        expect(p.feed(NotificationFilter.unread).items, isEmpty);
        expect(
          p.feed(NotificationFilter.all).items.every((n) => n.read),
          isTrue,
        );
        expect(repo.calls, contains('read:all'));
      },
    );

    test('is undone when the server refuses', () async {
      final repo = FakeNotificationRepository(items: [fakeNotification(1)])
        ..failMarking = true;
      final p = provider(repo);
      await p.load(NotificationFilter.all);
      await p.load(NotificationFilter.unread);

      expect(await p.markAllRead(), isFalse);
      expect(p.unreadCount, 1);
      expect(ids(p, NotificationFilter.unread), [1]);
    });
  });

  group('a push that arrives', () {
    test('moves the count and refreshes the lists that are loaded', () async {
      final repo = FakeNotificationRepository(items: [fakeNotification(1)]);
      final pushes = StreamController<PushPayload>.broadcast();
      final p = provider(repo, pushes: pushes.stream);
      await p.load(NotificationFilter.all);
      expect(p.unreadCount, 0); // the all list does not set the count

      repo.items = [fakeNotification(2), ...repo.items];
      pushes.add(const PushPayload(title: 'New'));
      await pumpEventQueue();

      expect(p.unreadCount, 2);
      expect(ids(p, NotificationFilter.all), [2, 1]);
      // The unread list was never opened, so it was not read.
      expect(repo.calls.where((c) => c == 'fetch:1:unread'), isEmpty);
      await pushes.close();
    });

    test('is ignored once the provider is gone', () async {
      final repo = FakeNotificationRepository(items: [fakeNotification(1)]);
      final pushes = StreamController<PushPayload>.broadcast();
      final p = provider(repo, pushes: pushes.stream);
      p.dispose();
      pushes.add(const PushPayload(title: 'New'));
      await pumpEventQueue();
      expect(repo.calls, isEmpty);
      await pushes.close();
    });
  });

  group('a date range', () {
    final dec1 = fakeNotification(1, createdAt: DateTime(2026, 12, 1, 10));
    final dec5 = fakeNotification(2, createdAt: DateTime(2026, 12, 5, 10));
    final dec9 = fakeNotification(3, createdAt: DateTime(2026, 12, 9, 23, 59));

    test('narrows what is read, both ends included', () async {
      final repo = FakeNotificationRepository(items: [dec9, dec5, dec1]);
      final p = provider(repo);
      await p.load(NotificationFilter.all);
      expect(ids(p, NotificationFilter.all), [3, 2, 1]);

      p.setRange(
        NotificationRange(
          start: DateTime(2026, 12, 5),
          end: DateTime(2026, 12, 9),
        ),
      );
      // What was read for the old range is gone until it is read again.
      expect(p.feed(NotificationFilter.all).items, isEmpty);
      await p.load(NotificationFilter.all);

      expect(ids(p, NotificationFilter.all), [3, 2]);
      expect(repo.calls.last, 'fetch:1:all:2026-12-05..2026-12-09');
      expect(p.range.count, 2);
    });

    test('is passed on to the next pages', () async {
      final repo = FakeNotificationRepository(
        items: [dec9, dec5, dec1],
        perPage: 1,
      );
      final p = provider(repo)
        ..setRange(NotificationRange(start: DateTime(2026, 12, 5)));
      await p.load(NotificationFilter.all);
      await p.loadMore(NotificationFilter.all);

      expect(ids(p, NotificationFilter.all), [3, 2]);
      expect(repo.calls, [
        'fetch:1:all:2026-12-05..',
        'fetch:2:all:2026-12-05..',
      ]);
    });

    test('leaves the bell alone: it counts everything unread', () async {
      final repo = FakeNotificationRepository(items: [dec9, dec5, dec1]);
      final p = provider(repo);
      await p.loadUnreadCount();
      expect(p.unreadCount, 3);

      p.setRange(NotificationRange(start: DateTime(2026, 12, 9)));
      await p.load(NotificationFilter.unread);

      expect(ids(p, NotificationFilter.unread), [3]);
      expect(p.unreadCount, 3);
    });

    test('an answer for the previous range is dropped', () async {
      final repo = FakeNotificationRepository(items: [dec9, dec1]);
      final p = provider(repo);
      repo.gate = Completer<void>();
      final stale = p.load(NotificationFilter.all);
      final gate = repo.gate!;
      repo.gate = null;

      p.setRange(NotificationRange(end: DateTime(2026, 12, 1)));
      await p.load(NotificationFilter.all);
      expect(ids(p, NotificationFilter.all), [1]);

      gate.complete();
      await stale;
      expect(ids(p, NotificationFilter.all), [1]);
    });

    test(
      'a failure of the filtered read says why and can be retried',
      () async {
        final repo = FakeNotificationRepository(items: [dec9])..failing = true;
        final p = provider(repo)
          ..setRange(NotificationRange(start: DateTime(2026, 12, 9)));
        await p.load(NotificationFilter.all);
        expect(p.feed(NotificationFilter.all).status, DataUiStatus.error);

        repo.failing = false;
        await p.load(NotificationFilter.all);
        expect(ids(p, NotificationFilter.all), [3]);
      },
    );

    test('clearing it reads everything again', () async {
      final repo = FakeNotificationRepository(items: [dec9, dec1]);
      final p = provider(repo)
        ..setRange(NotificationRange(start: DateTime(2026, 12, 9)));
      await p.load(NotificationFilter.all);
      expect(ids(p, NotificationFilter.all), [3]);

      p.setRange(NotificationRange());
      await p.load(NotificationFilter.all);
      expect(ids(p, NotificationFilter.all), [3, 1]);
      expect(p.range.isEmpty, isTrue);
    });
  });

  group('what the live socket sends', () {
    late StreamController<Map<String, dynamic>> live;

    setUp(() => live = StreamController<Map<String, dynamic>>.broadcast());
    tearDown(() => live.close());

    test('a new notification goes on top and moves the bell at once', () async {
      final repo = FakeNotificationRepository(items: [fakeNotification(1)]);
      final p = provider(repo, live: live.stream);
      await p.load(NotificationFilter.all);
      await p.load(NotificationFilter.unread);
      expect(p.unreadCount, 1);

      // The server has it already when it tells the socket.
      repo.items = [fakeNotification(2), ...repo.items];
      live.add(arrival(fakeNotification(2)));
      await Future<void>.delayed(Duration.zero);

      expect(ids(p, NotificationFilter.all), [2, 1]);
      expect(ids(p, NotificationFilter.unread), [2, 1]);
      expect(p.unreadCount, 2);
      // The server's own count follows and agrees.
      await pumpEventQueue();
      expect(p.unreadCount, 2);
    });

    test('one that is already listed is not added or counted twice', () async {
      final repo = FakeNotificationRepository(
        items: [fakeNotification(2), fakeNotification(1)],
      );
      final p = provider(repo, live: live.stream);
      await p.load(NotificationFilter.all);
      await p.loadUnreadCount();
      expect(p.unreadCount, 2);

      live.add(arrival(fakeNotification(2)));
      await pumpEventQueue();

      expect(ids(p, NotificationFilter.all), [2, 1]);
      expect(p.unreadCount, 2);
    });

    test('a list that was never opened is left for its own read', () async {
      final repo = FakeNotificationRepository();
      final p = provider(repo, live: live.stream);

      live.add(arrival(fakeNotification(1)));
      await pumpEventQueue();

      expect(p.feed(NotificationFilter.all).status, DataUiStatus.initial);
      expect(p.feed(NotificationFilter.unread).items, isEmpty);
    });

    test('one outside the chosen days only counts', () async {
      final inside = fakeNotification(1, createdAt: DateTime(2026, 12, 5, 10));
      final repo = FakeNotificationRepository(items: [inside]);
      final p = provider(repo, live: live.stream)
        ..setRange(
          NotificationRange(
            start: DateTime(2026, 12, 5),
            end: DateTime(2026, 12, 5),
          ),
        );
      await p.load(NotificationFilter.all);

      live.add(arrival(fakeNotification(2, createdAt: DateTime(2026, 12, 9))));
      await Future<void>.delayed(Duration.zero);

      expect(ids(p, NotificationFilter.all), [1]);
      expect(p.unreadCount, 1);
    });

    test(
      'a read one is not counted and stays out of the unread list',
      () async {
        final repo = FakeNotificationRepository();
        final p = provider(repo, live: live.stream);
        await p.load(NotificationFilter.all);
        await p.load(NotificationFilter.unread);

        live.add(arrival(fakeNotification(1, read: true)));
        await Future<void>.delayed(Duration.zero);

        expect(ids(p, NotificationFilter.all), [1]);
        expect(p.feed(NotificationFilter.unread).items, isEmpty);
        expect(p.unreadCount, 0);
      },
    );

    test('a connect gives the count and catches up the open lists', () async {
      final repo = FakeNotificationRepository(items: [fakeNotification(1)]);
      final p = provider(repo, live: live.stream);
      await p.load(NotificationFilter.all);

      // Sent while the socket was down.
      repo.items = [fakeNotification(2), ...repo.items];
      live.add({
        'type': 'initial',
        'notifications': {'unread_count': 2, 'results': <Object>[]},
      });
      await pumpEventQueue();

      expect(p.unreadCount, 2);
      expect(ids(p, NotificationFilter.all), [2, 1]);
    });

    test('other messages and a gone provider are ignored', () async {
      final repo = FakeNotificationRepository();
      final p = provider(repo, live: live.stream);

      live.add({'type': 'something_new'});
      live.add({'type': 'new_notification', 'notification': 'odd'});
      await pumpEventQueue();
      expect(p.unreadCount, 0);

      p.dispose();
      live.add(arrival(fakeNotification(1)));
      await pumpEventQueue();
      expect(repo.calls, isEmpty);
    });
  });

  group('the model', () {
    test('a range keeps dates only, and says what it contains', () {
      final range = NotificationRange(
        start: DateTime(2026, 12, 5, 18, 30),
        end: DateTime(2026, 12, 7, 6),
      );
      expect(range.start, DateTime(2026, 12, 5));
      expect(range.contains(DateTime(2026, 12, 5, 0, 1)), isTrue);
      expect(range.contains(DateTime(2026, 12, 7, 23, 59)), isTrue);
      expect(range.contains(DateTime(2026, 12, 4, 23, 59)), isFalse);
      expect(range.contains(DateTime(2026, 12, 8)), isFalse);
      expect(range.contains(null), isFalse);
      expect(NotificationRange().contains(null), isTrue);
      expect(NotificationRange.apiDate(DateTime(2026, 1, 9)), '2026-01-09');
      expect(range.copyWith(clearEnd: true).count, 1);
    });

    test('reads the server\'s row, and an unknown type as info', () {
      final item = AppNotification.fromJson({
        'id': 4,
        'read': false,
        'time_ago': '2 hours, 5 minutes',
        'notification': {
          'id': 'abc',
          'notification_type': 'something-new',
          'title': 'Leave approved',
          'description': 'Your leave is approved.',
          'link':
              'https://hrm.example.com/leave-management/my-leave-requests/7',
          'company_name': 'TCL',
          'created_at': '2026-12-15T09:00:00Z',
        },
      });
      expect(item.id, 4);
      expect(item.notificationId, 'abc');
      expect(item.kind, NotificationKind.info);
      expect(item.hasLink, isTrue);
      expect(item.companyName, 'TCL');
      expect(item.createdAt, isNotNull);
    });

    test('a blank link is no link', () {
      final item = AppNotification.fromJson({
        'id': 1,
        'notification': {'id': 'x', 'link': '', 'title': 't'},
      });
      expect(item.hasLink, isFalse);
      expect(item.createdAt, isNull);
    });

    test('a page knows whether another follows', () {
      final page = NotificationPage.fromJson({
        'count': 45,
        'current_page': 2,
        'total_pages': 3,
        'results': [
          {
            'id': 1,
            'notification': {'id': 'a', 'title': 't'},
          },
        ],
      });
      expect(page.items, hasLength(1));
      expect(page.hasMore, isTrue);
    });
  });
}
