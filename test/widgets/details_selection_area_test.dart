import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/app/app_scroll_behavior.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/widgets/cards/info_card.dart';
import 'package:nexora/widgets/general/details_selection_area.dart';

void main() {
  Widget app(TargetPlatform platform, ScrollController controller) =>
      MaterialApp(
        theme: ThemeData(platform: platform),
        scrollBehavior: const AppScrollBehavior(),
        home: Scaffold(
          body: DetailsSelectionArea(
            child: ListView.builder(
              controller: controller,
              itemCount: 60,
              itemExtent: 40,
              itemBuilder: (_, i) => Text('Line $i'),
            ),
          ),
        ),
      );

  Future<String?> dragAndCopy(WidgetTester tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final start = tester.getTopLeft(find.text('Line 1'));
    final end = tester.getBottomRight(find.text('Line 3'));
    final gesture = await tester.startGesture(
      start,
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump();
    await gesture.moveTo(end);
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    return copied;
  }

  for (final platform in [TargetPlatform.linux, TargetPlatform.windows]) {
    testWidgets('on ${platform.name} a mouse drag selects text, not scroll', (
      tester,
    ) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(app(platform, controller));
      expect(find.byType(SelectionArea), findsOneWidget);
      final copied = await dragAndCopy(tester);
      expect(controller.offset, 0);
      expect(copied, contains('Line 2'));
    });
  }

  testWidgets('the wheel still scrolls a details page', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(app(TargetPlatform.linux, controller));
    final pointer = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(
      pointer.hover(tester.getCenter(find.byType(ListView))),
    );
    await tester.sendEventToBinding(pointer.scroll(const Offset(0, 200)));
    await tester.pumpAndSettle();
    expect(controller.offset, greaterThan(0));
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('no selection area on ${platform.name}', (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(app(platform, controller));
      expect(find.byType(SelectionArea), findsNothing);
    });
  }

  test('every details route name is recognised', () {
    final source = File('lib/routes/app_routes.dart').readAsStringSync();
    final names = RegExp(r"'(/[^']*details[^']*)'")
        .allMatches(source)
        .map((m) => m.group(1)!)
        .toSet();
    expect(names.length, greaterThan(50));
    expect(names.where((n) => !AppRoutes.isDetailsRoute(n)), isEmpty);
    expect(AppRoutes.isDetailsRoute('/loan/loan-types'), isFalse);
    expect(AppRoutes.isDetailsRoute(AppRoutes.loanManagementDetails), isTrue);
  });

  testWidgets('the route table wraps a details page', (tester) async {
    final builder = AppRoutes.routes[AppRoutes.loanManagementDetails]!;
    late Widget built;
    await tester.pumpWidget(
      Builder(
        builder: (context) {
          built = builder(context);
          return const SizedBox();
        },
      ),
    );
    expect(built, isA<DetailsSelectionArea>());
  });

  testWidgets('an info row joins the page selection instead of its own', (
    tester,
  ) async {
    const rows = Column(
      children: [
        InfoRow(icon: Icons.badge_outlined, label: 'Employee ID', value: 'A-1'),
        InfoRow(icon: Icons.work_outline, label: 'Designation', value: 'MD'),
      ],
    );
    Widget page(TargetPlatform p) => MaterialApp(
      theme: ThemeData(platform: p),
      home: const Scaffold(body: DetailsSelectionArea(child: rows)),
    );
    await tester.pumpWidget(page(TargetPlatform.linux));
    expect(find.byType(SelectionArea), findsOneWidget);
    // On a phone each row keeps its own area, as before.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(page(TargetPlatform.android));
    expect(find.byType(SelectionArea), findsNWidgets(2));
  });
}
