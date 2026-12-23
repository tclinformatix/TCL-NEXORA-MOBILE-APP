import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/theme/app_status_colors.dart';
import 'package:nexora/theme/app_theme.dart';

/// Every accent the app draws text in today (counted 2026-12-23).
final _inUse = <String, Color>{
  'green': Colors.green,
  'green.shade700': Colors.green.shade700,
  'green.shade400': Colors.green.shade400,
  'blueGrey': Colors.blueGrey,
  'orange': Colors.orange,
  'orange.shade800': Colors.orange.shade800,
  'grey': Colors.grey,
  'grey.shade600': Colors.grey.shade600,
  'grey.shade800': Colors.grey.shade800,
  'teal': Colors.teal,
  'blue': Colors.blue,
  'indigo': Colors.indigo,
  'amber': Colors.amber,
  'amber.shade800': Colors.amber.shade800,
  'deepPurple': Colors.deepPurple,
  'red': Colors.red,
  'cyan': Colors.cyan,
  'cyan.shade700': Colors.cyan.shade700,
  'deepOrange': Colors.deepOrange,
  'purple': Colors.purple,
  'lightBlue': Colors.lightBlue,
  'orangeAccent': Colors.orangeAccent,
  'redAccent': Colors.redAccent,
  'blueAccent': Colors.blueAccent,
  'brown': Colors.brown,
  'yellow': Colors.yellow,
  'pink': Colors.pink,
  'lime': Colors.lime,
  'black': Colors.black,
  'primary': AppTheme.primaryColor,
  'danger': AppTheme.dangerColor,
  'secondary': AppTheme.secondaryColor,
};

void main() {
  test('every AccentHue is one of the accents checked below', () {
    for (final hue in AccentHue.values) {
      expect(
        _inUse[hue.name],
        AppStatusColors.hue(hue),
        reason: '${hue.name} must be in _inUse so its contrast is tested',
      );
    }
  });

  for (final palette in [AppStatusColors.light, AppStatusColors.dark]) {
    final name = palette.brightness.name;

    group('$name theme', () {
      test('every tone reads on every surface and on its own fill', () {
        for (final tone in StatusTone.values) {
          final text = palette.text(tone);
          for (final s in palette.surfaces) {
            expect(
              contrastRatio(text, s),
              greaterThanOrEqualTo(4.5),
              reason: '$tone on $s',
            );
            final fill = Color.alphaBlend(palette.fill(tone), s);
            expect(
              contrastRatio(text, fill),
              greaterThanOrEqualTo(4.5),
              reason: '$tone on its fill over $s',
            );
          }
        }
      });

      test('readable() reaches 4.5:1 for every accent in use', () {
        for (final MapEntry(:key, :value) in _inUse.entries) {
          final c = palette.readable(value);
          for (final s in palette.surfaces) {
            expect(
              contrastRatio(c, s),
              greaterThanOrEqualTo(4.5),
              reason: '$key on $s',
            );
            expect(
              contrastRatio(c, Color.alphaBlend(palette.tint(c), s)),
              greaterThanOrEqualTo(4.5),
              reason: '$key on its tint over $s',
            );
          }
        }
      });

      test('readable() keeps the hue, so categories stay apart', () {
        for (final MapEntry(:key, :value) in _inUse.entries) {
          final before = HSLColor.fromColor(value);
          if (before.saturation < 0.1) continue; // greys have no hue
          final after = HSLColor.fromColor(palette.readable(value));
          expect((after.hue - before.hue).abs(), lessThan(3), reason: key);
        }
        expect(
          palette.readable(Colors.green),
          isNot(palette.readable(Colors.teal)),
        );
        expect(
          palette.readable(Colors.orange),
          isNot(palette.readable(Colors.amber)),
        );
      });

      test('readable() leaves an already-readable colour alone', () {
        final ok = name == 'light'
            ? Colors.green.shade900
            : Colors.green.shade200;
        expect(palette.readable(ok), ok);
      });

      test('series: 8 distinct colours, each 3:1 on every surface', () {
        final series = palette.series;
        expect(series, hasLength(8));
        expect(series.toSet(), hasLength(8));
        for (final c in series) {
          for (final s in palette.surfaces) {
            expect(contrastRatio(c, s), greaterThanOrEqualTo(3.0));
          }
        }
      });

      test('solidBackground() gives white text 4.5:1', () {
        for (final MapEntry(:key, :value) in _inUse.entries) {
          expect(
            contrastRatio(Colors.white, palette.solidBackground(value)),
            greaterThanOrEqualTo(4.5),
            reason: key,
          );
        }
      });
    });
  }

  testWidgets('the app themes carry the extension; plain themes fall back', (
    tester,
  ) async {
    final seen = <AppStatusColors>[];
    for (final theme in [
      AppTheme.lightTheme,
      AppTheme.darkTheme,
      ThemeData(brightness: Brightness.dark),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          themeAnimationDuration: Duration.zero,
          home: Builder(
            builder: (context) {
              seen.add(context.statusColors);
              return const SizedBox();
            },
          ),
        ),
      );
    }
    expect(seen, [
      AppStatusColors.light,
      AppStatusColors.dark,
      AppStatusColors.dark,
    ]);
  });
}
