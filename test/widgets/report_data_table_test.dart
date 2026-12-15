import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/reports/report_models.dart';
import 'package:nexora/widgets/reports/report_data_table.dart';

void main() {
  testWidgets('renders grouped rows, serials, shares and computed totals', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ReportDataTable(
            serial: true,
            shareColumn: 'days',
            totals: {'days': 'sum'},
            columns: [
              ReportColumn(
                key: 'name',
                label: 'Employee',
                format: 'text',
                align: 'left',
              ),
              ReportColumn(
                key: 'days',
                label: 'Days',
                format: 'int',
                align: 'right',
              ),
            ],
            rows: [
              {
                '__kind__': '__group__',
                '__label__': 'TCL10001 — Tanvir Ahmed',
                '__meta__': {'department': 'HR'},
              },
              {'name': 'Casual Leave', 'days': 2},
              {'name': 'Medical Leave', 'days': 2},
              {
                '__kind__': '__subtotal__',
                '__label__': 'Total — TCL10001',
                'days': 4,
              },
            ],
          ),
        ),
      ),
    );

    expect(find.textContaining('TCL10001 — Tanvir Ahmed'), findsOneWidget);
    expect(find.text('Casual Leave'), findsOneWidget);
    expect(find.text('50.0%'), findsNWidgets(2));
    expect(find.text('Total'), findsOneWidget);
    expect(find.text('4'), findsWidgets);
  });

  testWidgets('a total the server worked out itself is shown as it is', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ReportDataTable(
            totals: {'rate': 91.5},
            columns: [
              ReportColumn(
                key: 'name',
                label: 'Employee',
                format: 'text',
                align: 'left',
              ),
              ReportColumn(
                key: 'rate',
                label: 'Rate',
                format: 'percent',
                align: 'right',
              ),
            ],
            rows: [
              {'name': 'A', 'rate': 83},
              {'name': 'B', 'rate': 100},
            ],
          ),
        ),
      ),
    );

    expect(find.text('91.5%'), findsOneWidget);
  });
}
