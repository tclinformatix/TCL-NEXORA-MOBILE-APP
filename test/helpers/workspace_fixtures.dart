import 'package:nexora/app/app_scroll_behavior.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/dashboards/approval_center_models.dart';
import 'package:nexora/models/dashboards/workspace_models.dart';
import 'package:nexora/models/employee/employee_hierarchy_models.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/common_properties_provider.dart';
import 'package:nexora/providers/dashboardProviders/approval_center_provider.dart';
import 'package:nexora/providers/dashboardProviders/workspace_org_chart_provider.dart';
import 'package:nexora/providers/dashboardProviders/workspace_provider.dart';
import 'package:nexora/providers/notificationProviders/notifications_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/common_properties_repository.dart';
import 'package:nexora/repositories/dashboardRepositories/workspace_repository.dart';
import 'package:nexora/repositories/leaveManagementRepositories/my_leave_request_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/theme/theme_provider.dart';
import 'package:nexora/screens/dashboards/dashboard_analytics_screen.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/services/auth_storage.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import 'my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;
import 'notification_fixtures.dart';

/// Tuesday, half way through the morning of a 10:00–18:00 shift.
final workspaceNow = DateTime(2026, 12, 15, 11, 30);

String _iso(DateTime date) => date.toIso8601String().substring(0, 10);

Map<String, dynamic> employeeJson() => {
  'employee_id': 'TCL10001',
  'name': 'Tanvir Ahmed Chowdhury',
  'designation': 'Senior Software Engineer',
  'department': 'Engineering',
  'company': 'TCL Informatix',
  'location': 'Dhaka HQ',
  'photo_url': null,
  'employment_status': 'Active',
  'joining_date': '2023-08-01',
  'tenure_months': 40,
  'shift': {'name': 'General', 'start_time': '10:00', 'end_time': '18:00'},
  'line_manager': {
    'employee_id': 'TCL10000',
    'name': 'Farhana Karim',
    'designation': 'Engineering Manager',
  },
};

Map<String, dynamic> totalsJson() => {
  'working_days': 11,
  'scheduled_ahead': 12,
  'off_days': 8,
  'unrecorded_days': 1,
  'credited_days': 9.5,
  'rate': 86.4,
  'rate_display': '86.4%',
};

Map<String, dynamic> summaryJson() => {
  'employee': employeeJson(),
  'today': {
    'date': _iso(workspaceNow),
    'status': 'present',
    'check_in': '09:56',
    'work_hours': 1.5,
    'late_minutes': 0,
  },
  'attendance': totalsJson(),
  'leave': {'total_available': 17.5, 'basis': 'balances', 'policies': []},
  'pay': {
    'has_record': true,
    'net_salary': 84250.0,
    'payment_date': '2026-12-02',
    'pay_period': 'November 2026',
  },
  'obligations': {
    'loans': {'count': 1, 'outstanding': 45000.0},
    'advances': {'count': 1, 'outstanding': 5000.0},
  },
};

Map<String, dynamic> calendarJson(DateTime month) {
  String day(int number) => _iso(DateTime(month.year, month.month, number));
  Map<String, dynamic> present(String status) => {
    'type': 'attendance',
    'status': status,
    'check_in_time': '09:58 AM',
    'check_out_time': '06:10 PM',
    'work_hours': 8.2,
  };
  return {
    'events': {
      for (var number = 1; number < 15; number++)
        if (DateTime(month.year, month.month, number).weekday < 6)
          day(number): [present(number % 5 == 0 ? 'late' : 'present')],
      day(15): [
        present('present'),
        {'type': 'bonus', 'bonus_type': 'Performance', 'amount': 5000},
      ],
      day(16): [
        {'type': 'holiday', 'name': 'Victory Day'},
      ],
      day(24): [
        {'type': 'leave', 'leave_type': 'Casual Leave', 'status': 'Pending'},
      ],
    },
  };
}

List<Map<String, dynamic>> requestRows() => [
  {
    'kind': 'leave_request',
    'label': 'Leave request',
    'record_id': 31,
    'title': 'Casual Leave (2 days)',
    'subtitle': '24 Dec - 25 Dec 2026',
    'state': 'Pending',
    'submitted_at': '2026-12-10T09:00:00',
    'deep_link': '/leave-management/my-leave-requests/31',
  },
  {
    'kind': 'salary_advance',
    'label': 'Salary advance',
    'record_id': 4,
    'title': 'Advance of 10000.00',
    'subtitle': 'Recovered over 2 installments',
    'state': 'Pending',
    'submitted_at': '2026-12-08T09:00:00',
    'deep_link': '/salary/my-advances/4',
  },
];

Map<String, dynamic> attendanceJson(DateTime from, DateTime to) {
  final series = <Map<String, dynamic>>[];
  final cumulative = <Map<String, dynamic>>[];
  var worked = 0.0;
  var expected = 0.0;
  for (
    var date = from;
    !date.isAfter(to);
    date = DateTime(date.year, date.month, date.day + 1)
  ) {
    final isOff = date.weekday >= 6;
    final status = isOff
        ? null
        : date.day % 7 == 0
        ? 'absent'
        : date.day % 5 == 0
        ? 'late'
        : 'present';
    final hours = status == null || status == 'absent'
        ? null
        : date.day % 4 == 0
        ? 10.5
        : 8.0;
    series.add({
      'date': _iso(date),
      'weekday': 'Mon',
      'is_off': isOff,
      'is_future': date.isAfter(workspaceNow),
      'is_today': _iso(date) == _iso(workspaceNow),
      'status': status,
      'check_in': hours == null ? null : '09:58',
      'check_out': hours == null ? null : '18:20',
      'work_hours': hours,
      'overtime_hours': hours != null && hours > 8 ? hours - 8 : 0,
      'late_minutes': status == 'late' ? 22 : 0,
    });
    worked += hours ?? 0;
    expected += isOff ? 0 : 8;
    cumulative.add({
      'date': _iso(date),
      'worked': worked,
      'expected': expected,
    });
  }
  return {
    'period': {'label': 'December 2026'},
    'totals': totalsJson(),
    'series': series,
    'cumulative': cumulative,
    'by_status': {'present': 8, 'late': 2, 'absent': 1, 'off': 4},
    'by_weekday': [
      for (final name in ['Mon', 'Tue', 'Wed', 'Thu', 'Fri'])
        {
          'weekday': name,
          'days': 2,
          'avg_work_hours': 8.4,
          'avg_late_minutes': name == 'Mon' ? 14.0 : 3.0,
        },
    ],
    'late_buckets': [
      {'bucket': 'On time', 'days': 8},
      {'bucket': '16-30 min', 'days': 2},
    ],
    'punctuality': {
      'avg_check_in': '10:03',
      'avg_check_out': '18:18',
      'avg_work_hours': 8.4,
      'total_work_hours': 84.5,
      'total_overtime_hours': 5.0,
      'late_days': 2,
      'on_time_rate': 80.0,
    },
  };
}

Map<String, dynamic> leaveJson() => {
  'balances': {
    'year': 2026,
    'total_available': 17.5,
    'basis': 'balances',
    'policies': [
      {
        'leave_policy_id': 1,
        'leave_type': 'Casual Leave',
        'available': 6.5,
        'allocated': 10,
        'used': 3.5,
      },
      {
        'leave_policy_id': 2,
        'leave_type': 'Sick Leave',
        'available': 11,
        'allocated': 14,
        'used': 3,
      },
      {
        'leave_policy_id': 3,
        'leave_type': 'Earned Leave',
        'available': 0,
        'allocated': 15,
        'used': 17,
        'carry_forward': 2,
      },
    ],
  },
  'by_status': {'Approved': 4, 'Pending': 1, 'Rejected': 1},
  'usage_by_month': [
    for (final (index, month) in const [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ].indexed)
      {'month': month, 'days': index.isEven ? 1.5 : 0},
  ],
  'usage_by_policy': [
    {'leave_type': 'Casual Leave', 'days': 3.5},
    {'leave_type': 'Sick Leave', 'days': 3},
  ],
  'upcoming': [
    {
      'record_id': 31,
      'leave_type': 'Casual Leave',
      'from': '2026-12-24',
      'to': '2026-12-25',
      'days': 2,
      'status': 'Pending',
      'starts_in_days': 9,
    },
  ],
};

List<Map<String, dynamic>> payPeriodsJson(int selected) => [
  for (final (id, name, from, state, net) in const [
    (12, 'December 2026', '2026-12-01', 'FORECAST', null),
    (11, 'November 2026', '2026-11-01', 'PAID', 84250.0),
    (10, 'October 2026', '2026-10-01', 'PAID', 83100.0),
  ])
    {
      'id': id,
      'name': name,
      'from': from,
      'state': state,
      'is_current': id == 12,
      'is_selected': id == selected,
      'net': net,
    },
];

Map<String, dynamic> payJson(int? periodId) {
  final actual = periodId != null && periodId != 12;
  final id = periodId ?? 12;
  return {
    'pay_period': {
      'id': id,
      'name': id == 12 ? 'December 2026' : 'November 2026',
    },
    'has_forecast': true,
    if (actual) 'mode': 'ACTUAL',
    'gross': 92000,
    'gross_pay': 95000,
    'net': 84250,
    'daily_wage': 3166.67,
    'attendance_deduction_total': 1583.33,
    'attendance_deductions': [
      {
        'description': 'Late arrival penalty',
        'explanation': 'Every 3 late days cost half a day.',
        'formula': '3166.67 × 0.5',
        'amount': 1583.33,
      },
    ],
    'regular_deduction_total': 2500,
    'deductions': [
      {'family': 'regular_deductions', 'label': 'Mess', 'estimated': !actual},
    ],
    'tax': {'paid': 1666.67},
    'upcoming_recoveries': {
      'loans': [
        {
          'kind': 'loan',
          'description': 'Home loan instalment',
          'amount': 5000,
          'remaining_balance': 45000,
          'deep_link': '/loan/my-loans/7',
        },
      ],
      'advances': <Map<String, dynamic>>[],
      'loan_total': 5000,
      'advance_total': 0,
    },
    'assumptions': actual
        ? <Map<String, dynamic>>[]
        : [
            {
              'code': 'FUTURE_DAYS_PRESENT',
              'message': 'The remaining 12 working days are counted as worked.',
            },
          ],
    if (actual)
      'statement': {
        'state': 'PAID',
        'payment_date': '2026-12-02',
        'paid': 84250,
        'outstanding': 0,
        'payroll_run': {'name': 'November 2026 run'},
      },
    if (actual)
      'day_counts': {'working_days': 22, 'unpaid_days': 0, 'absent': 0},
    'disclaimer': actual ? null : 'An estimate. Your payslip is final.',
    'periods': payPeriodsJson(id),
  };
}

Map<String, dynamic> orgGraphJson() => {
  'nodes': [
    {
      'id': 'TCL10000',
      'name': 'Farhana Karim',
      'designation': 'Engineering Manager',
      'status': 'Active',
      'relation': 'manager',
      'depth': 1,
    },
    {
      'id': 'TCL10001',
      'name': 'Tanvir Ahmed Chowdhury',
      'designation': 'Senior Software Engineer',
      'status': 'Active',
      'is_focus': true,
      'relation': 'self',
    },
  ],
  'edges': [
    {'source': 'TCL10000', 'target': 'TCL10001'},
  ],
};

ApprovalRow _row(BackendSource source, int id, String title, {String? link}) =>
    ApprovalRow.fromJson({
      'approval_id': id,
      'label': source == BackendSource.hrm ? 'Leave Request' : 'Requisition',
      'title': title,
      'requested_by': 'Nusrat Jahan',
      'subtitle': '20 Dec to 22 Dec',
      'age_days': 5,
      'deep_link': link,
      'actions': source == BackendSource.hrm
          ? {
              'service': 'hrm',
              'method': 'POST',
              'approve': '/api/service_leave_management/leave/$id/approve/',
              'reject': '/api/service_leave_management/leave/$id/reject/',
              'comment_required_on_reject': true,
            }
          : {
              'approve': '/api/system-manager/approval/$id/approve/',
              'reject': '/api/system-manager/approval/$id/reject/',
            },
    }, source);

/// The whole workspace server: every call is counted, [fail] names the ones
/// that should refuse.
class FakeWorkspaceRepository extends Fake implements WorkspaceRepository {
  final Map<String, int> calls = {};
  final Set<String> fail = {};

  final List<int?> payPeriodsAsked = [];
  final List<({DateTime from, DateTime to})> rangesAsked = [];
  final List<({String path, bool approve, String comments})> decisions = [];

  /// Why the next decision is refused, if it is.
  String? refusal;

  List<ApprovalRow> hrmRows = [
    _row(
      BackendSource.hrm,
      1,
      'Nusrat Jahan - Casual Leave',
      link: '/leave-management/employee-leave-management/9',
    ),
    _row(BackendSource.hrm, 2, 'Rahim Uddin - Sick Leave'),
  ];
  List<ApprovalRow> erpRows = [
    _row(BackendSource.erp, 50, 'REQ-0050 office chairs'),
  ];

  Future<T> _answer<T>(String name, T Function() value) async {
    calls[name] = (calls[name] ?? 0) + 1;
    if (fail.contains(name)) {
      throw ApiException(statusCode: 500, message: '$name failed');
    }
    return value();
  }

  @override
  Future<WorkspaceSummary> fetchSummary() =>
      _answer('summary', () => WorkspaceSummary.fromJson(summaryJson()));

  @override
  Future<WorkspaceCalendar> fetchCalendar(DateTime month) => _answer(
    'calendar',
    () => WorkspaceCalendar.fromJson(calendarJson(month)),
  );

  @override
  Future<List<WorkspaceRequest>> fetchRequests() => _answer(
    'requests',
    () => WorkspaceRequest.listFrom({'rows': requestRows()}),
  );

  @override
  Future<WorkspaceAttendance> fetchAttendance({
    required DateTime from,
    required DateTime to,
  }) => _answer('attendance', () {
    rangesAsked.add((from: from, to: to));
    return WorkspaceAttendance.fromJson(attendanceJson(from, to));
  });

  @override
  Future<WorkspaceLeave> fetchLeave() =>
      _answer('leave', () => WorkspaceLeave.fromJson(leaveJson()));

  @override
  Future<WorkspacePayForecast> fetchPayForecast({int? payPeriodId}) =>
      _answer('pay', () {
        payPeriodsAsked.add(payPeriodId);
        return WorkspacePayForecast.fromJson(payJson(payPeriodId));
      });

  @override
  Future<List<WorkspacePayslip>> fetchPayslips() => _answer(
    'payslips',
    () => WorkspacePayslip.listFrom({
      'periods': [
        {
          'pay_period_id': 11,
          'period_name': 'November 2026',
          'net_salary': 84250,
          'is_paid': true,
          'payment_date': '2026-12-02',
        },
      ],
    }),
  );

  @override
  Future<({HierarchyGraph graph, String focusId})> fetchOrgGraph({
    int? depth,
  }) => _answer(
    'orgGraph',
    () => (graph: HierarchyGraph.fromJson(orgGraphJson()), focusId: 'TCL10001'),
  );

  List<ApprovalRow> _rowsOf(BackendSource source) =>
      source == BackendSource.hrm ? hrmRows : erpRows;

  @override
  Future<List<ApprovalGroup>> fetchApprovalGroups(
    BackendSource service,
  ) => _answer('approvals-${service.name}', () {
    final rows = _rowsOf(service);
    if (rows.isEmpty) return const [];
    return [
      ApprovalGroup.fromJson({
        'key': service == BackendSource.hrm ? 'leave_request' : 'requisition',
        'label': service == BackendSource.hrm ? 'Leave Request' : 'Requisition',
        'count': rows.length,
        'oldest_days': 5,
        'queue_url': '/api/dashboard/approvals/queue/?workflow=x',
      }, service),
    ];
  });

  @override
  Future<ApprovalQueuePage> fetchApprovalQueue(
    ApprovalGroup group, {
    required int offset,
    required int limit,
  }) => _answer('queue', () {
    final rows = _rowsOf(group.service);
    return ApprovalQueuePage(
      total: rows.length,
      rows: rows.skip(offset).take(limit).toList(),
    );
  });

  @override
  Future<void> decide(
    ApprovalActions actions, {
    required bool approve,
    required String comments,
  }) async {
    final path = approve ? actions.approvePath! : actions.rejectPath!;
    decisions.add((path: path, approve: approve, comments: comments));
    if (refusal != null) throw ApiException(message: refusal);
    bool decided(ApprovalRow row) =>
        row.actions!.approvePath == actions.approvePath;
    hrmRows = hrmRows.where((row) => !decided(row)).toList();
    erpRows = erpRows.where((row) => !decided(row)).toList();
  }
}

class _FakeLeaveRepository extends Fake implements MyLeaveRequestRepository {}

class _FakeCommonRepository extends Fake
    implements CommonPropertiesRepository {}

/// The drawer also names the account.
class _DrawerAuthProvider extends FakeAuthProvider {
  @override
  String? get userName => null;
}

class WorkspaceHarness {
  final FakeWorkspaceRepository repository;
  final FakePermissionsProvider permissions;
  final FakeNotificationRepository notificationRepository;
  late final WorkspaceProvider workspace;
  late final ApprovalCenterProvider approvals;
  late final NotificationsProvider notifications;
  final FakeThemeProvider deviceTheme = FakeThemeProvider();

  WorkspaceHarness({
    FakeWorkspaceRepository? repository,
    FakeNotificationRepository? notificationRepository,
    Set<String> denied = const {},
  }) : repository = repository ?? FakeWorkspaceRepository(),
       notificationRepository =
           notificationRepository ?? FakeNotificationRepository(),
       permissions = FakePermissionsProvider(denied: denied) {
    notifications = NotificationsProvider(
      repository: this.notificationRepository,
    );
    workspace = WorkspaceProvider(
      repository: this.repository,
      leaveRepository: _FakeLeaveRepository(),
      clock: () => workspaceNow,
    );
    approvals = ApprovalCenterProvider(repository: this.repository);
  }

  Widget app({
    ThemeData? theme,
    Widget? home,
    Map<String, WidgetBuilder> routes = const {},
  }) {
    final api = ApiService(authStorage: AuthStorage());
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>(
          create: (_) => _DrawerAuthProvider(),
        ),
        ChangeNotifierProvider<PermissionsProvider>.value(value: permissions),
        ChangeNotifierProvider(
          create: (_) =>
              CommonPropertiesProvider(repository: _FakeCommonRepository()),
        ),
        ChangeNotifierProvider.value(value: workspace),
        ChangeNotifierProvider.value(value: approvals),
        ChangeNotifierProvider.value(value: notifications),
        ChangeNotifierProvider<ThemeProvider>.value(value: deviceTheme),
        ChangeNotifierProvider(
          create: (_) => WorkspaceOrgChartProvider(
            apiService: api,
            workspaceRepository: repository,
          ),
        ),
      ],
      child: ToastificationWrapper(
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          scrollBehavior: const AppScrollBehavior(),
          theme: theme,
          navigatorKey: AppRoutes.navigatorKey,
          routes: routes,
          home: home ?? const DashboardAnalyticsScreen(),
        ),
      ),
    );
  }
}

/// A phone: 390 × 844 logical pixels.
void usePhoneView(WidgetTester tester, {Size size = const Size(390, 844)}) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
}
