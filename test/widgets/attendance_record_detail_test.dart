import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/attendance/attendance_records_models.dart';
import 'package:nexora/providers/attendanceProviders/employee_report_source.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/attendance/attendance_records_screen.dart';
import 'package:nexora/screens/attendance/modals/attendance_record_detail_modal.dart';
import 'package:nexora/screens/attendance/modals/employee_report_modals.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/utils/api_exception.dart';

const _pending = {
  'leave_details': {
    'applied_for_leave': true,
    'link':
        'https://hrm.test/leave-management/employee-leave-management/41?company=7',
  },
  'regularization_details': {
    'applied_for_regularization': true,
    'link': 'https://hrm.test/attendance/employee-regularization/52?company=7',
  },
};

AttendanceRecordListItemModel _record([
  Map<String, dynamic> extra = const {},
]) => AttendanceRecordListItemModel.fromJson({
  'id': 9,
  'employee': 'E-1',
  'employee_name': 'Ayesha Rahman',
  'date': '2026-11-10',
  'status': 'present',
  'workhours': '8.00',
  ...extra,
});

/// The pages a chip pushed, as (route, id).
final List<(String?, Object?)> _pushed = [];

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(420, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  _pushed.clear();
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(body: child),
      onGenerateRoute: (settings) {
        _pushed.add((settings.name, settings.arguments));
        return MaterialPageRoute<void>(builder: (_) => const Scaffold());
      },
    ),
  );
  await tester.pumpAndSettle();
}

Widget _card(
  AttendanceRecordListItemModel item, {
  bool canExport = false,
  bool canAudit = false,
  VoidCallback? onTap,
}) => AttendanceRecordCard(
  item: item,
  statusChoices: const {'present': 'Present'},
  methodChoices: const {},
  hasAuditViewPermission: canAudit,
  onViewHistory: () {},
  hasExcelExportPermission: false,
  hasPdfExportPermission: canExport,
  onOpenEmployeeReport: () {},
  onTap: onTap,
);

class _ReportSource extends ChangeNotifier implements EmployeeReportSource {
  @override
  Future<EmployeeDailyReportModel> fetchDailyReport({
    required int companyId,
    required String employeeId,
    required DateTime date,
  }) async => EmployeeDailyReportModel.fromJson({
    'report_date': {'date': '2026-11-10', 'weekday': 'Tuesday'},
    'attendance_data': {'status': 'PRESENT', ..._pending},
    'punch_details': {
      'all_punch_times': [
        {'time': '09:01:00', 'location': 'Gate', 'terminal': 'T1'},
        {'time': '18:02:00', 'location': 'Gate', 'terminal': 'T1'},
      ],
      'total_punches': 2,
      'punch_fetch_error': null,
    },
  });

  @override
  Future<EmployeePeriodReportModel> fetchPeriodReport({
    required int companyId,
    required String employeeId,
    required DateTime date,
    required bool monthly,
  }) async => EmployeePeriodReportModel.fromJson({
    'report_period': {'week_start': '2026-11-04', 'week_end': '2026-11-10'},
    'daily_attendance': [
      {'date': '2026-11-10', 'weekday': 'Tuesday', ..._pending},
    ],
  });

  @override
  bool get canExportPdf => false;

  @override
  bool get canExportExcel => false;

  @override
  bool get isDownloadingReport => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _subject = EmployeeReportSubject(
  employeeId: 'E-1',
  name: 'Ayesha Rahman',
);

Future<void> _expectChipsOpenTheirRequests(WidgetTester tester) async {
  await tester.tap(find.text('Applied for Leave'));
  await tester.pumpAndSettle();
  expect(_pushed.last, (AppRoutes.employeeLeaveManagementDetails, 41));
  tester.state<NavigatorState>(find.byType(Navigator)).pop();
  await tester.pumpAndSettle();

  await tester.tap(find.text('Applied for Regularization'));
  await tester.pumpAndSettle();
  expect(_pushed.last, (AppRoutes.attendanceEmployeeRegularizationDetails, 52));
}

void main() {
  group('list card', () {
    testWidgets('has a menu only when something would be in it', (
      tester,
    ) async {
      await _pump(tester, _card(_record()));
      expect(find.byType(PopupMenuButton<dynamic>), findsNothing);

      await tester.pumpWidget(const SizedBox());
      await _pump(tester, _card(_record(), canAudit: true));
      await tester.tap(find.byIcon(Icons.adaptive.more));
      await tester.pumpAndSettle();
      expect(find.text('View History'), findsOneWidget);
      expect(find.text('Employee Reports'), findsNothing);
    });

    testWidgets('a chip opens its request and the card its detail', (
      tester,
    ) async {
      var opened = 0;
      await _pump(tester, _card(_record(_pending), onTap: () => opened++));

      await _expectChipsOpenTheirRequests(tester);
      expect(opened, 0, reason: 'a chip does not also open the card');
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Ayesha Rahman'));
      expect(opened, 1);
    });

    testWidgets('marks a provisional record and a chip without a link', (
      tester,
    ) async {
      await _pump(
        tester,
        _card(
          _record({
            'data_confidence': 'provisional',
            'leave_details': {'applied_for_leave': true, 'link': ''},
          }),
        ),
      );

      expect(find.text('Provisional'), findsOneWidget);
      await tester.tap(find.text('Applied for Leave'));
      await tester.pumpAndSettle();
      expect(_pushed, isEmpty);
    });
  });

  group('reports', () {
    testWidgets('a weekly day shows its pending requests', (tester) async {
      await _pump(
        tester,
        EmployeePeriodReportModal(
          subject: _subject,
          source: _ReportSource(),
          companyId: 7,
          reportDate: DateTime(2026, 11, 10),
          monthly: false,
        ),
      );
      await tester.scrollUntilVisible(
        find.text('Applied for Leave'),
        300,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();

      await _expectChipsOpenTheirRequests(tester);
    });

    testWidgets('the daily report shows them with every punch', (tester) async {
      await _pump(
        tester,
        EmployeeDailyReportModal(
          subject: _subject,
          source: _ReportSource(),
          companyId: 7,
          reportDate: DateTime(2026, 11, 10),
        ),
      );

      expect(find.text('Applied for Leave'), findsOneWidget);
      expect(find.text('All Punch Times (2)'), findsOneWidget);
      expect(find.text('09:01:00'), findsOneWidget);
      expect(find.text('Gate • T1'), findsNWidgets(2));
    });
  });

  group('record detail', () {
    final json = {
      'id': 9,
      'diplay_notes': 'Punches:\n\n2 punch(es)',
      'manually_attendance_notes': null,
      'total_punches': 2,
      'punches': [
        {
          'time': '09:01:00 AM',
          'date_time': '10 Nov 2026 09:01:00 AM',
          'punch_state': 'Check In',
          'location': 'Gate',
          'terminal': 'T1',
        },
        {'time': '06:02:00 PM'},
      ],
      'first_check_in': '09:01:00 AM',
      'last_check_out': '06:02:00 PM',
      'shift': {
        'start_time': '09:00 AM',
        'end_time': '06:00 PM',
        'is_night_shift': false,
        'is_24_hour_shift': false,
        'source': 'default',
        'punch_window_start': '10 Nov 2026 05:00 AM',
        'punch_window_end': '11 Nov 2026 05:00 AM',
      },
    };

    testWidgets('shows the shift, the punches and the remarks', (tester) async {
      await _pump(
        tester,
        AttendanceRecordDetailModal(
          record: _record(),
          statusLabel: 'Present',
          load: () async => AttendanceRecordDetailModel.fromJson(json),
        ),
      );

      expect(find.text('Total Punches: 2'), findsOneWidget);
      expect(find.text('All Recorded Punch Logs (2)'), findsOneWidget);
      expect(find.text('Assumed'), findsOneWidget);
      expect(find.text('Start: 09:00 AM  •  End: 06:00 PM'), findsOneWidget);
      expect(
        find.text('10 Nov 2026 09:01:00 AM • Check In • Gate • T1'),
        findsOneWidget,
      );
      expect(find.text('Notes & Details'), findsOneWidget);
      expect(find.text('No manual remarks available'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a refusal says why and can be retried', (tester) async {
      var calls = 0;
      await _pump(
        tester,
        AttendanceRecordDetailModal(
          record: _record(),
          statusLabel: 'Present',
          load: () async {
            if (calls++ == 0) throw ApiException(message: 'Not your company');
            // A day nobody punched, entered by hand.
            return AttendanceRecordDetailModel.fromJson({
              'display_notes': 'Punches:',
              'manually_attendance_notes': 'Forgot the card',
              'punches': [],
            });
          },
        ),
      );
      expect(find.text('Not your company'), findsOneWidget);

      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Forgot the card'), findsOneWidget);
      expect(find.text('Attendance Summary'), findsNothing);
      expect(find.text('Notes & Details'), findsNothing);
    });
  });
}
