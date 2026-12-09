import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/salaryAdvance/emergency_advance_payout_models.dart';
import 'package:nexora/screens/salaryAdvance/utils/emergency_advance_payout_widgets.dart';
import 'package:nexora/screens/salaryAdvance/utils/salary_advance_headroom_widgets.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:nexora/widgets/cards/outlined_cards.dart';

import '../helpers/fake_emergency_advance_repository.dart';

EmergencyAdvanceHeadroomEvaluation _evaluation({
  List<Map<String, dynamic>> warnings = const [],
}) => EmergencyAdvanceHeadroomEvaluation.tryParse(
  headroomEvaluationJson(warnings: warnings),
)!;

const _taxWarning = {
  'code': 'TAX_UNAVAILABLE',
  'message': 'Tax could not be worked out.',
};

/// Hosts [child] the way the form modals do: a padded sliver list in a scroll
/// view, so the payslip has somewhere to scroll to.
Widget _host(ScrollController controller, Widget child) => MaterialApp(
  home: Scaffold(
    body: CustomScrollView(
      controller: controller,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.all(16),
          sliver: SliverList.list(children: [child]),
        ),
      ],
    ),
  ),
);

Future<ScrollController> _pump(
  WidgetTester tester,
  Widget child, {
  double height = 1400,
}) async {
  tester.view.physicalSize = Size(400, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final controller = ScrollController();
  addTearDown(controller.dispose);
  await tester.pumpWidget(_host(controller, child));
  return controller;
}

Widget _card(EmergencyAdvanceHeadroomEvaluation evaluation) =>
    EmergencyAdvanceHeadroomCard(
      evaluation: evaluation,
      periodName: 'November 2026',
      amount: 5000,
    );

OutlinedInfoCard _note(WidgetTester tester, String message) =>
    tester.widget<OutlinedInfoCard>(
      find.byWidgetPredicate(
        (widget) => widget is OutlinedInfoCard && widget.message == message,
      ),
    );

void main() {
  testWidgets('assumptions are teal cards and warnings amber ones', (
    tester,
  ) async {
    await _pump(tester, _card(_evaluation(warnings: [_taxWarning])));

    expect(_note(tester, 'Mess fooding estimated.').color, Colors.teal);
    // Darker in light mode, where plain amber text is hard to read.
    expect(
      _note(tester, 'Tax could not be worked out.').color,
      Colors.amber.shade800,
    );
  });

  testWidgets('warnings keep the plain amber in dark mode', (tester) async {
    tester.view.physicalSize = const Size(400, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: _card(_evaluation(warnings: [_taxWarning])),
          ),
        ),
      ),
    );

    expect(_note(tester, 'Tax could not be worked out.').color, Colors.amber);
  });

  testWidgets('with nothing assumed or warned there are no note cards', (
    tester,
  ) async {
    final evaluation = EmergencyAdvanceHeadroomEvaluation.tryParse({
      ...headroomEvaluationJson(),
      'projection': {
        'assumptions': <dynamic>[],
        'warnings': <dynamic>[],
        'breakdown': projectedBreakdownJson(),
      },
    })!;
    await _pump(tester, _card(evaluation));

    expect(find.byType(OutlinedInfoCard), findsNothing);
  });

  testWidgets('the projected payslip opens under the card and closes again', (
    tester,
  ) async {
    await _pump(tester, _card(_evaluation()));

    expect(find.text('Projected payslip'), findsNothing);
    await tester.tap(find.text('See the projected payslip'));
    await tester.pumpAndSettle();

    expect(find.text('Hide projected payslip'), findsOneWidget);
    expect(find.text('Projected payslip'), findsOneWidget);
    expect(find.text('Estimate'), findsOneWidget);
    expect(
      find.text("How November 2026's net pay was projected"),
      findsOneWidget,
    );
    // The payslip sits below the card's own content.
    expect(
      tester.getTopLeft(find.text('Projected payslip')).dy,
      greaterThan(tester.getTopLeft(find.text('Hide projected payslip')).dy),
    );

    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Projected payslip'), findsNothing);
    expect(find.text('See the projected payslip'), findsOneWidget);
  });

  testWidgets('opening the payslip scrolls it into view', (tester) async {
    final controller = await _pump(tester, _card(_evaluation()), height: 800);
    expect(controller.offset, 0);

    await tester.tap(find.text('See the projected payslip'));
    await tester.pumpAndSettle();

    expect(controller.offset, greaterThan(100));
    final title = tester.getTopLeft(
      find.text("How November 2026's net pay was projected"),
    );
    expect(title.dy, lessThan(120));
  });

  testWidgets('a projection without a payslip offers none', (tester) async {
    final evaluation = EmergencyAdvanceHeadroomEvaluation.tryParse({
      ...headroomEvaluationJson(),
      'projection': {'assumptions': <dynamic>[], 'warnings': <dynamic>[]},
    })!;
    await _pump(tester, _card(evaluation));

    expect(find.text('See the projected payslip'), findsNothing);
  });

  testWidgets('the panel keeps the payslip open while it re-projects', (
    tester,
  ) async {
    Widget panel(DataUiStatus status) => SalaryAdvanceHeadroomPanel(
      status: status,
      error: null,
      evaluation: status == DataUiStatus.loaded ? _evaluation() : null,
      periodName: 'November 2026',
      amount: 0,
      onRetry: () {},
    );

    final controller = await _pump(tester, panel(DataUiStatus.loaded));
    await tester.tap(find.text('See the projected payslip'));
    await tester.pumpAndSettle();
    expect(find.text('Projected payslip'), findsOneWidget);

    // HR changes a loan installment: the slot shows a spinner meanwhile.
    await tester.pumpWidget(_host(controller, panel(DataUiStatus.loading)));
    expect(find.text('Projected payslip'), findsNothing);

    await tester.pumpWidget(_host(controller, panel(DataUiStatus.loaded)));
    await tester.pumpAndSettle();
    expect(find.text('Projected payslip'), findsOneWidget);
  });
}
