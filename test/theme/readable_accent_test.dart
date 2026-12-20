import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/theme/readable_accent.dart';

Future<Color> _resolve(
  WidgetTester tester,
  Brightness brightness,
  Color c,
) async {
  late Color out;
  await tester.pumpWidget(
    // A plain Theme: MaterialApp would animate between the two pumps.
    Theme(
      data: ThemeData(brightness: brightness),
      child: Builder(
        builder: (context) {
          out = readableAccent(context, c);
          return const SizedBox();
        },
      ),
    ),
  );
  return out;
}

void main() {
  testWidgets('dark theme lifts the accents too dark to read', (tester) async {
    expect(
      await _resolve(tester, Brightness.dark, Colors.indigo),
      Colors.indigo.shade300,
    );
    expect(
      await _resolve(tester, Brightness.dark, Colors.deepPurple),
      Colors.deepPurple.shade300,
    );
    expect(
      await _resolve(tester, Brightness.dark, Colors.purple),
      Colors.purple.shade300,
    );
  });

  testWidgets('other accents, and the light theme, are left alone', (
    tester,
  ) async {
    expect(await _resolve(tester, Brightness.dark, Colors.green), Colors.green);
    expect(
      await _resolve(tester, Brightness.light, Colors.indigo),
      Colors.indigo,
    );
  });
}
