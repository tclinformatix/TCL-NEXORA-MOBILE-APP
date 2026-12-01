import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/attendance/attendance_records_models.dart';
import 'package:nexora/models/attendance/attendance_report_edit_models.dart';
import 'package:nexora/providers/attendanceProviders/employee_report_source.dart';
import 'package:nexora/screens/attendance/modals/employee_report_modals.dart';
import 'package:nexora/screens/attendance/employee_attendance_edit_screen.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:toastification/toastification.dart';

class _FakeEditor implements EmployeeReportAttendanceEditor {
  final List<Map<String, dynamic>> saves = [];
  ApiException? failure;

  @override
  bool canUpdateAttendance = true;

  @override
  Future<ReportAttendanceSaveResult> saveAttendanceDays({
    required int companyId,
    required String employeeId,
    required String remarks,
    required List<Map<String, dynamic>> rows,
  }) async {
    saves.add({
      'company': companyId,
      'employee': employeeId,
      'remarks': remarks,
      'rows': rows,
    });
    if (failure != null) throw failure!;
    return const ReportAttendanceSaveResult(updated: 1);
  }
}

WeeklyMonthlyAttendanceDataModel _day(String date, {bool locked = false}) =>
    WeeklyMonthlyAttendanceDataModel.fromJson({
      'date': date,
      'weekday': 'Tuesday',
      'status': 'Present',
      'clock_in': '09:15:00',
      'clock_out': '18:05:00',
      'has_record': true,
      'raw_status': 'present',
      'is_locked': locked,
      'clock_in_hm': '09:15',
      'clock_out_hm': '18:05',
    });

/// A report source over one editable day; [_EditableSource] can also save.
class _ReadOnlySource extends ChangeNotifier implements EmployeeReportSource {
  int fetches = 0;
  List<Map<String, dynamic>> holidays = const [];

  @override
  Future<EmployeePeriodReportModel> fetchPeriodReport({
    required int companyId,
    required String employeeId,
    required DateTime date,
    required bool monthly,
  }) async {
    fetches++;
    return EmployeePeriodReportModel.fromJson({
      'report_period': {'week_start': '2026-11-04', 'week_end': '2026-11-10'},
      'holiday_details': {
        'total_holidays': holidays.length,
        'holiday_list': holidays,
      },
      'daily_attendance': [
        {
          'date': '2026-11-10',
          'weekday': 'Tuesday',
          'has_record': true,
          'raw_status': 'present',
          'clock_in_hm': '09:15',
          'clock_out_hm': '18:05',
        },
      ],
    });
  }

  @override
  bool get canExportPdf => false;

  @override
  bool get canExportExcel => false;

  @override
  bool get isDownloadingReport => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _EditableSource extends _ReadOnlySource
    implements EmployeeReportAttendanceEditor {
  final _FakeEditor editor = _FakeEditor();

  @override
  bool get canUpdateAttendance => editor.canUpdateAttendance;

  @override
  Future<ReportAttendanceSaveResult> saveAttendanceDays({
    required int companyId,
    required String employeeId,
    required String remarks,
    required List<Map<String, dynamic>> rows,
  }) => editor.saveAttendanceDays(
    companyId: companyId,
    employeeId: employeeId,
    remarks: remarks,
    rows: rows,
  );
}

Future<void> _openReport(
  WidgetTester tester,
  EmployeeReportSource source,
) async {
  tester.view.physicalSize = const Size(1000, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ToastificationWrapper(
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: EmployeePeriodReportModal(
            subject: const EmployeeReportSubject(
              employeeId: 'E-1',
              name: 'Ayesha Rahman',
            ),
            source: source,
            companyId: 7,
            reportDate: DateTime(2026, 11, 10),
            monthly: false,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Opens the editor over a host page, and remembers what it popped with.
Future<List<bool?>> _open(
  WidgetTester tester,
  _FakeEditor editor, {
  List<WeeklyMonthlyAttendanceDataModel>? days,
}) async {
  tester.view.physicalSize = const Size(600, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final popped = <bool?>[];
  await tester.pumpWidget(
    ToastificationWrapper(
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              popped.add(
                await Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                    builder: (_) => EmployeeAttendanceEditScreen(
                      editor: editor,
                      companyId: 7,
                      employeeId: 'E-1',
                      employeeName: 'Ayesha Rahman',
                      periodLabel: 'Nov 10 - Nov 11',
                      days:
                          days ??
                          [
                            _day('2026-11-10'),
                            _day('2026-11-11', locked: true),
                          ],
                      leavePolicies: const [],
                    ),
                  ),
                ),
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return popped;
}

Future<void> _settleToast(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
}

Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (widget) =>
        widget.runtimeType.toString() == 'CustomTextFormField' &&
        (widget as dynamic).label == label,
  ),
  matching: find.byType(TextField),
);

ElevatedButton _saveButton(WidgetTester tester) =>
    tester.widget<ElevatedButton>(
      find.ancestor(
        of: find.text('Save'),
        matching: find.byWidgetPredicate((widget) => widget is ElevatedButton),
      ),
    );

void main() {
  testWidgets('only a source with rights offers to edit the report', (
    tester,
  ) async {
    await _openReport(tester, _ReadOnlySource());
    expect(find.text('Edit Attendance'), findsNothing);

    final noRights = _EditableSource()..editor.canUpdateAttendance = false;
    await tester.pumpWidget(const SizedBox());
    await _openReport(tester, noRights);
    expect(find.text('Edit Attendance'), findsNothing);
  });

  testWidgets('a day without a record can not be opened for editing', (
    tester,
  ) async {
    await _open(
      tester,
      _FakeEditor(),
      days: [
        _day('2026-11-10'),
        WeeklyMonthlyAttendanceDataModel.fromJson({
          'date': '2026-11-09',
          'weekday': 'Monday',
          'status': 'No Record',
          'has_record': false,
        }),
      ],
    );

    expect(find.text('No Record'), findsOneWidget);
    expect(find.text('No attendance record to edit'), findsOneWidget);
    await tester.tap(find.textContaining('Nov 09 •'));
    await tester.pumpAndSettle();
    expect(find.text('Day Remark'), findsNothing);
  });

  testWidgets('holidays start closed and open on their header', (tester) async {
    final source = _ReadOnlySource()
      ..holidays = [
        {'date': '2026-11-07', 'name': 'Victory Day', 'type': 'public'},
      ];
    await _openReport(tester, source);

    expect(find.text('Holidays (1)'), findsOneWidget);
    expect(find.text('Victory Day'), findsNothing);

    await tester.tap(find.text('Holidays (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Victory Day'), findsOneWidget);

    await tester.tap(find.text('Holidays (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Victory Day'), findsNothing);
  });

  testWidgets('a saved edit reloads the report', (tester) async {
    final source = _EditableSource();
    await _openReport(tester, source);
    expect(source.fetches, 1);

    await tester.tap(find.text('Edit Attendance'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Nov 10 • Tuesday'));
    await tester.pumpAndSettle();
    await tester.enterText(_field('Day Remark'), 'Fix');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await _settleToast(tester);

    expect(source.editor.saves, hasLength(1));
    expect(source.fetches, 2);
  });

  testWidgets('a locked day says why and does not open', (tester) async {
    await _open(tester, _FakeEditor());

    expect(find.text('Attendance is locked'), findsOneWidget);
    await tester.tap(find.textContaining('Nov 11 •'));
    await tester.pumpAndSettle();
    expect(find.text('Check In'), findsNothing);
    expect(_saveButton(tester).onPressed, isNull);
  });

  testWidgets('asks for remarks before saving, then sends only changed days', (
    tester,
  ) async {
    final editor = _FakeEditor();
    final popped = await _open(tester, editor);

    await tester.tap(find.textContaining('Nov 10 •'));
    await tester.pumpAndSettle();
    expect(find.text('Check In'), findsOneWidget);

    await tester.enterText(_field('Day Remark'), 'Forgot to punch');
    await tester.pump();
    expect(find.text('1 day changed'), findsOneWidget);

    // Clearing the day's remark leaves nothing changed.
    await tester.tap(find.text('Reset day'));
    await tester.pumpAndSettle();
    expect(find.text('0 days changed'), findsOneWidget);

    await tester.enterText(_field('Day Remark'), 'Forgot to punch');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await _settleToast(tester);

    expect(editor.saves.single['company'], 7);
    expect(editor.saves.single['employee'], 'E-1');
    expect(editor.saves.single['rows'], [
      {
        'date': '2026-11-10',
        'status': 'present',
        'check_in_time': '09:15:00',
        'check_out_time': '18:05:00',
        'leave_id': null,
        'remarks': 'Forgot to punch',
      },
    ]);
    expect(popped, [true]);
  });

  testWidgets('shows each refused day and keeps the screen open', (
    tester,
  ) async {
    final editor = _FakeEditor()
      ..failure = ApiException(
        statusCode: 400,
        message: 'Nothing was saved',
        details: {
          'errors': [
            {'date': '2026-11-10', 'error': 'Attendance is Locked.'},
          ],
        },
      );
    final popped = await _open(tester, editor);

    await tester.tap(find.textContaining('Nov 10 •'));
    await tester.pumpAndSettle();
    await tester.enterText(_field('Day Remark'), 'Fix');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await _settleToast(tester);

    expect(find.text('Attendance is Locked.'), findsOneWidget);
    expect(popped, isEmpty);
    expect(_saveButton(tester).onPressed, isNotNull);
  });

  testWidgets('a day opens and closes gradually', (tester) async {
    await _open(tester, _FakeEditor());
    final card = find.byKey(const ValueKey('attendance-day-2026-11-10'));
    final closed = tester.getSize(card).height;

    await tester.tap(find.textContaining('Nov 10 •'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    final opening = tester.getSize(card).height;
    await tester.pumpAndSettle();
    final open = tester.getSize(card).height;
    expect(opening, greaterThan(closed));
    expect(opening, lessThan(open));

    await tester.tap(find.textContaining('Nov 10 •'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(tester.getSize(card).height, inExclusiveRange(closed, open));
    await tester.pumpAndSettle();
    expect(tester.getSize(card).height, closed);
    expect(find.text('Check In'), findsNothing);
  });

  testWidgets('leaving with changes asks first', (tester) async {
    final popped = await _open(tester, _FakeEditor());

    await tester.tap(find.textContaining('Nov 10 •'));
    await tester.pumpAndSettle();
    await tester.enterText(_field('Day Remark'), 'Fix');
    await tester.pump();
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(popped, [null]);
  });
}
