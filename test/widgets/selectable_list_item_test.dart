import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/general/selection_mode_widgets.dart';

void main() {
  late List<String> calls;
  setUp(() => calls = []);

  Future<void> pump(
    WidgetTester tester, {
    bool selecting = false,
    bool selectable = true,
    bool withRange = true,
    bool withLongPress = true,
    bool withTap = true,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SelectableListItem(
            isSelectionMode: selecting,
            isSelectable: selectable,
            onTap: withTap ? () => calls.add('tap') : null,
            onLongPress: withLongPress ? () => calls.add('long') : null,
            onToggleSelected: () => calls.add('toggle'),
            onRangeSelect: withRange ? () => calls.add('range') : null,
            child: const SizedBox(height: 60, child: Text('Row')),
          ),
        ),
      ),
    );
  }

  Future<void> clickWith(
    WidgetTester tester,
    List<LogicalKeyboardKey> keys,
  ) async {
    for (final k in keys) {
      await tester.sendKeyDownEvent(k);
    }
    await tester.tap(find.text('Row'), kind: PointerDeviceKind.mouse);
    for (final k in keys.reversed) {
      await tester.sendKeyUpEvent(k);
    }
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('a right-click does what a long-press does', (tester) async {
    await pump(tester);
    await tester.tap(
      find.text('Row'),
      buttons: kSecondaryButton,
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump();
    expect(calls, ['long']);
  });

  testWidgets('no right-click action without a long-press action', (
    tester,
  ) async {
    await pump(tester, withLongPress: false);
    await tester.tap(
      find.text('Row'),
      buttons: kSecondaryButton,
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump();
    expect(calls, isEmpty);
  });

  testWidgets('a plain click opens the row outside selection mode', (
    tester,
  ) async {
    await pump(tester);
    await clickWith(tester, []);
    expect(calls, ['tap']);
  });

  for (final key in [
    LogicalKeyboardKey.controlLeft,
    LogicalKeyboardKey.metaLeft,
    LogicalKeyboardKey.shiftLeft,
  ]) {
    testWidgets('${key.keyLabel}-click starts selection mode', (tester) async {
      await pump(tester);
      await clickWith(tester, [key]);
      expect(calls, ['long']);
    });
  }

  testWidgets('a modified click starts selection on a row with no plain tap', (
    tester,
  ) async {
    await pump(tester, withTap: false);
    await clickWith(tester, [LogicalKeyboardKey.controlLeft]);
    expect(calls, ['long']);
  });

  testWidgets('Ctrl-click toggles in selection mode', (tester) async {
    await pump(tester, selecting: true);
    await clickWith(tester, [LogicalKeyboardKey.controlLeft]);
    expect(calls, ['toggle']);
  });

  testWidgets('Shift-click selects a range in selection mode', (tester) async {
    await pump(tester, selecting: true);
    await clickWith(tester, [LogicalKeyboardKey.shiftLeft]);
    expect(calls, ['range']);
  });

  testWidgets('Shift-click toggles when the list has no range select', (
    tester,
  ) async {
    await pump(tester, selecting: true, withRange: false);
    await clickWith(tester, [LogicalKeyboardKey.shiftLeft]);
    expect(calls, ['toggle']);
  });

  testWidgets('Shift-click on a row that cannot be selected does nothing', (
    tester,
  ) async {
    await pump(tester, selecting: true, selectable: false);
    await clickWith(tester, [LogicalKeyboardKey.shiftLeft]);
    expect(calls, isEmpty);
  });

  // Flutter's InkWell follows the native convention: the arrow on desktop
  // (a hand only on web), as every button in the app does. Rows match them.
  testWidgets('the row keeps the platform cursor of buttons', (tester) async {
    await pump(tester);
    final gesture = await tester.createGesture(
      kind: PointerDeviceKind.mouse,
      pointer: 1,
    );
    await gesture.addPointer(location: tester.getCenter(find.text('Row')));
    await tester.pump();
    expect(
      RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
      SystemMouseCursors.basic,
    );
    await gesture.removePointer();
  });
}
