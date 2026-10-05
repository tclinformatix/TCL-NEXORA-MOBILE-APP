import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/leaveManagement/signatory_layer_models.dart';
import 'package:nexora/screens/leaveManagement/utils/signatory_layer_step_breadcrumb.dart';
import 'package:nexora/theme/app_theme.dart';

Future<List<SignatoryLayerStep>> _pump(
  WidgetTester tester, {
  required SignatoryLayerStep current,
  Map<SignatoryLayerStep, String> labels = const {},
}) async {
  final taps = <SignatoryLayerStep>[];
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(
        body: SignatoryLayerStepBreadcrumb(
          currentStep: current,
          labelFor: (step) => labels[step] ?? step.label,
          onStepTap: taps.add,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return taps;
}

void main() {
  testWidgets('shows every step from the start with default labels', (
    tester,
  ) async {
    await _pump(tester, current: SignatoryLayerStep.company);

    for (final step in SignatoryLayerStep.values) {
      expect(find.text(step.label), findsOneWidget);
    }
  });

  testWidgets('a step is labelled with what was picked in it', (tester) async {
    await _pump(
      tester,
      current: SignatoryLayerStep.leaveType,
      labels: {
        SignatoryLayerStep.company: 'Tanvir Constructions Limited',
        SignatoryLayerStep.location: 'Head Office',
      },
    );

    expect(find.text('Tanvir Constructions Limited'), findsOneWidget);
    expect(find.text('Head Office'), findsOneWidget);
    expect(find.text('Company'), findsNothing);
    expect(find.text('Leave Type'), findsOneWidget);
  });

  testWidgets('only earlier steps respond to taps', (tester) async {
    final taps = await _pump(tester, current: SignatoryLayerStep.leaveType);

    await tester.tap(find.text('Leave Type')); // current
    await tester.tap(find.text('Signatory Layers')); // upcoming
    await tester.pump();
    expect(taps, isEmpty);

    await tester.tap(find.text('Location'));
    await tester.tap(find.text('Company'));
    await tester.pump();
    expect(taps, [SignatoryLayerStep.location, SignatoryLayerStep.company]);
  });

  testWidgets('a long name is ellipsized instead of overflowing', (
    tester,
  ) async {
    await _pump(
      tester,
      current: SignatoryLayerStep.location,
      labels: {
        SignatoryLayerStep.company:
            'A Very Long Company Name That Keeps Going And Going Limited',
      },
    );

    expect(tester.takeException(), isNull);
  });
}
