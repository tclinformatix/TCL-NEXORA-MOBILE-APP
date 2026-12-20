import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/theme/breakpoints.dart';

import '../helpers/form_factors.dart';

void main() {
  test('window classes change at 600, 840 and 1200', () {
    expect(WindowClass.of(0), WindowClass.compact);
    expect(WindowClass.of(599.9), WindowClass.compact);
    expect(WindowClass.of(600), WindowClass.medium);
    expect(WindowClass.of(839.9), WindowClass.medium);
    expect(WindowClass.of(840), WindowClass.expanded);
    expect(WindowClass.of(1199.9), WindowClass.expanded);
    expect(WindowClass.of(1200), WindowClass.large);
    expect(WindowClass.of(3840), WindowClass.large);
  });

  test('classes compare by width', () {
    expect(WindowClass.large >= WindowClass.medium, isTrue);
    expect(WindowClass.compact >= WindowClass.medium, isFalse);
    expect(WindowClass.medium < WindowClass.expanded, isTrue);
  });

  const expected = {
    FormFactor.phone: (WindowClass.compact, false),
    FormFactor.tablet: (WindowClass.medium, true),
    FormFactor.narrowDesktop: (WindowClass.medium, true),
    FormFactor.desktop: (WindowClass.large, true),
  };

  for (final MapEntry(key: factor, value: (windowClass, wide))
      in expected.entries) {
    testWidgets('${factor.name} is ${windowClass.name}', (tester) async {
      factor.apply(tester);
      late BuildContext context;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (c) {
              context = c;
              return const SizedBox();
            },
          ),
        ),
      );
      expect(context.windowClass, windowClass);
      expect(context.isWideLayout, wide);
      expect(context.isCompact, !wide);
    });
  }
}
