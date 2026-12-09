import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/general/custom_time_picker.dart';

void main() {
  Duration? picked;
  var cancelled = false;

  Future<void> open(
    WidgetTester tester,
    Duration? initial, {
    Size size = const Size(500, 900),
  }) async {
    picked = null;
    cancelled = false;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => picked = await showCustomTimePicker(
              context: context,
              initialTime: initial,
              title: 'Start time',
              onCancel: () => cancelled = true,
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  Future<void> confirm(WidgetTester tester) async {
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
  }

  for (final time in const [
    Duration.zero,
    Duration(hours: 9, minutes: 30, seconds: 15),
    Duration(hours: 12),
    Duration(hours: 23, minutes: 59, seconds: 59),
  ]) {
    testWidgets('confirms $time unchanged', (tester) async {
      await open(tester, time);
      expect(find.text('Start time'), findsOneWidget);
      await confirm(tester);
      expect(picked, time);
    });
  }

  testWidgets('AM and PM move the time by twelve hours', (tester) async {
    await open(tester, const Duration(hours: 9));
    await tester.tap(find.text('PM'));
    await confirm(tester);
    expect(picked, const Duration(hours: 21));

    await open(tester, const Duration(hours: 12, minutes: 5));
    await tester.tap(find.text('AM'));
    await confirm(tester);
    expect(picked, const Duration(minutes: 5));
  });

  testWidgets('each wheel turns its own part', (tester) async {
    await open(tester, const Duration(hours: 9, minutes: 30, seconds: 15));
    final wheels = find.byType(ListWheelScrollView);
    for (var i = 0; i < 3; i++) {
      await tester.drag(wheels.at(i), const Offset(0, -46));
      await tester.pumpAndSettle();
    }
    await confirm(tester);
    expect(picked, const Duration(hours: 10, minutes: 31, seconds: 16));
  });

  testWidgets('cancelling picks nothing', (tester) async {
    await open(tester, null, size: const Size(1000, 500));
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(picked, isNull);
    expect(cancelled, isTrue);
  });
}
