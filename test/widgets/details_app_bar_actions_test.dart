import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/widgets/general/details_app_bar_actions.dart';

DetailsBarAction _action(
  String label, {
  List<String>? taps,
  bool loading = false,
  List<DetailsBarMenuEntry>? menu,
  bool pinned = false,
}) => DetailsBarAction(
  label: label,
  icon: Icons.star_rounded,
  loading: loading,
  menu: menu,
  pinned: pinned,
  onPressed: () => taps?.add(label),
);

Future<void> _pump(
  WidgetTester tester, {
  DetailsBarAction? signatories,
  List<DetailsBarAction> actions = const [],
  int overflowThreshold = 3,
}) async {
  tester.view.physicalSize = const Size(600, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        appBar: AppBar(
          actions: buildDetailsAppBarActions(
            signatories: signatories,
            actions: actions,
            overflowThreshold: overflowThreshold,
          ),
        ),
      ),
    ),
  );
}

Finder get _overflow => find.byTooltip('More actions');

void main() {
  group('with an overflow threshold of 0', () {
    testWidgets('even one action is in the menu', (tester) async {
      await _pump(tester, actions: [_action('Export')], overflowThreshold: 0);
      expect(find.byTooltip('Export'), findsNothing);
      await tester.tap(_overflow);
      await tester.pumpAndSettle();
      expect(find.text('Export'), findsOneWidget);
    });

    testWidgets('Signatories stays an icon, the rest fold away', (
      tester,
    ) async {
      await _pump(
        tester,
        signatories: _action('Signatories'),
        actions: [_action('Export'), _action('Print')],
        overflowThreshold: 0,
      );
      expect(find.byTooltip('Signatories'), findsOneWidget);
      expect(find.byTooltip('Export'), findsNothing);
      await tester.tap(_overflow);
      await tester.pumpAndSettle();
      expect(find.text('Export'), findsOneWidget);
      expect(find.text('Print'), findsOneWidget);
    });
  });

  testWidgets('a pinned action stays an icon while the others fold', (
    tester,
  ) async {
    final taps = <String>[];
    await _pump(
      tester,
      signatories: _action('Signatories'),
      actions: [
        _action('Summary', pinned: true, taps: taps),
        _action('Select'),
        _action('Export'),
      ],
    );

    expect(find.byTooltip('Signatories'), findsOneWidget);
    await tester.tap(find.byTooltip('Summary'));
    expect(taps, ['Summary']);
    await tester.tap(_overflow);
    await tester.pumpAndSettle();
    expect(find.text('Select'), findsOneWidget);
    expect(find.text('Export'), findsOneWidget);
    expect(find.text('Summary'), findsNothing);
  });

  group('under three actions', () {
    testWidgets('are ordinary icon buttons, Signatories first', (tester) async {
      await _pump(
        tester,
        signatories: _action('Signatories'),
        actions: [_action('Export')],
      );

      expect(find.byType(IconButton), findsNWidgets(2));
      expect(_overflow, findsNothing);
      for (final button in tester.widgetList<IconButton>(
        find.byType(IconButton),
      )) {
        expect(button.visualDensity, VisualDensity.standard);
      }

      final signatoriesX = tester.getCenter(find.byTooltip('Signatories')).dx;
      final exportX = tester.getCenter(find.byTooltip('Export')).dx;
      expect(signatoriesX, lessThan(exportX));
    });

    testWidgets('a lone Signatories icon still shows', (tester) async {
      await _pump(tester, signatories: _action('Signatories'));

      expect(find.byTooltip('Signatories'), findsOneWidget);
    });

    testWidgets('no signatories and no actions leaves the bar empty', (
      tester,
    ) async {
      await _pump(tester);

      expect(find.byType(IconButton), findsNothing);
    });
  });

  group('exactly three actions', () {
    testWidgets('are separate icon buttons at compact density', (tester) async {
      await _pump(
        tester,
        signatories: _action('Signatories'),
        actions: [_action('Export'), _action('Submit')],
      );

      expect(_overflow, findsNothing);
      final buttons = tester
          .widgetList<IconButton>(find.byType(IconButton))
          .toList();
      expect(buttons, hasLength(3));
      for (final button in buttons) {
        expect(button.visualDensity, VisualDensity.compact);
      }
    });

    testWidgets('three without Signatories are compact too', (tester) async {
      await _pump(tester, actions: [_action('A'), _action('B'), _action('C')]);

      expect(_overflow, findsNothing);
      for (final button in tester.widgetList<IconButton>(
        find.byType(IconButton),
      )) {
        expect(button.visualDensity, VisualDensity.compact);
      }
    });

    testWidgets('an action that is a menu stays its own menu', (tester) async {
      final picked = <String>[];
      await _pump(
        tester,
        signatories: _action('Signatories'),
        actions: [
          _action('Export'),
          _action(
            'Download',
            menu: [
              DetailsBarMenuEntry(
                label: 'Application',
                onSelected: () => picked.add('Application'),
              ),
            ],
          ),
        ],
      );

      await tester.tap(find.byTooltip('Download'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Application'));
      await tester.pumpAndSettle();

      expect(picked, ['Application']);
    });
  });

  group('more than three actions', () {
    testWidgets(
      'Signatories stays an icon and everything else moves into one menu',
      (tester) async {
        final taps = <String>[];
        await _pump(
          tester,
          signatories: _action('Signatories', taps: taps),
          actions: [
            _action('Cost summary', taps: taps),
            _action('Header details', taps: taps),
            _action('Submit', taps: taps),
          ],
        );

        expect(find.byTooltip('Signatories'), findsOneWidget);
        // The menu's own trigger is an IconButton too.
        expect(find.byType(IconButton), findsNWidgets(2));
        expect(_overflow, findsOneWidget);
        expect(find.byTooltip('Cost summary'), findsNothing);

        await tester.tap(_overflow);
        await tester.pumpAndSettle();
        expect(find.text('Cost summary'), findsOneWidget);
        expect(find.text('Header details'), findsOneWidget);
        expect(find.text('Submit'), findsOneWidget);
        expect(find.text('Signatories'), findsNothing);

        await tester.tap(find.text('Header details'));
        await tester.pumpAndSettle();
        expect(taps, ['Header details']);
      },
    );

    testWidgets('four actions and no Signatories all go into the menu', (
      tester,
    ) async {
      await _pump(
        tester,
        actions: [_action('A'), _action('B'), _action('C'), _action('D')],
      );

      expect(find.byTooltip('A'), findsNothing);
      expect(find.byTooltip('D'), findsNothing);
      expect(_overflow, findsOneWidget);
    });

    testWidgets('a menu action contributes its entries to the overflow menu', (
      tester,
    ) async {
      final picked = <String>[];
      await _pump(
        tester,
        signatories: _action('Signatories'),
        actions: [
          _action('A'),
          _action('B'),
          _action(
            'Download',
            menu: [
              DetailsBarMenuEntry(
                label: 'Application — Short',
                onSelected: () => picked.add('Short'),
              ),
              DetailsBarMenuEntry(
                label: 'Statement',
                onSelected: () => picked.add('Statement'),
              ),
            ],
          ),
        ],
      );

      await tester.tap(_overflow);
      await tester.pumpAndSettle();
      expect(find.text('Application — Short'), findsOneWidget);
      expect(find.text('Statement'), findsOneWidget);
      // The menu action is flattened, not listed as a "Download" row of its own.
      expect(find.text('Download'), findsNothing);

      await tester.tap(find.text('Statement'));
      await tester.pumpAndSettle();
      expect(picked, ['Statement']);
    });

    testWidgets('an action that is running is shown disabled in the menu', (
      tester,
    ) async {
      final taps = <String>[];
      await _pump(
        tester,
        signatories: _action('Signatories'),
        actions: [
          _action('A', taps: taps),
          _action('B', taps: taps),
          _action('Export', taps: taps, loading: true),
        ],
      );

      await tester.tap(_overflow);
      await tester.pumpAndSettle();
      expect(find.text('Export…'), findsOneWidget);

      await tester.tap(find.text('Export…'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(taps, isEmpty);
    });
  });

  group('a running action', () {
    testWidgets('shows a spinner in place of its icon', (tester) async {
      await _pump(
        tester,
        signatories: _action('Signatories'),
        actions: [_action('Export', loading: true)],
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byTooltip('Export'), findsNothing);
    });
  });
}
