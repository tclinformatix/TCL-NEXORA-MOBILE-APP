import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/feature_models.dart';
import 'package:nexora/routes/app_navigation.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/utils/api_endpoints.dart';

import '../../integration_test/flows/app_flows.dart';
import '../helpers/fake_server.dart';

const _repayments = [
  {
    'id': 1,
    'loan_id': 9,
    'source': 'PAYROLL',
    'source_label': 'Payroll',
    'balance_after': '45000.00',
    'employee_id': 'TCL-0001',
    'employee_full_name': 'Rahim Uddin',
    'employee_department': 'Engineering',
    'employee_designation': 'Site Engineer',
    'loan_type_name': 'House Loan',
    'pay_period_name': 'November 2026',
    'repayment_date': '2026-11-30',
    'amount_paid': '5000.00',
    'principal_amount': '4500.00',
    'interest_amount': '500.00',
    'remarks': 'Payroll',
  },
  {
    'id': 2,
    'employee_id': 'TCL-0002',
    'employee_full_name': 'Karim Ahmed',
    'loan_type_name': 'Car Loan',
    'repayment_date': '2026-10-31',
    'amount_paid': '1500.50',
    'source': 'SETTLEMENT',
    'source_label': 'Settlement',
    'settlement_id': 5,
  },
];

Map<String, dynamic> _pageOf(
  List<Object?> results,
  RecordedRequest r, {
  int totalPages = 1,
}) => {
  'count': results.length,
  'total_pages': totalPages,
  'current_page': int.parse(r.uri.queryParameters['page']!),
  'page_size': int.parse(r.uri.queryParameters['page_size']!),
  'results': results,
};

const _run = {
  'id': 7,
  'run_name': 'Nov 2026 Run',
  'company_name': 'Tanvir Constructions',
  'pay_period_name': 'November 2026',
  'status': 'APPROVED',
  'status_display': 'Approved',
  'total_employees': 2,
  'total_net_pay': '90000.00',
};

const _records = [
  {
    'id': 70,
    'employee_id_display': 'TCL-0001',
    'employee_name': 'Rahim Uddin',
    'employee_designation': 'Site Engineer',
    'employee_department': 'Engineering',
    'employee_payroll_location': 'Dhaka',
    'gross_salary': '60000.00',
    'total_deductions': '10000.00',
    'loan_deductions': '5000.00',
    'net_salary': '50000.00',
    'outstanding_amount': '20000.00',
    'amount_paid': '30000.00',
    'remarks': 'Late joining',
  },
  {
    'id': 71,
    'employee_id_display': 'TCL-0002',
    'employee_name': 'Karim Ahmed',
    'net_salary': '40000.00',
    'is_paid': true,
  },
  {
    'id': 72,
    'employee_id_display': 'TCL-0003',
    'employee_name': 'Salma Khatun',
    'net_salary': '0',
  },
];

/// Pages, searches and adds up [_repayments] as the server does.
void _ledger(FakeServer s, [List<Map<String, Object>> rows = _repayments]) {
  List<Map<String, Object>> matching(RecordedRequest r) {
    final search = (r.uri.queryParameters['search'] ?? '').toLowerCase();
    return [
      for (final row in rows)
        if ('${row['employee_full_name']} ${row['loan_type_name']}'
            .toLowerCase()
            .contains(search))
          row,
    ];
  }

  s
    ..on(
      'GET',
      ApiEndpoints.loanRepaymentsBrowse,
      (r) => FakeResponse(200, _pageOf(matching(r), r)),
    )
    ..on(
      'GET',
      ApiEndpoints.loanRepaymentsSummary,
      (r) => FakeResponse(200, {
        'repayments': {
          'amount':
              '${matching(r).fold<double>(0, (sum, row) => sum + double.parse(row['amount_paid']! as String))}',
        },
      }),
    );
}

void _deny(FakeServer s) => s.on(
  'POST',
  ApiEndpoints.checkBulkPermissions,
  (r) => FakeResponse(200, {
    'results': [
      for (final c in ((r.body as Map)['checks'] as List).cast<Map>())
        {
          'feature': c['feature_name'],
          'action': c['action_name'],
          'has_permission': false,
        },
    ],
  }),
);

Future<void> _open(WidgetTester tester, String route) async {
  AppNavigation.switchTo(route);
  await settle(tester);
}

Future<void> _search(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField).hitTestable().first, text);
  await tester.pump(const Duration(seconds: 1));
  await settle(tester);
}

/// The request the page sent last to [suffix].
RecordedRequest _last(FakeServer s, String suffix) =>
    s.requests.lastWhere((r) => r.path.endsWith(suffix));

void main() {
  test('every entry of the drawer opens a page', () {
    final dead = [
      for (final group in featurePriorities.entries)
        for (final child
            in ((group.value['children'] as Map?) ?? const {}).keys)
          if (!AppRoutes.routes.containsKey(
            AppRoutes.resolveRoute(group.key, child as String),
          ))
            '${group.key}/$child',
    ];
    expect(dead, isEmpty);
  });

  group('Loan Repayments', () {
    testWidgets('lists, totals, searches and shows a repayment', (
      tester,
    ) async {
      await startApp(tester, signedIn: true, configure: _ledger);
      await _open(tester, AppRoutes.loanRepayments);
      expect(find.text('2 repayments  •  6,500.50 collected'), findsOneWidget);

      await _search(tester, 'house');
      expect(find.text('1 repayment  •  5,000.00 collected'), findsOneWidget);
      expect(find.textContaining('Karim Ahmed'), findsNothing);

      await tester.tap(find.text('Rahim Uddin (TCL-0001)'));
      await settle(tester);
      expect(find.text('4,500.00'), findsOneWidget);
      expect(find.text('500.00'), findsOneWidget);
      expect(find.text('45,000.00'), findsOneWidget);
      expect(find.text('Open Settlement'), findsNothing);
      Navigator.of(tester.element(find.text('Principal'))).pop();
      await settle(tester);

      await _search(tester, 'nobody');
      expect(find.text('No Results Found'), findsOneWidget);
    });

    testWidgets('a repayment from a settlement leads to it', (tester) async {
      final s = await startApp(tester, signedIn: true, configure: _ledger);
      await _open(tester, AppRoutes.loanRepayments);
      expect(find.textContaining('Settlement'), findsOneWidget);
      await tester.tap(find.text('Karim Ahmed (TCL-0002)'));
      await settle(tester);
      await tester.tap(find.text('Open Settlement'));
      await settle(tester);
      expect(
        s.requests.any(
          (r) => r.path.endsWith(ApiEndpoints.loanSettlementDetails('5')),
        ),
        isTrue,
      );
    });

    testWidgets('says so when there are none', (tester) async {
      await startApp(
        tester,
        signedIn: true,
        configure: (s) => _ledger(s, const []),
      );
      await _open(tester, AppRoutes.loanRepayments);
      expect(find.text('No Repayments Yet'), findsOneWidget);
    });

    testWidgets("shows the server's refusal, and Retry loads it", (
      tester,
    ) async {
      var refuse = true;
      await startApp(
        tester,
        signedIn: true,
        configure: (s) {
          _ledger(s);
          s.handle(
            (r) => refuse && r.path.endsWith(ApiEndpoints.loanRepaymentsBrowse)
                ? const FakeResponse(400, {'message': 'Ledger closed'})
                : null,
          );
        },
      );
      await _open(tester, AppRoutes.loanRepayments);
      expect(find.text('Ledger closed'), findsOneWidget);
      refuse = false;
      await tester.tap(find.text('Retry'));
      await settle(tester);
      expect(find.text('Rahim Uddin (TCL-0001)'), findsOneWidget);
    });

    testWidgets('asks the server nothing without permission', (tester) async {
      final s = await startApp(tester, signedIn: true, configure: _deny);
      await _open(tester, AppRoutes.loanRepayments);
      expect(
        s.requests.where(
          (r) => r.path.endsWith(ApiEndpoints.loanRepaymentsBrowse),
        ),
        isEmpty,
      );
    });
  });

  group('Payroll Record Management', () {
    void data(FakeServer s) => s
      ..on(
        'GET',
        ApiEndpoints.payrollRunFetchAll,
        (r) => FakeResponse(200, _pageOf([_run], r, totalPages: 2)),
      )
      ..on(
        'GET',
        ApiEndpoints.payrollRecordsFetchAll,
        (r) => FakeResponse(200, {
          ..._pageOf(_records, r),
          'totals': {
            'gross_salary': '100000.00',
            'total_deductions': '10000.00',
            'net_salary': '90000.00',
          },
        }),
      );

    testWidgets("opens a run's records and one employee's pay", (tester) async {
      final s = await startApp(tester, signedIn: true, configure: data);
      await _open(tester, AppRoutes.payrollRecords);
      await _search(tester, 'Nov');
      expect(
        _last(s, ApiEndpoints.payrollRunFetchAll).uri.queryParameters['search'],
        'Nov',
      );

      await tester.tap(find.text('Nov 2026 Run'));
      await settle(tester);
      expect(
        _last(s, ApiEndpoints.payrollRecordsFetchAll).uri.queryParameters,
        containsPair('payroll_run_id', '7'),
      );
      expect(find.textContaining('Net 90,000.00'), findsOneWidget);
      expect(find.textContaining('Part paid'), findsOneWidget);
      expect(find.text('Paid'), findsOneWidget);
      expect(find.text('Unpaid'), findsOneWidget);

      await tester.tap(find.text('Rahim Uddin (TCL-0001)'));
      await settle(tester);
      expect(find.text('20,000.00'), findsOneWidget);
      expect(find.text('Late joining'), findsOneWidget);
    });

    testWidgets('a short first page brings the next one', (tester) async {
      final s = await startApp(tester, signedIn: true, configure: data);
      await _open(tester, AppRoutes.payrollRecords);
      expect(
        _last(s, ApiEndpoints.payrollRunFetchAll).uri.queryParameters['page'],
        '2',
      );
    });

    testWidgets('shows refusals on both pages, and Retry loads them', (
      tester,
    ) async {
      var refuse = true;
      await startApp(
        tester,
        signedIn: true,
        configure: (s) {
          data(s);
          s.handle(
            (r) =>
                refuse &&
                    (r.path.endsWith('payroll-runs/fetch-all/') ||
                        r.path.endsWith('payroll-records/fetch-all/'))
                ? const FakeResponse(403, {'detail': 'Not yours'})
                : null,
          );
        },
      );
      await _open(tester, AppRoutes.payrollRecords);
      expect(find.text('Not yours'), findsOneWidget);
      refuse = false;
      await tester.tap(find.text('Retry'));
      await settle(tester);
      refuse = true;
      await tester.tap(find.text('Nov 2026 Run'));
      await settle(tester);
      expect(find.text('Could not load the payroll records'), findsOneWidget);
      refuse = false;
      await tester.tap(find.text('Retry'));
      await settle(tester);
      expect(find.text('Karim Ahmed (TCL-0002)'), findsOneWidget);
    });

    testWidgets('says so when there is nothing', (tester) async {
      await startApp(
        tester,
        signedIn: true,
        configure: (s) => s.on(
          'GET',
          ApiEndpoints.payrollRunFetchAll,
          (r) => FakeResponse(200, _pageOf([], r)),
        ),
      );
      await _open(tester, AppRoutes.payrollRecords);
      expect(find.text('No Payroll Runs'), findsOneWidget);
    });

    testWidgets('asks the server nothing without permission', (tester) async {
      final s = await startApp(tester, signedIn: true, configure: _deny);
      await _open(tester, AppRoutes.payrollRecords);
      expect(
        s.requests.where(
          (r) => r.path.endsWith(ApiEndpoints.payrollRunFetchAll),
        ),
        isEmpty,
      );
    });
  });
}
