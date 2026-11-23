import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_navigation.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/routes/navigation_history.dart';
import 'package:nexora/widgets/filters/entity_filter_dropdown.dart';

const _a = '/test/a';
const _b = '/test/b';

/// A stand-in list screen: binds its "filter" like a real list does, after the
/// first frame, and records what it was handed back.
class _Probe extends StatefulWidget {
  const _Probe({
    required this.label,
    required this.log,
    this.binds = true,
    this.snapshot,
  });

  final String label;
  final List<String> log;
  final bool binds;
  final Object? Function()? snapshot;

  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.binds) return;
      final restored = AppNavigation.bindState(
        context,
        capture: () => {
          'filter': widget.snapshot == null
              ? 'filter of ${widget.label}'
              : widget.snapshot!(),
        },
      );
      widget.log.add('${widget.label} restored: ${restored?['filter']}');
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(body: Text(widget.label));
}

Future<List<String>> _pump(
  WidgetTester tester, {
  Object? Function()? snapshotOfA,
  bool bBinds = false,
}) async {
  final log = <String>[];
  AppNavigation.routeTableOverride = {
    _a: (_) => _Probe(label: 'A', log: log, snapshot: snapshotOfA),
    _b: (_) => _Probe(label: 'B', log: log, binds: bBinds),
  };
  AppNavigation.history = NavigationHistory(maxEntries: 50)
    ..reset([const HistoryEntry(_a)]);
  addTearDown(() {
    AppNavigation.routeTableOverride = null;
    AppNavigation.history = NavigationHistory(maxEntries: 50);
  });
  await tester.pumpWidget(
    MaterialApp(
      navigatorKey: AppRoutes.navigatorKey,
      initialRoute: _a,
      routes: AppNavigation.routeTableOverride!,
    ),
  );
  await tester.pumpAndSettle();
  return log;
}

/// Two list tabs under one route, each binding with its own slot.
class _TwoTabs extends StatefulWidget {
  const _TwoTabs({required this.log});

  final List<String> log;

  @override
  State<_TwoTabs> createState() => _TwoTabsState();
}

class _TwoTabsState extends State<_TwoTabs> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final slot in ['left', 'right']) {
        final restored = AppNavigation.bindState(
          context,
          slot: slot,
          capture: () => {'v': slot},
        );
        widget.log.add('$slot restored: ${restored?['v']}');
      }
    });
  }

  @override
  Widget build(BuildContext context) => const Scaffold(body: Text('tabs'));
}

void main() {
  testWidgets('back hands the snapshot to the screen it returns to, once', (
    tester,
  ) async {
    final log = await _pump(tester);
    AppNavigation.switchTo(_b);
    await tester.pumpAndSettle();
    expect(AppNavigation.goBack(), isTrue);
    await tester.pumpAndSettle();

    expect(log, ['A restored: null', 'A restored: filter of A']);

    // Another forward visit to A is a fresh one: the snapshot was not kept
    // around for it.
    AppNavigation.switchTo(_b);
    await tester.pumpAndSettle();
    AppNavigation.switchTo(_a);
    await tester.pumpAndSettle();
    expect(log.last, 'A restored: null');
  });

  testWidgets('a screen that did not bind neither captures nor inherits', (
    tester,
  ) async {
    final log = await _pump(tester); // B does not bind
    AppNavigation.switchTo(_b);
    await tester.pumpAndSettle();
    expect(AppNavigation.history.entries.first.state, {
      'filter': 'filter of A',
    });

    AppNavigation.switchTo(_a);
    await tester.pumpAndSettle();
    // B left nothing, and did not pick up A's leftover source.
    expect(AppNavigation.history.entries[1].state, isNull);
    expect(log.where((e) => e.startsWith('B')), isEmpty);
  });

  testWidgets('a snapshot holding a widget is reported, not allowed to block', (
    tester,
  ) async {
    await _pump(tester, snapshotOfA: () => const Text('no'));
    final reported = <FlutterErrorDetails>[];
    final original = FlutterError.onError;
    FlutterError.onError = reported.add;
    addTearDown(() => FlutterError.onError = original);

    AppNavigation.switchTo(_b);
    await tester.pumpAndSettle();

    expect(find.text('B'), findsOneWidget, reason: 'navigation went ahead');
    expect(reported, hasLength(1));
    expect(reported.single.exceptionAsString(), contains('plain values only'));
    expect(AppNavigation.history.entries.first.state, isNull);
  });

  testWidgets('an oversized snapshot is reported too', (tester) async {
    await _pump(tester, snapshotOfA: () => List.generate(500, (i) => i));
    final reported = <FlutterErrorDetails>[];
    final original = FlutterError.onError;
    FlutterError.onError = reported.add;
    addTearDown(() => FlutterError.onError = original);

    AppNavigation.switchTo(_b);
    await tester.pumpAndSettle();

    expect(reported.single.exceptionAsString(), contains('500 items'));
    expect(find.text('B'), findsOneWidget);
  });

  testWidgets('replacing a screen and logging out leave no snapshot behind', (
    tester,
  ) async {
    final log = await _pump(tester);
    AppNavigation.switchTo(_b);
    await tester.pumpAndSettle();
    expect(AppNavigation.history.entries.first.state, isNotNull);

    AppNavigation.reset();
    expect(AppNavigation.history.length, 0);
    expect(log, ['A restored: null']);
  });

  testWidgets('tabs of one route each get back their own snapshot', (
    tester,
  ) async {
    final log = <String>[];
    AppNavigation.routeTableOverride = {
      _a: (_) => _TwoTabs(log: log),
      _b: (_) => const Scaffold(body: Text('B')),
    };
    AppNavigation.history = NavigationHistory(maxEntries: 50)
      ..reset([const HistoryEntry(_a)]);
    addTearDown(() {
      AppNavigation.routeTableOverride = null;
      AppNavigation.history = NavigationHistory(maxEntries: 50);
    });
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: AppRoutes.navigatorKey,
        initialRoute: _a,
        routes: AppNavigation.routeTableOverride!,
      ),
    );
    await tester.pumpAndSettle();

    AppNavigation.switchTo(_b);
    await tester.pumpAndSettle();
    expect(AppNavigation.history.entries.first.state, {
      '__slots': {
        'left': {'v': 'left'},
        'right': {'v': 'right'},
      },
    });

    expect(AppNavigation.goBack(), isTrue);
    await tester.pumpAndSettle();
    expect(log, containsAll(['left restored: left', 'right restored: right']));
    // The stored snapshot is not consumed by being handed out.
    expect(AppNavigation.history.current?.state, isNotNull);
  });

  group('history state', () {
    test('is stored on the current entry and ignored by identity', () {
      final history = NavigationHistory()..reset([const HistoryEntry('/a')]);
      history.saveCurrentState({'x': 1});
      expect(history.current?.state, {'x': 1});
      expect(
        history.current!.isSameAs(const HistoryEntry('/a')),
        isTrue,
        reason: 'state is not part of the destination',
      );
      history.saveCurrentState(null);
      expect(history.current?.state, isNull);
    });

    test('a pushed entry starts without state, an older one keeps it', () {
      final history = NavigationHistory()..reset([const HistoryEntry('/a')]);
      history.saveCurrentState({'x': 1});
      history.push(const HistoryEntry('/b'));
      expect(history.current?.state, isNull);
      expect(history.popBack()?.state, {'x': 1});
    });

    test('saving on an empty history does nothing', () {
      NavigationHistory().saveCurrentState({'x': 1});
    });
  });

  test(
    'a dropdown pick can be read back and re-seeded for a new controller',
    () {
      final first = TextEditingController();
      final second = TextEditingController();
      addTearDown(first.dispose);
      addTearDown(second.dispose);

      expect(pickedFilterItem(first), isNull);
      rememberFilterPick(first, 5, 'Head Office');
      final pick = pickedFilterItem(first)!;
      expect(pick.id, 5);
      expect(pick.item, 'Head Office');

      // What a restored screen does: hand the pick to its fresh controller.
      rememberFilterPick(second, pick.id, pick.item);
      expect(pickedFilterItem(second)?.item, 'Head Office');
    },
  );
}
