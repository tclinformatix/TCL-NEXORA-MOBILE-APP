import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoDialogRoute;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';
import 'package:nexora/widgets/dialogs/confirmation_dialogs.dart';

const _red = Color(0xFFD32F2F);

/// A button that opens [showAppDialog] from inside a local Theme override, and
/// records what the dialog returned.
class _Host extends StatelessWidget {
  const _Host({required this.onResult, this.barrierDismissible});

  final ValueChanged<String?> onResult;
  final bool? barrierDismissible;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(
        colorScheme: Theme.of(context).colorScheme.copyWith(primary: _red),
      ),
      child: Builder(
        builder: (context) => TextButton(
          onPressed: () async => onResult(
            await showAppDialog<String>(
              context: context,
              barrierDismissible: barrierDismissible,
              builder: (dialogContext) => AlertDialog(
                title: const Text('Proceed?', key: Key('title')),
                content: Text(
                  'primary ${Theme.of(dialogContext).colorScheme.primary.toARGB32()}',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext, 'yes'),
                    child: const Text('Yes'),
                  ),
                ],
              ),
            ),
          ),
          child: const Text('open'),
        ),
      ),
    );
  }
}

Future<List<String?>> _open(
  WidgetTester tester,
  TargetPlatform platform, {
  bool? barrierDismissible,
  EdgeInsets padding = EdgeInsets.zero,
}) async {
  final results = <String?>[];
  tester.view.physicalSize = const Size(1200, 900);
  tester.view.devicePixelRatio = 1;
  tester.view.padding = FakeViewPadding(
    top: padding.top,
    bottom: padding.bottom,
  );
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(platform: platform),
      home: Scaffold(
        body: Center(
          child: _Host(
            onResult: results.add,
            barrierDismissible: barrierDismissible,
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return results;
}

ModalRoute<dynamic> _route(WidgetTester tester) =>
    ModalRoute.of(tester.element(find.byKey(const Key('title'))))!;

void main() {
  for (final platform in [
    TargetPlatform.android,
    TargetPlatform.linux,
    TargetPlatform.windows,
  ]) {
    testWidgets('${platform.name}: Material route, barrier and Esc close it', (
      tester,
    ) async {
      final results = await _open(tester, platform);
      expect(_route(tester), isA<DialogRoute<String>>());
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Proceed?'), findsNothing);

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.text('Proceed?'), findsNothing);
      expect(results, [null, null]);
    });
  }

  testWidgets('iOS: Cupertino route; the barrier does not close it', (
    tester,
  ) async {
    final results = await _open(tester, TargetPlatform.iOS);
    expect(_route(tester), isA<CupertinoDialogRoute<String>>());
    expect(_route(tester).barrierDismissible, isFalse);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.text('Proceed?'), findsOneWidget);

    await tester.tap(find.text('Yes'));
    await tester.pumpAndSettle();
    expect(find.text('Proceed?'), findsNothing);
    expect(results, ['yes']);
  });

  testWidgets('iOS: an explicit barrierDismissible wins', (tester) async {
    final results = await _open(
      tester,
      TargetPlatform.iOS,
      barrierDismissible: true,
    );
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.text('Proceed?'), findsNothing);
    expect(results, [null]);
  });

  testWidgets('macOS: Cupertino route; Esc and the barrier close it', (
    tester,
  ) async {
    final results = await _open(tester, TargetPlatform.macOS);
    expect(_route(tester), isA<CupertinoDialogRoute<String>>());
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Proceed?'), findsNothing);

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.text('Proceed?'), findsNothing);
    expect(results, [null, null]);
  });

  testWidgets('android: an explicit barrierDismissible false keeps it open', (
    tester,
  ) async {
    await _open(tester, TargetPlatform.android, barrierDismissible: false);
    await tester.tapAt(const Offset(5, 5));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Proceed?'), findsOneWidget);
  });

  for (final platform in [
    TargetPlatform.android,
    TargetPlatform.iOS,
    TargetPlatform.macOS,
  ]) {
    testWidgets('${platform.name}: the dialog keeps the caller\'s theme', (
      tester,
    ) async {
      await _open(tester, platform);
      expect(find.text('primary ${_red.toARGB32()}'), findsOneWidget);
    });

    testWidgets('${platform.name}: the dialog stays inside the safe area', (
      tester,
    ) async {
      await _open(
        tester,
        platform,
        padding: const EdgeInsets.only(top: 60, bottom: 40),
      );
      final context = tester.element(find.byKey(const Key('title')));
      expect(MediaQuery.paddingOf(context), EdgeInsets.zero);
    });
  }

  testWidgets('iOS: DeleteDialog renders and its buttons work', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var deleted = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.iOS),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showAppDialog<void>(
                context: context,
                builder: (_) => DeleteDialog(
                  title: 'Delete item?',
                  subtitle: 'It goes for good.',
                  content: const ListTile(title: Text('Item 7')),
                  isIrreversible: true,
                  onDelete: () => deleted = true,
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Item 7'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    expect(deleted, isTrue);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Delete item?'), findsNothing);
  });
}
