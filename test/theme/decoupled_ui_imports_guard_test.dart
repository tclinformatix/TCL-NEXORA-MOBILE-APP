import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/theme/app_theme.dart';

/// The app themes through material_ui. The framework's own
/// flutter/cupertino.dart and flutter/material.dart do not see that theme:
/// a CupertinoSlidingSegmentedControl imported from flutter/cupertino stays
/// light in dark mode (white thumb, unreadable label).
void main() {
  test('lib never imports the framework Material or Cupertino library', () {
    final offenders = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final src = f.readAsStringSync();
      if (src.contains("package:flutter/cupertino.dart") ||
          src.contains("package:flutter/material.dart")) {
        offenders.add(f.path);
      }
    }
    expect(offenders, isEmpty);
  });

  testWidgets('segmented control thumb follows the dark theme', (tester) async {
    Brightness? seen;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.dark,
      home: Scaffold(
        body: Builder(builder: (context) {
          seen = CupertinoTheme.brightnessOf(context);
          return CupertinoSlidingSegmentedControl<int>(
            groupValue: 0,
            onValueChanged: (_) {},
            children: const {0: Text('Analytics'), 1: Text('Integrity')},
          );
        }),
      ),
    ));
    expect(seen, Brightness.dark);
  });
}
