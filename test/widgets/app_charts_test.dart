import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:nexora/widgets/charts/app_charts.dart';

Widget _host(Widget child) {
  return MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: Center(child: SizedBox(width: 680, child: child)),
      ),
    ),
  );
}

void main() {
  testWidgets('ranked bar chart applies order and item limit', (tester) async {
    await tester.pumpWidget(
      _host(
        const AppBarChart(
          fallbackColor: Colors.red,
          dataOrder: ChartDataOrder.highestFirst,
          itemLimit: 2,
          swapAxes: true,
          data: [
            ChartDataPoint(name: 'Lowest', value: 1),
            ChartDataPoint(name: 'Highest', value: 9),
            ChartDataPoint(name: 'Middle', value: 5),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Highest'), findsOneWidget);
    expect(find.text('Middle'), findsOneWidget);
    expect(find.text('Lowest'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('all reusable chart types render common data', (tester) async {
    const data = [
      ChartDataPoint(name: 'A very long category label', value: 12),
      ChartDataPoint(name: 'Second category', value: 8, color: Colors.green),
      ChartDataPoint(name: 'Third category', value: 4, color: Colors.amber),
    ];

    await tester.pumpWidget(
      _host(
        const Column(
          children: [
            AppBarChart(data: data, fallbackColor: Colors.blue),
            AppStackedBarChart(
              data: data,
              fallbackColor: Colors.blue,
              showLegend: true,
            ),
            AppDonutChart(data: data, fallbackColor: Colors.blue),
            AppTrendChart(
              data: data,
              fallbackColor: Colors.teal,
              swapAxes: true,
              yAxisLabelRotation: ChartXAxisLabelRotation.vertical,
              tooltipData: {
                'Second category': {'Target': 10},
              },
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AppBarChart), findsOneWidget);
    expect(find.byType(AppStackedBarChart), findsOneWidget);
    expect(find.byType(AppDonutChart), findsOneWidget);
    expect(find.byType(AppTrendChart), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('bar chart supports independent y-axis label rotation', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const AppBarChart(
          data: [
            ChartDataPoint(name: 'Large value', value: 123456789),
            ChartDataPoint(name: 'Another value', value: 987654321),
          ],
          fallbackColor: Colors.blue,
          yAxisLabelRotation: ChartXAxisLabelRotation.vertical,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(RotatedBox), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('trend chart derives value interval from its resolved range', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const AppTrendChart(
          data: [
            ChartDataPoint(name: 'First', value: 24),
            ChartDataPoint(name: 'Second', value: 86),
          ],
          fallbackColor: Colors.teal,
          minValue: 20,
          maxValue: 90,
        ),
      ),
    );

    final lineChart = tester.widget<LineChart>(find.byType(LineChart));
    expect(lineChart.data.gridData.horizontalInterval, 7);
    expect(lineChart.data.titlesData.leftTitles.sideTitles.interval, 7);
  });
}
