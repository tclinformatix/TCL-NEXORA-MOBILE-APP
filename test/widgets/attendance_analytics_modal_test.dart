import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/attendance/attendance_records_models.dart';
import 'package:nexora/providers/attendanceProviders/attendance_record_provider.dart';
import 'package:nexora/repositories/attendanceRepositories/attendance_record_repository.dart';
import 'package:nexora/screens/attendance/modals/attendance_analytics_modal.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/services/auth_storage.dart';
import 'package:nexora/services/download_manager.dart';
import 'package:nexora/services/notification_service.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:nexora/widgets/general/chips.dart';
import 'package:provider/provider.dart';

AttendanceRecordRepository _repository() {
  final apiService = ApiService(authStorage: AuthStorage());
  return AttendanceRecordRepository(
    apiService: apiService,
    downloadManager: DownloadManager(
      dio: apiService.dio,
      notifications: NotificationService(),
    ),
  );
}

class _LoadedAnalyticsProvider extends AttendanceRecordProvider {
  final AttendanceAnalyticsModel value;
  AttendanceRecordsCompanyModel? company = AttendanceRecordsCompanyModel(
    id: 1,
    name: 'Example Company',
  );
  AttendanceRecordsLocationModel? location = AttendanceRecordsLocationModel(
    id: 2,
    name: 'Head Office',
    locationCode: 'HQ',
  );
  AttendanceRecordsDepartmentModel? department =
      AttendanceRecordsDepartmentModel(
        id: 3,
        name: 'Operations',
        departmentCode: 'OPS',
      );
  String? status = 'late';
  DateTime date = DateTime(2026, 7, 31);

  _LoadedAnalyticsProvider(this.value)
    : super(attendanceRecordRepository: _repository());

  @override
  AttendanceAnalyticsModel get analytics => value;

  @override
  bool get analyticsIsCurrent => true;

  @override
  DataUiStatus get analyticsStatus => DataUiStatus.loaded;

  @override
  String? get analyticsError => null;

  @override
  AttendanceRecordsCompanyModel? get selectedCompany => company;

  @override
  AttendanceRecordsLocationModel? get selectedLocation => location;

  @override
  AttendanceRecordsDepartmentModel? get selectedDepartment => department;

  @override
  String? get selectedStatus => status;

  @override
  DateTime get selectedDate => date;

  @override
  Map<String, String> get statusChoices => const {'late': 'Late'};

  @override
  Future<void> fetchAttendanceAnalytics({bool force = false}) async {}

  @override
  Future<void> selectCompany(int? id) async {
    if (id == null) company = null;
    notifyListeners();
  }

  @override
  Future<void> selectLocation(int? id) async {
    if (id == null) {
      location = null;
      department = null;
    }
    notifyListeners();
  }

  @override
  Future<void> selectDepartment(int? id) async {
    if (id == null) department = null;
    notifyListeners();
  }

  @override
  Future<void> selectStatus(String? nextStatus) async {
    status = nextStatus;
    notifyListeners();
  }

  @override
  Future<void> selectDate(DateTime nextDate) async {
    date = DateTime(nextDate.year, nextDate.month, nextDate.day);
    notifyListeners();
  }
}

AttendanceAnalyticsModel _sampleAnalytics() {
  return AttendanceAnalyticsModel.fromJson({
    'day': {
      'date': '2026-07-31',
      'weekday': 'Friday',
      'is_locked': false,
      'is_holiday': false,
    },
    'headcount': {
      'total': 352,
      'scheduled': 293,
      'attended': 194,
      'present': 142,
      'absent': 99,
      'late': 52,
      'half_day': 0,
      'on_leave': 1,
      'exchanged_leave': 0,
      'holiday': 58,
    },
    'rates': {
      'attendance_rate': 66.2,
      'absence_rate': 33.8,
      'punctuality_rate': 73.2,
      'half_day_rate': 0,
    },
    'status_breakdown': [
      {'status': 'present', 'label': 'Present', 'count': 142},
      {'status': 'absent', 'label': 'Absent', 'count': 99},
      {'status': 'late', 'label': 'Late', 'count': 52},
      {'status': 'on_leave', 'label': 'On Leave', 'count': 1},
      {'status': 'holiday', 'label': 'Holiday', 'count': 58},
    ],
    'punctuality': {
      'late_count': 52,
      'total_late_minutes': 0,
      'avg_late_minutes': 0,
      'worst_late': [
        {
          'pk': 'TCL60010',
          'employee_id': 'TCL60010',
          'name': 'Md. Al Imran',
          'late_minutes': 0,
        },
      ],
    },
    'hours': {
      'standard_work_hours': 8,
      'short_day_threshold': 6,
      'total_workhours': 1294.81,
      'avg_workhours': 6.67,
      'total_overtime_hours': 308.06,
      'overtime_employee_count': 104,
      'short_day_count': 91,
      'shortest_days': [
        {
          'pk': 'TCL40072',
          'employee_id': 'TCL40072',
          'name': 'Md. Jahangir Alam',
          'workhours': 0,
        },
      ],
    },
    'coverage': {
      'missing_checkout': 0,
      'provisional': 0,
      'unverified': 352,
      'manual_entries': 0,
      'regularized': 0,
      'locked': 0,
      'coverage_tracked_from': null,
      'day_covered': false,
    },
    'department_breakdown': [
      {
        'id': 28,
        'name': 'Driver & Operator',
        'total': 46,
        'scheduled': 46,
        'attended': 35,
        'absent': 11,
        'late': 11,
        'on_leave': 0,
        'attendance_rate': 76.1,
        'absence_rate': 23.9,
      },
    ],
    'location_breakdown': [],
    'trend': [
      for (var day = 2; day <= 31; day++)
        {
          'date': '2026-07-${day.toString().padLeft(2, '0')}',
          'scheduled': 293,
          'attended': 194,
          'absent': 99,
          'late': 52,
          'attendance_rate': 62 + day % 11,
        },
    ],
  });
}

void main() {
  testWidgets('Attendance Analytics renders responsively without overflow', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);

    final provider = _LoadedAnalyticsProvider(_sampleAnalytics());
    addTearDown(provider.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider<AttendanceRecordProvider>.value(
        value: provider,
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(body: AttendanceAnalyticsModal()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Attendance Analytics'), findsOneWidget);
    expect(find.text('Scheduled'), findsOneWidget);
    expect(find.text('Day composition'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -1800));
    await tester.pumpAndSettle();

    expect(find.text('Needs attention'), findsOneWidget);
    expect(find.text('Md. Al Imran'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Under 6h'));
    await tester.pumpAndSettle();

    expect(find.text('SHORTEST DAYS (UNDER 6H)'), findsOneWidget);
    expect(find.text('Md. Jahangir Alam'), findsOneWidget);
    expect(find.text('0m worked'), findsOneWidget);
    expect(find.text('Md. Al Imran'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Attendance Analytics shows and clears main-page filters', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1000, 900);
    addTearDown(tester.view.reset);

    final provider = _LoadedAnalyticsProvider(_sampleAnalytics());
    addTearDown(provider.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider<AttendanceRecordProvider>.value(
        value: provider,
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(body: AttendanceAnalyticsModal()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Friday, 31 Jul 2026'), findsOneWidget);
    // The company is the page's scope, not a filter: it gets no chip.
    expect(find.text('Example Company'), findsNothing);
    expect(find.text('Head Office (HQ)'), findsOneWidget);
    expect(find.text('Operations (OPS)'), findsOneWidget);
    // Date, location, department and status.
    expect(find.byType(GenericChipWithAction), findsNWidgets(4));

    final dateChip = find.ancestor(
      of: find.text('Friday, 31 Jul 2026'),
      matching: find.byType(GenericChipWithAction),
    );
    await tester.tap(
      find.descendant(of: dateChip, matching: find.byIcon(Icons.close_rounded)),
    );
    await tester.pumpAndSettle();

    final now = DateTime.now();
    expect(provider.date, DateTime(now.year, now.month, now.day));

    final statusChip = find.ancestor(
      of: find.text('Late'),
      matching: find.byType(GenericChipWithAction),
    );
    await tester.tap(
      find.descendant(
        of: statusChip,
        matching: find.byIcon(Icons.close_rounded),
      ),
    );
    await tester.pumpAndSettle();

    expect(provider.status, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Attendance Analytics uses the wide dashboard layout', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1500, 900);
    addTearDown(tester.view.reset);

    final provider = _LoadedAnalyticsProvider(_sampleAnalytics());
    addTearDown(provider.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider<AttendanceRecordProvider>.value(
        value: provider,
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(body: AttendanceAnalyticsModal()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Status split'), findsOneWidget);
    expect(find.text('Attendance rate trend'), findsOneWidget);
    expect(find.text('Absences by department (top 8)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
