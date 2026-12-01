/// Payloads of the Employee Workspace (`/api/dashboard/me/*`, HRM). Every one of
/// them is about the signed-in employee; none takes an employee id.
library;

String _string(dynamic value, [String fallback = '']) =>
    value == null ? fallback : value.toString();

String? _text(dynamic value) {
  final text = value?.toString().trim();
  return text == null || text.isEmpty ? null : text;
}

double _double(dynamic value, [double fallback = 0]) => value is num
    ? value.toDouble()
    : double.tryParse(value?.toString() ?? '') ?? fallback;

double? _doubleOrNull(dynamic value) =>
    value is num ? value.toDouble() : double.tryParse(value?.toString() ?? '');

int _int(dynamic value, [int fallback = 0]) => value is num
    ? value.toInt()
    : int.tryParse(value?.toString() ?? '') ?? fallback;

bool _bool(dynamic value) => value == true || value == 'true';

DateTime? _date(dynamic value) => DateTime.tryParse(value?.toString() ?? '');

Map<String, dynamic> _map(dynamic value) => value is Map<String, dynamic>
    ? value
    : value is Map
    ? value.cast<String, dynamic>()
    : const {};

List<T> _list<T>(dynamic value, T Function(Map<String, dynamic>) parse) =>
    value is List
    ? value
          .whereType<Map>()
          .map((row) => parse(row.cast<String, dynamic>()))
          .toList(growable: false)
    : <T>[];

Map<String, int> _counts(dynamic value) => {
  for (final entry in _map(value).entries) entry.key: _int(entry.value),
};

// ── Identity ────────────────────────────────────────────────────────────────

class WorkspaceShift {
  final String name;

  /// `HH:MM`, or null when the shift has no such bound.
  final String? startTime;
  final String? endTime;

  const WorkspaceShift({required this.name, this.startTime, this.endTime});

  factory WorkspaceShift.fromJson(Map<String, dynamic> json) => WorkspaceShift(
    name: _string(json['name']),
    startTime: _text(json['start_time']),
    endTime: _text(json['end_time']),
  );
}

class WorkspaceEmployee {
  final String employeeId;
  final String name;
  final String? designation;
  final String? department;
  final String? company;
  final String? location;
  final String? photoUrl;
  final String? employmentStatus;
  final DateTime? joiningDate;
  final int? tenureMonths;
  final WorkspaceShift? shift;
  final String? lineManagerName;
  final String? lineManagerDesignation;

  const WorkspaceEmployee({
    required this.employeeId,
    required this.name,
    this.designation,
    this.department,
    this.company,
    this.location,
    this.photoUrl,
    this.employmentStatus,
    this.joiningDate,
    this.tenureMonths,
    this.shift,
    this.lineManagerName,
    this.lineManagerDesignation,
  });

  factory WorkspaceEmployee.fromJson(Map<String, dynamic> json) {
    final manager = _map(json['line_manager']);
    return WorkspaceEmployee(
      employeeId: _string(json['employee_id']),
      name: _string(json['name']),
      designation: _text(json['designation']),
      department: _text(json['department']),
      company: _text(json['company']),
      location: _text(json['location']),
      photoUrl: _text(json['photo_url']),
      employmentStatus: _text(json['employment_status']),
      joiningDate: _date(json['joining_date']),
      tenureMonths: json['tenure_months'] == null
          ? null
          : _int(json['tenure_months']),
      shift: json['shift'] is Map
          ? WorkspaceShift.fromJson(_map(json['shift']))
          : null,
      lineManagerName: _text(manager['name']),
      lineManagerDesignation: _text(manager['designation']),
    );
  }
}

// ── Attendance ──────────────────────────────────────────────────────────────

/// One day of attendance: `today` of the summary and every row of the series.
class WorkspaceDay {
  final DateTime date;
  final String weekday;
  final bool isOff;
  final bool isFuture;
  final bool isToday;

  /// Null when nothing is recorded for the day, which is not an absence.
  final String? status;
  final String? checkIn;
  final String? checkOut;
  final double? workHours;
  final double? overtimeHours;
  final int lateMinutes;
  final bool isRegularized;

  const WorkspaceDay({
    required this.date,
    this.weekday = '',
    this.isOff = false,
    this.isFuture = false,
    this.isToday = false,
    this.status,
    this.checkIn,
    this.checkOut,
    this.workHours,
    this.overtimeHours,
    this.lateMinutes = 0,
    this.isRegularized = false,
  });

  factory WorkspaceDay.fromJson(Map<String, dynamic> json) => WorkspaceDay(
    date: _date(json['date']) ?? DateTime(1970),
    weekday: _string(json['weekday']),
    isOff: _bool(json['is_off']),
    isFuture: _bool(json['is_future']),
    isToday: _bool(json['is_today']),
    status: _text(json['status']),
    checkIn: _text(json['check_in']),
    checkOut: _text(json['check_out']),
    workHours: _doubleOrNull(json['work_hours']),
    overtimeHours: _doubleOrNull(json['overtime_hours']),
    lateMinutes: _int(json['late_minutes']),
    isRegularized: _bool(json['is_regularized']),
  );

  /// The status the day is listed under: the record's, else the derived
  /// `off` / `no_record`.
  String get displayStatus => status ?? (isOff ? 'off' : 'no_record');
}

class WorkspaceAttendanceTotals {
  final int workingDays;
  final int unscheduledDays;
  final int scheduledAhead;
  final int offDays;
  final int creditedOffDays;
  final int creditedUnscheduledDays;
  final int creditedAheadDays;
  final int unrecordedDays;
  final double creditedDays;

  /// Percent; null when nothing was owed in the window.
  final double? rate;
  final String? rateDisplay;

  const WorkspaceAttendanceTotals({
    this.workingDays = 0,
    this.unscheduledDays = 0,
    this.scheduledAhead = 0,
    this.offDays = 0,
    this.creditedOffDays = 0,
    this.creditedUnscheduledDays = 0,
    this.creditedAheadDays = 0,
    this.unrecordedDays = 0,
    this.creditedDays = 0,
    this.rate,
    this.rateDisplay,
  });

  factory WorkspaceAttendanceTotals.fromJson(Map<String, dynamic> json) =>
      WorkspaceAttendanceTotals(
        workingDays: _int(json['working_days']),
        unscheduledDays: _int(json['unscheduled_days']),
        scheduledAhead: _int(json['scheduled_ahead']),
        offDays: _int(json['off_days']),
        creditedOffDays: _int(json['credited_off_days']),
        creditedUnscheduledDays: _int(json['credited_unscheduled_days']),
        creditedAheadDays: _int(json['credited_ahead_days']),
        unrecordedDays: _int(json['unrecorded_days']),
        creditedDays: _double(json['credited_days']),
        rate: _doubleOrNull(json['rate']),
        rateDisplay: _text(json['rate_display']),
      );
}

class WorkspacePunctuality {
  final String? avgCheckIn;
  final String? avgCheckOut;
  final double? avgWorkHours;
  final double totalWorkHours;
  final double totalOvertimeHours;
  final int lateDays;
  final double? onTimeRate;

  const WorkspacePunctuality({
    this.avgCheckIn,
    this.avgCheckOut,
    this.avgWorkHours,
    this.totalWorkHours = 0,
    this.totalOvertimeHours = 0,
    this.lateDays = 0,
    this.onTimeRate,
  });

  factory WorkspacePunctuality.fromJson(Map<String, dynamic> json) =>
      WorkspacePunctuality(
        avgCheckIn: _text(json['avg_check_in']),
        avgCheckOut: _text(json['avg_check_out']),
        avgWorkHours: _doubleOrNull(json['avg_work_hours']),
        totalWorkHours: _double(json['total_work_hours']),
        totalOvertimeHours: _double(json['total_overtime_hours']),
        lateDays: _int(json['late_days']),
        onTimeRate: _doubleOrNull(json['on_time_rate']),
      );
}

class WorkspaceWeekday {
  final String weekday;
  final int days;
  final double? avgWorkHours;
  final double? avgLateMinutes;

  const WorkspaceWeekday({
    required this.weekday,
    this.days = 0,
    this.avgWorkHours,
    this.avgLateMinutes,
  });

  factory WorkspaceWeekday.fromJson(Map<String, dynamic> json) =>
      WorkspaceWeekday(
        weekday: _string(json['weekday']),
        days: _int(json['days']),
        avgWorkHours: _doubleOrNull(json['avg_work_hours']),
        avgLateMinutes: _doubleOrNull(json['avg_late_minutes']),
      );
}

class WorkspaceCumulative {
  final DateTime date;
  final double worked;
  final double? expected;

  const WorkspaceCumulative({
    required this.date,
    required this.worked,
    this.expected,
  });

  factory WorkspaceCumulative.fromJson(Map<String, dynamic> json) =>
      WorkspaceCumulative(
        date: _date(json['date']) ?? DateTime(1970),
        worked: _double(json['worked']),
        expected: _doubleOrNull(json['expected']),
      );
}

class WorkspaceAttendance {
  final String periodLabel;
  final WorkspaceAttendanceTotals totals;
  final WorkspaceDay? today;
  final WorkspaceShift? shift;
  final double? expectedHoursPerDay;
  final List<WorkspaceDay> series;
  final WorkspacePunctuality punctuality;
  final Map<String, int> byStatus;
  final List<WorkspaceWeekday> byWeekday;
  final List<MapEntry<String, int>> lateBuckets;
  final List<WorkspaceCumulative> cumulative;

  const WorkspaceAttendance({
    this.periodLabel = '',
    this.totals = const WorkspaceAttendanceTotals(),
    this.today,
    this.shift,
    this.expectedHoursPerDay,
    this.series = const [],
    this.punctuality = const WorkspacePunctuality(),
    this.byStatus = const {},
    this.byWeekday = const [],
    this.lateBuckets = const [],
    this.cumulative = const [],
  });

  factory WorkspaceAttendance.fromJson(Map<String, dynamic> json) =>
      WorkspaceAttendance(
        periodLabel: _string(_map(json['period'])['label']),
        totals: WorkspaceAttendanceTotals.fromJson(_map(json['totals'])),
        today: json['today'] is Map
            ? WorkspaceDay.fromJson(_map(json['today']))
            : null,
        shift: json['shift'] is Map
            ? WorkspaceShift.fromJson(_map(json['shift']))
            : null,
        expectedHoursPerDay: _doubleOrNull(json['expected_hours_per_day']),
        series: _list(json['series'], WorkspaceDay.fromJson),
        punctuality: WorkspacePunctuality.fromJson(_map(json['punctuality'])),
        byStatus: _counts(json['by_status']),
        byWeekday: _list(json['by_weekday'], WorkspaceWeekday.fromJson),
        lateBuckets: _list(
          json['late_buckets'],
          (row) => MapEntry(_string(row['bucket']), _int(row['days'])),
        ),
        cumulative: _list(json['cumulative'], WorkspaceCumulative.fromJson),
      );

  /// The days that have happened. Plotting the rest of the period as zero hours
  /// draws a cliff that reads as a fortnight off.
  List<WorkspaceDay> get elapsed =>
      series.where((day) => !day.isFuture).toList(growable: false);
}

// ── Summary ─────────────────────────────────────────────────────────────────

class WorkspaceLastPay {
  final bool hasRecord;
  final double netSalary;
  final DateTime? paymentDate;
  final String? payPeriod;

  const WorkspaceLastPay({
    this.hasRecord = false,
    this.netSalary = 0,
    this.paymentDate,
    this.payPeriod,
  });

  factory WorkspaceLastPay.fromJson(Map<String, dynamic> json) =>
      WorkspaceLastPay(
        hasRecord: _bool(json['has_record']),
        netSalary: _double(json['net_salary']),
        paymentDate: _date(json['payment_date']),
        payPeriod: _text(json['pay_period']),
      );
}

class WorkspaceObligation {
  final int count;
  final double outstanding;

  const WorkspaceObligation({this.count = 0, this.outstanding = 0});

  factory WorkspaceObligation.fromJson(Map<String, dynamic> json) =>
      WorkspaceObligation(
        count: _int(json['count']),
        outstanding: _double(json['outstanding']),
      );
}

class WorkspaceSummary {
  final WorkspaceEmployee employee;
  final WorkspaceDay? today;
  final WorkspaceAttendanceTotals attendance;
  final double leaveAvailable;

  /// `balances`, or `entitlement` when no balance has been opened this year.
  final String leaveBasis;
  final WorkspaceLastPay lastPay;
  final WorkspaceObligation loans;
  final WorkspaceObligation advances;

  const WorkspaceSummary({
    required this.employee,
    this.today,
    this.attendance = const WorkspaceAttendanceTotals(),
    this.leaveAvailable = 0,
    this.leaveBasis = 'balances',
    this.lastPay = const WorkspaceLastPay(),
    this.loans = const WorkspaceObligation(),
    this.advances = const WorkspaceObligation(),
  });

  factory WorkspaceSummary.fromJson(Map<String, dynamic> json) {
    final leave = _map(json['leave']);
    final obligations = _map(json['obligations']);
    return WorkspaceSummary(
      employee: WorkspaceEmployee.fromJson(_map(json['employee'])),
      today: json['today'] is Map
          ? WorkspaceDay.fromJson(_map(json['today']))
          : null,
      attendance: WorkspaceAttendanceTotals.fromJson(_map(json['attendance'])),
      leaveAvailable: _double(leave['total_available']),
      leaveBasis: _string(leave['basis'], 'balances'),
      lastPay: WorkspaceLastPay.fromJson(_map(json['pay'])),
      loans: WorkspaceObligation.fromJson(_map(obligations['loans'])),
      advances: WorkspaceObligation.fromJson(_map(obligations['advances'])),
    );
  }
}

// ── Calendar ────────────────────────────────────────────────────────────────

/// One thing on one day. [type] is one of `holiday`, `leave`, `attendance`,
/// `salary_payment`, `bonus`, `overtime`, `loan_disbursement`,
/// `loan_repayment`, `salary_advance`.
class WorkspaceEvent {
  final String type;
  final Map<String, dynamic> data;

  const WorkspaceEvent({required this.type, this.data = const {}});

  factory WorkspaceEvent.fromJson(Map<String, dynamic> json) =>
      WorkspaceEvent(type: _string(json['type']), data: json);

  String? get status => _text(data['status']);
  String? text(String key) => _text(data[key]);
  double? number(String key) => _doubleOrNull(data[key]);
  bool flag(String key) => _bool(data[key]);
}

class WorkspaceCalendar {
  /// Keyed `yyyy-MM-dd`; a day with nothing on it has no key.
  final Map<String, List<WorkspaceEvent>> events;

  const WorkspaceCalendar({this.events = const {}});

  factory WorkspaceCalendar.fromJson(Map<String, dynamic> json) =>
      WorkspaceCalendar(
        events: {
          for (final entry in _map(json['events']).entries)
            entry.key: _list(entry.value, WorkspaceEvent.fromJson),
        },
      );
}

// ── Requests ────────────────────────────────────────────────────────────────

/// Something the caller submitted that somebody else still has to act on.
class WorkspaceRequest {
  /// `leave_request`, `attendance_regularization`, `employee_loan` or
  /// `salary_advance`.
  final String kind;
  final String label;
  final int recordId;
  final String title;
  final String subtitle;
  final String state;
  final DateTime? submittedAt;
  final String? deepLink;

  const WorkspaceRequest({
    required this.kind,
    required this.label,
    required this.recordId,
    required this.title,
    this.subtitle = '',
    this.state = 'Pending',
    this.submittedAt,
    this.deepLink,
  });

  factory WorkspaceRequest.fromJson(Map<String, dynamic> json) =>
      WorkspaceRequest(
        kind: _string(json['kind']),
        label: _string(json['label']),
        recordId: _int(json['record_id']),
        title: _string(json['title']),
        subtitle: _string(json['subtitle']),
        state: _string(json['state'], 'Pending'),
        submittedAt: _date(json['submitted_at']),
        deepLink: _text(json['deep_link']),
      );

  static List<WorkspaceRequest> listFrom(Map<String, dynamic> json) {
    final rows = _list(json['rows'], WorkspaceRequest.fromJson).toList();
    rows.sort(
      (a, b) => (b.submittedAt ?? DateTime(0)).compareTo(
        a.submittedAt ?? DateTime(0),
      ),
    );
    return rows;
  }
}

// ── Leave ───────────────────────────────────────────────────────────────────

class WorkspaceLeavePolicy {
  final int id;
  final String leaveType;
  final double available;
  final double allocated;
  final double used;
  final double carryForward;
  final bool isPaid;

  const WorkspaceLeavePolicy({
    required this.id,
    required this.leaveType,
    this.available = 0,
    this.allocated = 0,
    this.used = 0,
    this.carryForward = 0,
    this.isPaid = true,
  });

  factory WorkspaceLeavePolicy.fromJson(Map<String, dynamic> json) =>
      WorkspaceLeavePolicy(
        id: _int(json['leave_policy_id']),
        leaveType: _string(json['leave_type']),
        available: _double(json['available']),
        allocated: _double(json['allocated']),
        used: _double(json['used']),
        carryForward: _double(json['carry_forward']),
        isPaid: json['is_paid'] != false,
      );
}

class WorkspaceUpcomingLeave {
  final int recordId;
  final String leaveType;
  final DateTime? from;
  final DateTime? to;
  final double days;
  final String status;
  final int startsInDays;

  const WorkspaceUpcomingLeave({
    required this.recordId,
    required this.leaveType,
    this.from,
    this.to,
    this.days = 0,
    this.status = '',
    this.startsInDays = 0,
  });

  factory WorkspaceUpcomingLeave.fromJson(Map<String, dynamic> json) =>
      WorkspaceUpcomingLeave(
        recordId: _int(json['record_id']),
        leaveType: _string(json['leave_type']),
        from: _date(json['from']),
        to: _date(json['to']),
        days: _double(json['days']),
        status: _string(json['status']),
        startsInDays: _int(json['starts_in_days']),
      );
}

class WorkspaceLeave {
  final int year;
  final double totalAvailable;
  final String basis;
  final String? note;
  final List<WorkspaceLeavePolicy> policies;
  final Map<String, int> byStatus;

  /// January to December.
  final List<MapEntry<String, double>> usageByMonth;
  final List<MapEntry<String, double>> usageByPolicy;
  final List<WorkspaceUpcomingLeave> upcoming;

  const WorkspaceLeave({
    this.year = 0,
    this.totalAvailable = 0,
    this.basis = 'balances',
    this.note,
    this.policies = const [],
    this.byStatus = const {},
    this.usageByMonth = const [],
    this.usageByPolicy = const [],
    this.upcoming = const [],
  });

  factory WorkspaceLeave.fromJson(Map<String, dynamic> json) {
    final balances = _map(json['balances']);
    return WorkspaceLeave(
      year: _int(balances['year'], _int(json['year'])),
      totalAvailable: _double(balances['total_available']),
      basis: _string(balances['basis'], 'balances'),
      note: _text(balances['note']),
      policies: _list(balances['policies'], WorkspaceLeavePolicy.fromJson),
      byStatus: _counts(json['by_status']),
      usageByMonth: _list(
        json['usage_by_month'],
        (row) => MapEntry(_string(row['month']), _double(row['days'])),
      ),
      usageByPolicy: _list(
        json['usage_by_policy'],
        (row) => MapEntry(_string(row['leave_type']), _double(row['days'])),
      ),
      upcoming: _list(json['upcoming'], WorkspaceUpcomingLeave.fromJson),
    );
  }
}

// ── Pay ─────────────────────────────────────────────────────────────────────

/// One chip of the pay period strip.
class WorkspacePayPeriodChip {
  final int id;
  final String name;
  final DateTime? from;

  /// `PAID`, `APPROVED`, `ON_HOLD`, `CALCULATED` or `FORECAST`.
  final String state;
  final bool isCurrent;
  final bool isSelected;

  /// Only for a decided period (paid, approved or held).
  final double? net;

  const WorkspacePayPeriodChip({
    required this.id,
    required this.name,
    this.from,
    this.state = 'FORECAST',
    this.isCurrent = false,
    this.isSelected = false,
    this.net,
  });

  factory WorkspacePayPeriodChip.fromJson(Map<String, dynamic> json) =>
      WorkspacePayPeriodChip(
        id: _int(json['id']),
        name: _string(json['name']),
        from: _date(json['from']),
        state: _string(json['state'], 'FORECAST'),
        isCurrent: _bool(json['is_current']),
        isSelected: _bool(json['is_selected']),
        net: _doubleOrNull(json['net']),
      );
}

class WorkspaceDeduction {
  final String description;
  final String? explanation;
  final String? formula;
  final double amount;

  const WorkspaceDeduction({
    required this.description,
    this.explanation,
    this.formula,
    this.amount = 0,
  });

  factory WorkspaceDeduction.fromJson(Map<String, dynamic> json) =>
      WorkspaceDeduction(
        description: _string(json['description'] ?? json['label']),
        explanation: _text(json['explanation']),
        formula: _text(json['formula']),
        amount: _double(json['amount']),
      );
}

class WorkspaceRecovery {
  /// `loan` or `advance`.
  final String kind;
  final String description;
  final double amount;
  final double? remainingBalance;
  final String? deepLink;

  const WorkspaceRecovery({
    required this.kind,
    required this.description,
    this.amount = 0,
    this.remainingBalance,
    this.deepLink,
  });

  factory WorkspaceRecovery.fromJson(Map<String, dynamic> json) =>
      WorkspaceRecovery(
        kind: _string(json['kind']),
        description: _string(json['description']),
        amount: _double(json['amount']),
        remainingBalance: _doubleOrNull(json['remaining_balance']),
        deepLink: _text(json['deep_link']),
      );
}

/// Something the projection had to assume, or a warning about it.
class WorkspacePayNote {
  final String code;
  final String message;

  const WorkspacePayNote({this.code = '', required this.message});

  factory WorkspacePayNote.fromJson(Map<String, dynamic> json) =>
      WorkspacePayNote(
        code: _string(json['code']),
        message: _string(json['message']),
      );
}

/// Where the money of a decided period is (`mode: ACTUAL` only).
class WorkspacePayStatement {
  final String state;
  final DateTime? paymentDate;
  final double paid;
  final double outstanding;
  final String? payrollRunName;

  const WorkspacePayStatement({
    this.state = 'PAID',
    this.paymentDate,
    this.paid = 0,
    this.outstanding = 0,
    this.payrollRunName,
  });

  factory WorkspacePayStatement.fromJson(Map<String, dynamic> json) =>
      WorkspacePayStatement(
        state: _string(json['state'], 'PAID'),
        paymentDate: _date(json['payment_date']),
        paid: _double(json['paid']),
        outstanding: _double(json['outstanding']),
        payrollRunName: _text(_map(json['payroll_run'])['name']),
      );
}

class WorkspacePayForecast {
  final int? payPeriodId;
  final String payPeriodName;
  final bool hasForecast;

  /// Why there is nothing to forecast.
  final String? reason;
  final String? scenario;

  /// True once the period is approved or paid: the figures are the payslip's.
  final bool isActual;

  /// Net pay; null on the attendance-only estimate of an older server.
  final double? net;
  final double gross;
  final double grossPay;
  final double dailyWage;
  final double projectedBeforeTax;
  final double attendanceDeductionTotal;
  final double regularDeductionTotal;
  final double arrearsTotal;
  final double taxPaid;
  final bool taxUnavailable;
  final List<WorkspaceDeduction> attendanceDeductions;
  final int regularDeductionCount;
  final bool messEstimated;
  final List<WorkspaceRecovery> loans;
  final List<WorkspaceRecovery> advances;
  final double loanTotal;
  final double advanceTotal;
  final List<WorkspacePayNote> notes;
  final List<String> excludes;
  final String? disclaimer;
  final WorkspacePayStatement? statement;
  final int? workingDays;
  final double unpaidDays;
  final int absentDays;
  final String? earlyPayoutLink;
  final List<WorkspacePayPeriodChip> periods;

  const WorkspacePayForecast({
    this.payPeriodId,
    this.payPeriodName = '',
    this.hasForecast = false,
    this.reason,
    this.scenario,
    this.isActual = false,
    this.net,
    this.gross = 0,
    this.grossPay = 0,
    this.dailyWage = 0,
    this.projectedBeforeTax = 0,
    this.attendanceDeductionTotal = 0,
    this.regularDeductionTotal = 0,
    this.arrearsTotal = 0,
    this.taxPaid = 0,
    this.taxUnavailable = false,
    this.attendanceDeductions = const [],
    this.regularDeductionCount = 0,
    this.messEstimated = false,
    this.loans = const [],
    this.advances = const [],
    this.loanTotal = 0,
    this.advanceTotal = 0,
    this.notes = const [],
    this.excludes = const [],
    this.disclaimer,
    this.statement,
    this.workingDays,
    this.unpaidDays = 0,
    this.absentDays = 0,
    this.earlyPayoutLink,
    this.periods = const [],
  });

  /// The payroll engine's own figure, as opposed to the attendance estimate.
  bool get isProjected => hasForecast && net != null;
  double get recoveryTotal => loanTotal + advanceTotal;

  factory WorkspacePayForecast.fromJson(Map<String, dynamic> json) {
    final period = _map(json['pay_period']);
    final recoveries = _map(json['upcoming_recoveries']);
    final tax = _map(json['tax']);
    final dayCounts = _map(json['day_counts']);
    final regular = _list(
      json['deductions'],
      (row) => row,
    ).where((row) => row['family'] == 'regular_deductions').toList();
    return WorkspacePayForecast(
      payPeriodId: period['id'] == null ? null : _int(period['id']),
      payPeriodName: _string(period['name']),
      hasForecast: _bool(json['has_forecast']),
      reason: _text(json['reason']),
      scenario: _text(json['scenario']),
      isActual: json['mode'] == 'ACTUAL',
      net: _doubleOrNull(json['net']),
      gross: _double(json['gross']),
      grossPay: _double(json['gross_pay']),
      dailyWage: _double(json['daily_wage']),
      projectedBeforeTax: _double(json['projected_before_tax']),
      attendanceDeductionTotal: _double(json['attendance_deduction_total']),
      regularDeductionTotal: _double(json['regular_deduction_total']),
      arrearsTotal: _double(json['arrears_total']),
      taxPaid: _double(tax['paid']),
      taxUnavailable: _bool(tax['unavailable']),
      attendanceDeductions: _list(
        json['attendance_deductions'],
        WorkspaceDeduction.fromJson,
      ),
      regularDeductionCount: regular.length,
      messEstimated: regular.any((row) => _bool(row['estimated'])),
      loans: _list(recoveries['loans'], WorkspaceRecovery.fromJson),
      advances: _list(recoveries['advances'], WorkspaceRecovery.fromJson),
      loanTotal: _double(recoveries['loan_total']),
      advanceTotal: _double(recoveries['advance_total']),
      notes: [
        ..._list(json['assumptions'], WorkspacePayNote.fromJson),
        ..._list(json['warnings'], WorkspacePayNote.fromJson),
      ],
      excludes: json['excludes'] is List
          ? (json['excludes'] as List).map((e) => e.toString()).toList()
          : const [],
      disclaimer: _text(json['disclaimer']),
      statement: json['statement'] is Map
          ? WorkspacePayStatement.fromJson(_map(json['statement']))
          : null,
      workingDays: dayCounts['working_days'] == null
          ? null
          : _int(dayCounts['working_days']),
      unpaidDays: _double(dayCounts['unpaid_days']),
      absentDays: _int(dayCounts['absent']),
      earlyPayoutLink: _text(json['early_payout_link']),
      periods: _list(json['periods'], WorkspacePayPeriodChip.fromJson),
    );
  }
}

/// A pay period the caller has a downloadable statement for.
class WorkspacePayslip {
  final int payPeriodId;
  final String periodName;
  final DateTime? paymentDate;
  final double netSalary;
  final bool isPaid;

  const WorkspacePayslip({
    required this.payPeriodId,
    required this.periodName,
    this.paymentDate,
    this.netSalary = 0,
    this.isPaid = false,
  });

  factory WorkspacePayslip.fromJson(Map<String, dynamic> json) =>
      WorkspacePayslip(
        payPeriodId: _int(json['pay_period_id']),
        periodName: _string(json['period_name']),
        paymentDate: _date(json['payment_date']),
        netSalary: _double(json['net_salary']),
        isPaid: _bool(json['is_paid']),
      );

  static List<WorkspacePayslip> listFrom(Map<String, dynamic> json) =>
      _list(json['periods'], WorkspacePayslip.fromJson);
}
