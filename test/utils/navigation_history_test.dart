import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/routes/navigation_history.dart';

HistoryEntry _e(String route, [Object? args]) => HistoryEntry(route, args);

List<String> _routes(NavigationHistory h) => [
  for (final e in h.entries) e.route,
];

void main() {
  group('NavigationHistory', () {
    test('starts empty and cannot go back', () {
      final h = NavigationHistory();
      expect(h.current, isNull);
      expect(h.canGoBack, isFalse);
      expect(h.popBack(), isNull);
    });

    test('push records chronologically and back retraces it', () {
      final h = NavigationHistory()..reset([_e('/dash')]);
      h.push(_e('/a'));
      h.push(_e('/b'));
      expect(_routes(h), ['/dash', '/a', '/b']);
      expect(h.popBack()?.route, '/a');
      expect(h.popBack()?.route, '/dash');
      expect(h.canGoBack, isFalse);
      expect(h.popBack(), isNull);
      expect(_routes(h), ['/dash'], reason: 'the last entry is never dropped');
    });

    test('visiting the dashboard again keeps the earlier trail', () {
      final h = NavigationHistory()..reset([_e('/dash')]);
      h.push(_e('/a'));
      h.push(_e('/b'));
      h.push(_e('/dash'));
      expect(_routes(h), ['/dash', '/a', '/b', '/dash']);
    });

    test('switching to the current destination is a no-op', () {
      final h = NavigationHistory()..reset([_e('/dash')]);
      expect(h.push(_e('/dash')), isFalse);
      expect(h.push(_e('/a', {'id': 1})), isTrue);
      expect(h.push(_e('/a', {'id': 1})), isFalse, reason: 'equal map args');
      expect(h.push(_e('/a', {'id': 2})), isTrue, reason: 'different args');
      expect(h.length, 3);
    });

    test('keeps only the newest maxEntries', () {
      final h = NavigationHistory(maxEntries: 3)..reset([_e('/0')]);
      for (var i = 1; i <= 5; i++) {
        h.push(_e('/$i'));
      }
      expect(_routes(h), ['/3', '/4', '/5']);
      expect(h.canGoBack, isTrue);
    });

    test('reset can seed an older trail', () {
      final h = NavigationHistory()..reset([_e('/dash'), _e('/dev')]);
      expect(h.current?.route, '/dev');
      expect(h.canGoBack, isTrue);
      h.reset();
      expect(h.length, 0);
    });

    group('replaceCurrent', () {
      test('swaps the top entry', () {
        final h = NavigationHistory()..reset([_e('/dash'), _e('/form')]);
        h.replaceCurrent(_e('/list'));
        expect(_routes(h), ['/dash', '/list']);
      });

      test('drops the top entry when it equals the one beneath', () {
        final h = NavigationHistory()..reset([_e('/dash'), _e('/missing')]);
        h.replaceCurrent(_e('/dash'));
        expect(_routes(h), ['/dash']);
      });

      test('works on an empty history', () {
        final h = NavigationHistory();
        h.replaceCurrent(_e('/a'));
        expect(_routes(h), ['/a']);
      });
    });
  });
}
