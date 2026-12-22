import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/theme/app_theme.dart';

/// A text link such as "Reset password?": tappable over 48 dp on touch
/// screens, compact on desktops (2.11 accessibility). The desktop half is
/// touch_targets_desktop_test.dart: the app theme is built once per test
/// isolate, for the platform it first runs on.
Future<Size> linkSize(WidgetTester tester, TargetPlatform platform) async {
  debugDefaultTargetPlatformOverride = platform;
  addTearDown(() => debugDefaultTargetPlatformOverride = null);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(
        body: Center(
          child: TextButton(onPressed: () {}, child: const Text('Go')),
        ),
      ),
    ),
  );
  return tester.getSize(find.byType(TextButton));
}

void main() {
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('a text button is a 48 dp target on ${platform.name}', (
      tester,
    ) async {
      final size = await linkSize(tester, platform);
      expect(size.height, greaterThanOrEqualTo(48));
      expect(size.width, greaterThanOrEqualTo(48));
    });
  }

  test('label text is at least 11 (labelSmall) and 12 (labelMedium)', () {
    for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
      expect(theme.textTheme.labelSmall!.fontSize, greaterThanOrEqualTo(11));
      expect(theme.textTheme.labelMedium!.fontSize, greaterThanOrEqualTo(12));
    }
  });
}
