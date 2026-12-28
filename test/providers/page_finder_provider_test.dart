import 'dart:async';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/pageFinder/page_finder_models.dart';
import 'package:nexora/providers/pageFinderProviders/page_finder_provider.dart';
import 'package:nexora/routes/app_navigation.dart';
import 'package:nexora/services/page_visit_store.dart';

class _MemoryStore implements PageVisitStore {
  final Map<String, Map<String, PageVisit>> saved = {};

  /// When set, reads wait for it.
  Completer<void>? gate;

  @override
  Future<Map<String, PageVisit>> read(String userId) async {
    await gate?.future;
    return Map.of(saved[userId] ?? {});
  }

  @override
  Future<void> write(String userId, Map<String, PageVisit> visits) async {
    saved[userId] = Map.of(visits);
  }

  @override
  Future<void> clear(String userId) async => saved.remove(userId);
}

void main() {
  late _MemoryStore store;
  late String? user;
  late DateTime now;

  PageFinderProvider provider() => PageFinderProvider(
    store: store,
    userId: () => user,
    clock: () => now,
    observeNavigation: false,
  );

  setUp(() {
    store = _MemoryStore();
    user = 'u-1';
    now = DateTime(2026, 12, 6, 12);
  });

  tearDown(() => AppNavigation.destinationObserver = null);

  Future<void> open(
    PageFinderProvider p,
    String route, {
    Duration after = Duration.zero,
  }) {
    now = now.add(after);
    return p.record(route);
  }

  group('recent', () {
    test('lists the pages most recently opened first, each once', () async {
      final p = provider();
      await open(p, '/a');
      await open(p, '/b', after: const Duration(minutes: 1));
      await open(p, '/c', after: const Duration(minutes: 1));
      await open(p, '/a', after: const Duration(minutes: 1));

      expect(p.recentRoutes(), ['/a', '/c', '/b']);
    });

    test('stops at the limit', () async {
      final p = provider();
      for (var i = 0; i < 12; i++) {
        await open(p, '/p$i', after: const Duration(minutes: 1));
      }

      expect(p.recentRoutes(), hasLength(PageFinderLimits.recent));
      expect(p.recentRoutes().first, '/p11');
    });
  });

  group('frequent', () {
    test('needs two visits: a page opened once is not frequent', () async {
      final p = provider();
      await open(p, '/once');
      await open(p, '/twice');
      await open(p, '/twice');

      expect(p.frequentRoutes(), ['/twice']);
    });

    test('ranks by visits weighted by recency', () async {
      final p = provider();
      // Ten visits, but long ago.
      for (var i = 0; i < 10; i++) {
        await open(p, '/old');
      }
      now = now.add(const Duration(days: 90));
      await open(p, '/new');
      await open(p, '/new');
      await open(p, '/new');

      expect(p.frequentRoutes(), ['/new', '/old']);
    });
  });

  group('remembering', () {
    test('a later session starts from what was saved', () async {
      final first = provider();
      await open(first, '/a');
      await open(first, '/a');

      final second = provider();
      await second.ensureLoaded();

      expect(second.recentRoutes(), ['/a']);
      expect(second.frequentRoutes(), ['/a']);
    });

    test(
      'a page opened while the history is still loading is not lost',
      () async {
        final seed = provider();
        await open(seed, '/a');
        await open(seed, '/a');

        store.gate = Completer<void>();
        final p = provider();
        final loading = p.ensureLoaded();
        final recording = p.record('/a');
        store.gate!.complete();
        await Future.wait([loading, recording]);

        expect(p.visits['/a']!.count, 3);
        expect(store.saved['u-1']!['/a']!.count, 3);
      },
    );

    test('each user has a history of their own', () async {
      final p = provider();
      await open(p, '/mine');

      user = 'u-2';
      await p.ensureLoaded();
      expect(p.recentRoutes(), isEmpty);
      await open(p, '/theirs');

      user = 'u-1';
      await p.ensureLoaded();
      expect(p.recentRoutes(), ['/mine']);
    });

    test('records nothing while nobody is signed in', () async {
      user = null;
      final p = provider();
      await open(p, '/a');

      expect(p.recentRoutes(), isEmpty);
      expect(store.saved, isEmpty);
    });

    test('keeps only the most recently opened pages', () async {
      final p = provider();
      for (var i = 0; i < PageFinderLimits.storedVisits + 20; i++) {
        await open(p, '/p$i', after: const Duration(minutes: 1));
      }

      expect(p.visits, hasLength(PageFinderLimits.storedVisits));
      expect(p.visits.containsKey('/p0'), isFalse);
      expect(
        p.visits.containsKey('/p${PageFinderLimits.storedVisits + 19}'),
        isTrue,
      );
    });

    test('clear forgets the history here and in storage', () async {
      final p = provider();
      await open(p, '/a');
      await p.clear();

      expect(p.hasHistory, isFalse);
      expect(store.saved, isEmpty);
    });

    test('tells its listeners when the history changes', () async {
      final p = provider();
      var told = 0;
      p.addListener(() => told++);

      await open(p, '/a');

      expect(told, greaterThan(0));
    });
  });

  group('following navigation', () {
    test('hears of every page switched to, until it is disposed', () async {
      final p = PageFinderProvider(
        store: store,
        userId: () => user,
        clock: () => now,
      );

      AppNavigation.destinationObserver!('/payroll/bank-advice');
      await Future<void>.delayed(Duration.zero);
      expect(p.recentRoutes(), ['/payroll/bank-advice']);

      p.dispose();
      expect(AppNavigation.destinationObserver, isNull);
    });

    test('a new provider is not unhooked by the disposal of the old one', () {
      final old = PageFinderProvider(store: store, userId: () => user);
      final next = PageFinderProvider(store: store, userId: () => user);

      old.dispose();

      expect(AppNavigation.destinationObserver, isNotNull);
      next.dispose();
      expect(AppNavigation.destinationObserver, isNull);
    });
  });

  group('SecurePageVisitStore', () {
    setUp(() => FlutterSecureStorage.setMockInitialValues({}));

    final visit = PageVisit(count: 2, lastVisited: DateTime(2026, 12, 1));

    test('gives back what was written, per user', () async {
      const secure = SecurePageVisitStore();
      await secure.write('u-1', {'/a': visit});

      final back = await secure.read('u-1');
      expect(back['/a']!.count, 2);
      expect(back['/a']!.lastVisited, visit.lastVisited);
      expect(await secure.read('u-2'), isEmpty);
    });

    test('starts over from a value it cannot read', () async {
      FlutterSecureStorage.setMockInitialValues({
        'page_finder_visits_u-1': '{not json',
      });

      expect(await const SecurePageVisitStore().read('u-1'), isEmpty);
    });

    test('skips the entries that are damaged and keeps the rest', () async {
      FlutterSecureStorage.setMockInitialValues({
        'page_finder_visits_u-1':
            '{"/a":{"count":2,"last":1000},"/b":{"count":"x"},"/c":7}',
      });

      final back = await const SecurePageVisitStore().read('u-1');
      expect(back.keys, ['/a']);
    });

    test('clear removes the history', () async {
      const secure = SecurePageVisitStore();
      await secure.write('u-1', {'/a': visit});
      await secure.clear('u-1');

      expect(await secure.read('u-1'), isEmpty);
    });
  });
}
