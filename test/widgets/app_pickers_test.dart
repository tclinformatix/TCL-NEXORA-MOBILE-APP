import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

final _first = DateTime(2026, 1, 1);
final _last = DateTime(2026, 12, 31);
final _initial = DateTime(2026, 6, 15);

/// Pumps an app on [platform] with a button that runs [open] and adds its
/// result to [results].
Future<void> _pump(
  WidgetTester tester,
  TargetPlatform platform,
  Future<Object?> Function(BuildContext) open,
  List<Object?> results,
) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(platform: platform),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () async => results.add(await open(context)),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

Future<Object?> _date(BuildContext c) => showAppDatePicker(
  context: c,
  initialDate: _initial,
  firstDate: _first,
  lastDate: _last,
);

Future<Object?> _time(BuildContext c) => showAppTimePicker(
  context: c,
  initialTime: const TimeOfDay(hour: 9, minute: 30),
);

Future<Object?> _range(BuildContext c) => showAppDateRangePicker(
  context: c,
  firstDate: _first,
  lastDate: _last,
  initialDateRange: DateTimeRange(start: _initial, end: DateTime(2026, 6, 20)),
);

DatePickerEntryMode _dateMode(WidgetTester tester) => tester
    .widget<DatePickerDialog>(find.byType(DatePickerDialog))
    .initialEntryMode;

void main() {
  group('style by platform', () {
    for (final (platform, style) in [
      (TargetPlatform.android, AppPickerStyle.material),
      (TargetPlatform.fuchsia, AppPickerStyle.material),
      (TargetPlatform.linux, AppPickerStyle.input),
      (TargetPlatform.windows, AppPickerStyle.input),
      (TargetPlatform.macOS, AppPickerStyle.input),
      (TargetPlatform.iOS, AppPickerStyle.cupertino),
    ]) {
      testWidgets(platform.name, (tester) async {
        late AppPickerStyle got;
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: platform),
            home: Builder(
              builder: (c) {
                got = AppPickerStyle.of(c);
                return const SizedBox();
              },
            ),
          ),
        );
        expect(got, style);
      });
    }
  });

  group('date', () {
    testWidgets('Android: the calendar; OK returns the day', (tester) async {
      final results = <Object?>[];
      await _pump(tester, TargetPlatform.android, _date, results);
      expect(_dateMode(tester), DatePickerEntryMode.calendar);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(results, [_initial]);
    });

    testWidgets('Linux: typed entry; a typed date comes back at midnight', (
      tester,
    ) async {
      final results = <Object?>[];
      await _pump(tester, TargetPlatform.linux, _date, results);
      expect(_dateMode(tester), DatePickerEntryMode.input);
      // Day first, like the app's own date fields.
      expect(find.text('15/06/2026'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '07/04/2026');
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(results, [DateTime(2026, 4, 7)]);
    });

    testWidgets('Linux: cancel returns null', (tester) async {
      final results = <Object?>[];
      await _pump(tester, TargetPlatform.linux, _date, results);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(results, [null]);
    });

    testWidgets(
      'iOS: a wheel; Done returns the day at midnight, the same as Material',
      (tester) async {
        final results = <Object?>[];
        await _pump(tester, TargetPlatform.iOS, _date, results);
        expect(find.byType(DatePickerDialog), findsNothing);
        final wheel = tester.widget<CupertinoDatePicker>(
          find.byType(CupertinoDatePicker),
        );
        expect(wheel.mode, CupertinoDatePickerMode.date);
        expect(wheel.minimumDate, _first);
        expect(wheel.maximumDate, _last);
        await tester.tap(find.text('Done'));
        await tester.pumpAndSettle();
        expect(results, [_initial]);
      },
    );

    testWidgets('iOS: turning the wheel changes the result', (tester) async {
      final results = <Object?>[];
      await _pump(tester, TargetPlatform.iOS, _date, results);
      // The day column; one row down is the 16th.
      await tester.drag(
        find.text('15'),
        const Offset(0, -40),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      final got = results.single! as DateTime;
      expect(got, isNot(_initial));
      expect(got, DateTime(got.year, got.month, got.day));
    });

    testWidgets('iOS: Cancel returns null', (tester) async {
      final results = <Object?>[];
      await _pump(tester, TargetPlatform.iOS, _date, results);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(results, [null]);
    });

    testWidgets('iOS: an initial date outside the range starts at its edge', (
      tester,
    ) async {
      final results = <Object?>[];
      await _pump(
        tester,
        TargetPlatform.iOS,
        (c) => showAppDatePicker(
          context: c,
          initialDate: DateTime(2030, 1, 1, 13, 5),
          firstDate: _first,
          lastDate: _last,
        ),
        results,
      );
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(results, [_last]);
    });
  });

  group('day-first typed dates', () {
    const l = DayFirstMaterialLocalizations();
    test('format and parse', () {
      expect(l.formatCompactDate(DateTime(2026, 4, 7)), '07/04/2026');
      expect(l.parseCompactDate('07/04/2026'), DateTime(2026, 4, 7));
      expect(l.parseCompactDate('7/4/2026'), DateTime(2026, 4, 7));
      expect(l.parseCompactDate('31/12/2026'), DateTime(2026, 12, 31));
      expect(l.dateHelpText, 'dd/mm/yyyy');
    });
    test('rejects impossible or partial dates', () {
      for (final bad in [
        '31/02/2026',
        '13/13/2026',
        '00/01/2026',
        '01/2026',
        '01/01/26',
        'a/b/cdef',
        '',
        null,
      ]) {
        expect(l.parseCompactDate(bad), isNull, reason: '$bad');
      }
    });

    testWidgets('an invalid day shows the error and keeps the picker open', (
      tester,
    ) async {
      final results = <Object?>[];
      await _pump(tester, TargetPlatform.linux, _date, results);
      await tester.enterText(find.byType(TextField), '31/02/2026');
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.byType(DatePickerDialog), findsOneWidget);
      expect(results, isEmpty);
    });

    testWidgets('range: both fields are day first', (tester) async {
      final results = <Object?>[];
      await _pump(tester, TargetPlatform.linux, _range, results);
      expect(find.text('15/06/2026'), findsOneWidget);
      expect(find.text('20/06/2026'), findsOneWidget);
    });
  });

  group('time', () {
    testWidgets('Android: the dial', (tester) async {
      final results = <Object?>[];
      await _pump(tester, TargetPlatform.android, _time, results);
      expect(
        tester
            .widget<TimePickerDialog>(find.byType(TimePickerDialog))
            .initialEntryMode,
        TimePickerEntryMode.dial,
      );
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(results, [const TimeOfDay(hour: 9, minute: 30)]);
    });

    testWidgets('Windows: typed entry', (tester) async {
      final results = <Object?>[];
      await _pump(tester, TargetPlatform.windows, _time, results);
      expect(
        tester
            .widget<TimePickerDialog>(find.byType(TimePickerDialog))
            .initialEntryMode,
        TimePickerEntryMode.input,
      );
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(results, [const TimeOfDay(hour: 9, minute: 30)]);
    });

    testWidgets('iOS: a time wheel; Done returns the same TimeOfDay', (
      tester,
    ) async {
      final results = <Object?>[];
      await _pump(tester, TargetPlatform.iOS, _time, results);
      expect(
        tester
            .widget<CupertinoDatePicker>(find.byType(CupertinoDatePicker))
            .mode,
        CupertinoDatePickerMode.time,
      );
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(results, [const TimeOfDay(hour: 9, minute: 30)]);
    });
  });

  group('range', () {
    testWidgets('Linux: typed entry; Save returns the range', (tester) async {
      final results = <Object?>[];
      await _pump(tester, TargetPlatform.linux, _range, results);
      expect(find.byType(TextField), findsNWidgets(2));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(results, [
        DateTimeRange(start: _initial, end: DateTime(2026, 6, 20)),
      ]);
    });

    testWidgets('Android: the calendar', (tester) async {
      final results = <Object?>[];
      await _pump(tester, TargetPlatform.android, _range, results);
      expect(find.byType(TextField), findsNothing);
    });
  });
}
