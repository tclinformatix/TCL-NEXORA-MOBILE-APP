import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/app/app_shortcuts.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/widgets/general/custom_sliver_app_bar.dart';
import 'package:nexora/widgets/general/details_selection_area.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/layout/master_detail_layout.dart';

import '../../helpers/form_factors.dart';

/// A details page as the app's are: a Scaffold with a CustomSliverAppBar, and
/// a counter to show whether its state survived.
class _Details extends StatefulWidget {
  final int id;
  const _Details(this.id);
  @override
  State<_Details> createState() => _DetailsState();
}

class _DetailsState extends State<_Details> {
  int taps = 0;
  @override
  Widget build(BuildContext context) => Scaffold(
        body: CustomScrollView(
          slivers: [
            CustomSliverAppBar(title: 'Details ${widget.id}'),
            SliverToBoxAdapter(
              child: Column(
                children: [
                  Text('taps $taps'),
                  TextButton(onPressed: () => setState(() => taps++), child: const Text('tap')),
                  TextButton(onPressed: () => closeDetails(context, 'saved'), child: const Text('done')),
                ],
              ),
            ),
          ],
        ),
      );
}

class _ListScreen extends StatefulWidget {
  const _ListScreen();
  @override
  State<_ListScreen> createState() => _ListScreenState();
}

final closedWith = <Object?>[];
final pushedWith = <Object?>[];

class _ListScreenState extends State<_ListScreen> {
  int? selected;

  Future<void> _open(int id) async {
    if (MasterDetailLayout.isSplit(context)) {
      setState(() => selected = id);
      return;
    }
    final result = await AppRoutes.navigatorKey.currentState!
        .push<Object?>(MaterialPageRoute<Object?>(builder: (_) => _Details(id)));
    pushedWith.add(result);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: MasterDetailLayout<int>(
          selectedId: selected,
          onClosed: (result) {
            closedWith.add(result);
            setState(() => selected = null);
          },
          detailBuilder: (context, id) => _Details(id),
          list: ListView(
            children: [
              for (var id = 1; id <= 3; id++)
                ListTile(key: ValueKey('row$id'), title: Text('Row $id'), onTap: () => _open(id)),
            ],
          ),
        ),
      );
}

Future<void> _pump(WidgetTester tester, FormFactor size) async {
  size.apply(tester);
  await tester.pumpWidget(MaterialApp(
    navigatorKey: AppRoutes.navigatorKey,
    theme: ThemeData(platform: TargetPlatform.linux),
    builder: (context, child) => AppShortcuts(platform: TargetPlatform.linux, child: child!),
    home: const _ListScreen(),
  ));
  await tester.pumpAndSettle();
}

bool _splits(FormFactor size) => size.size.width >= 840;

void main() {
  setUp(() {
    closedWith.clear();
    pushedWith.clear();
  });
  tearDown(AppShortcutTargets.resetForTest);

  for (final size in FormFactor.values) {
    group(size.name, () {
      testWidgets('opens the details ${_splits(size) ? 'beside the list' : 'as a page'}', (tester) async {
        await _pump(tester, size);
        expect(find.text('Select an item to see its details'), _splits(size) ? findsOneWidget : findsNothing);
        await tester.tap(find.byKey(const ValueKey('row2')));
        await tester.pumpAndSettle();
        expect(find.text('Details 2'), findsOneWidget);
        // The list stays on screen only beside the pane.
        expect(find.text('Row 1'), _splits(size) ? findsOneWidget : findsNothing);
        expect(find.byType(DetailsPaneScope), _splits(size) ? findsOneWidget : findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets('closeDetails returns its result either way', (tester) async {
        await _pump(tester, size);
        await tester.tap(find.byKey(const ValueKey('row1')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('done'));
        await tester.pumpAndSettle();
        expect(find.text('Details 1'), findsNothing);
        expect(find.text('Row 1'), findsOneWidget);
        if (_splits(size)) {
          expect(closedWith, ['saved']);
          expect(find.text('Select an item to see its details'), findsOneWidget);
        } else {
          expect(pushedWith, ['saved']);
        }
      });
    });
  }

  group('in the pane (desktop)', () {
    testWidgets('the app bar leads with a close button, not a back arrow', (tester) async {
      await _pump(tester, FormFactor.desktop);
      await tester.tap(find.byKey(const ValueKey('row1')));
      await tester.pumpAndSettle();
      expect(find.byType(CloseButton), findsOneWidget);
      expect(find.byType(BackButton), findsNothing);
      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      expect(closedWith, [null]);
      expect(find.text('Details 1'), findsNothing);
    });

    testWidgets('Esc closes the pane; a second Esc leaves the page alone', (tester) async {
      await _pump(tester, FormFactor.desktop);
      await tester.tap(find.byKey(const ValueKey('row3')));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Details 3'), findsNothing);
      expect(closedWith, [null]);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Row 3'), findsOneWidget);
      expect(closedWith, [null]);
    });

    testWidgets('Esc closes a dialog over the pane first', (tester) async {
      await _pump(tester, FormFactor.desktop);
      await tester.tap(find.byKey(const ValueKey('row1')));
      await tester.pumpAndSettle();
      showDialog<void>(
        context: tester.element(find.text('Details 1')),
        builder: (_) => const AlertDialog(content: Text('A dialog')),
      );
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('A dialog'), findsNothing);
      expect(find.text('Details 1'), findsOneWidget);
    });

    testWidgets('another row starts its details afresh', (tester) async {
      await _pump(tester, FormFactor.desktop);
      await tester.tap(find.byKey(const ValueKey('row1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('tap'));
      await tester.pumpAndSettle();
      expect(find.text('taps 1'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('row2')));
      await tester.pumpAndSettle();
      expect(find.text('Details 2'), findsOneWidget);
      expect(find.text('taps 0'), findsOneWidget);
    });

    testWidgets('the pane text is selectable on desktop', (tester) async {
      await _pump(tester, FormFactor.desktop);
      await tester.tap(find.byKey(const ValueKey('row1')));
      await tester.pumpAndSettle();
      expect(find.byType(DetailsSelectionArea), findsOneWidget);
      expect(find.byType(SelectionArea), findsOneWidget);
    });

    testWidgets('the selection outlives a narrow window', (tester) async {
      await _pump(tester, FormFactor.desktop);
      await tester.tap(find.byKey(const ValueKey('row2')));
      await tester.pumpAndSettle();
      FormFactor.narrowDesktop.apply(tester);
      await tester.pumpAndSettle();
      expect(find.text('Details 2'), findsNothing);
      expect(find.text('Row 2'), findsOneWidget);
      FormFactor.desktop.apply(tester);
      await tester.pumpAndSettle();
      expect(find.text('Details 2'), findsOneWidget);
      expect(closedWith, isEmpty);
    });

    testWidgets('the list pane is 360 to 420 wide', (tester) async {
      expect(MasterDetailLayout.listWidth(840), 360);
      expect(MasterDetailLayout.listWidth(1100), 396);
      expect(MasterDetailLayout.listWidth(1920), 420);
    });
  });

  testWidgets('closeDetails outside a pane pops the page', (tester) async {
    await tester.pumpWidget(MaterialApp(
      navigatorKey: AppRoutes.navigatorKey,
      home: const Scaffold(body: Text('Home')),
    ));
    AppRoutes.navigatorKey.currentState!.push(MaterialPageRoute<void>(
      builder: (context) => TextButton(onPressed: () => closeDetails(context), child: const Text('done')),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('done'));
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
    expect(find.byType(CloseButton), findsNothing);
  });

  group('list FAB', () {
    for (final size in FormFactor.values) {
      testWidgets('${size.name}: ${_splits(size) ? 'in the list pane' : 'on the Scaffold'}', (tester) async {
        size.apply(tester);
        await tester.pumpWidget(MaterialApp(
          navigatorKey: AppRoutes.navigatorKey,
          theme: ThemeData(platform: TargetPlatform.linux),
          home: const _FabListScreen(),
        ));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('row1')));
        await tester.pumpAndSettle();
        final add = find.byKey(const ValueKey('addFab'));
        if (!_splits(size)) {
          // The details page was pushed over the list and its Scaffold FAB.
          expect(add, findsNothing);
          expect(find.byKey(const ValueKey('detailsFab')), findsOneWidget);
          return;
        }
        expect(add, findsOneWidget);
        final addRect = tester.getRect(add);
        final listWidth = MasterDetailLayout.listWidth(size.size.width);
        expect(addRect.right, lessThanOrEqualTo(listWidth));
        expect(addRect.right, closeTo(listWidth - 16, 0.5));
        final detailsRect = tester.getRect(find.byKey(const ValueKey('detailsFab')));
        expect(addRect.overlaps(detailsRect), isFalse);
        // Both FABs carry the default hero tag; a push from the pane must
        // not assert on duplicate heroes.
        AppRoutes.navigatorKey.currentState!
            .push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('edit'))));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('edit'), findsOneWidget);
      });
    }
  });

  testWidgets('an ExpandableFab fits the list pane and the rows stay tappable', (tester) async {
    FormFactor.desktop.apply(tester);
    var tapped = 0;
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(platform: TargetPlatform.linux),
      home: Scaffold(
        body: MasterDetailLayout<int>(
          selectedId: 1,
          onClosed: (_) {},
          listFloatingActionButton: ExpandableFab(children: [
            ActionButton(onPressed: () {}, icon: Icons.add, tooltip: 'Add'),
            ActionButton(onPressed: () {}, icon: Icons.download, tooltip: 'Export'),
          ]),
          detailBuilder: (context, id) => const Text('Details'),
          list: ListView(children: [ListTile(title: const Text('Row'), onTap: () => tapped++)]),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final fab = tester.getRect(find.byType(FloatingActionButton));
    expect(fab.right, closeTo(MasterDetailLayout.listWidth(FormFactor.desktop.size.width) - 16, 0.5));
    await tester.tap(find.text('Row'));
    expect(tapped, 1);
  });

  testWidgets('selectedCardShape outlines the selected row only', (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(cardTheme: CardThemeData(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)))),
      home: Builder(builder: (context) {
        ctx = context;
        return const SizedBox();
      }),
    ));
    expect(MasterDetailLayout.selectedCardShape(ctx, false), isNull);
    final shape = MasterDetailLayout.selectedCardShape(ctx, true)! as RoundedRectangleBorder;
    expect(shape.side.color, Theme.of(ctx).colorScheme.primary);
    expect(shape.side.width, 2);
    expect(shape.borderRadius, BorderRadius.circular(8));
  });
}

class _FabListScreen extends StatefulWidget {
  const _FabListScreen();
  @override
  State<_FabListScreen> createState() => _FabListScreenState();
}

class _FabListScreenState extends State<_FabListScreen> {
  int? selected;

  void _open(int id) {
    if (MasterDetailLayout.isSplit(context)) {
      setState(() => selected = id);
      return;
    }
    AppRoutes.navigatorKey.currentState!.push(MaterialPageRoute<void>(builder: (_) => _fabDetails(id)));
  }

  static Widget _fabDetails(int id) => Scaffold(
        floatingActionButton: FloatingActionButton(
          key: const ValueKey('detailsFab'),
          onPressed: () {},
          child: const Icon(Icons.more_vert),
        ),
        body: Text('Details $id'),
      );

  @override
  Widget build(BuildContext context) {
    final fab = FloatingActionButton.extended(
      key: const ValueKey('addFab'),
      onPressed: () {},
      label: const Text('Add'),
    );
    return Scaffold(
      floatingActionButton: MasterDetailLayout.shellFab(context, fab),
      body: MasterDetailLayout<int>(
        selectedId: selected,
        onClosed: (_) => setState(() => selected = null),
        listFloatingActionButton: fab,
        detailBuilder: (context, id) => _fabDetails(id),
        list: ListView(
          children: [
            for (var id = 1; id <= 2; id++)
              ListTile(key: ValueKey('row$id'), title: Text('Row $id'), onTap: () => _open(id)),
          ],
        ),
      ),
    );
  }
}
