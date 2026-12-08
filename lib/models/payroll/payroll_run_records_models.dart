// A payroll run's records: the "Summary of Salary" page and the editable
// record sheet. The sheet's row is the record serializer's JSON kept as it
// arrived (the update route wants whole rows back, and every family of
// `{component name: amount}` blobs has its own column), with typed reads on
// top. Columns are derived from what the rows carry, as the web's
// `recordDynamicKeys` / `usePayrollSpreadsheetConfig` do.

import 'package:intl/intl.dart';

import 'payroll_run_simulation_models.dart';

double _asDouble(dynamic v) {
  if (v is num) return v.toDouble();
  return double.tryParse(v?.toString().replaceAll(',', '') ?? '') ?? 0;
}

int _asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

String _asString(dynamic v) => v?.toString() ?? '';

Map<String, dynamic> _asMap(dynamic v) =>
    v is Map ? v.cast<String, dynamic>() : <String, dynamic>{};

List<Map<String, dynamic>> _maps(dynamic v) {
  if (v is! List) return const [];
  return [
    for (final e in v)
      if (e is Map) e.cast<String, dynamic>(),
  ];
}

// ── Summary of Salary ───────────────────────────────────────────────────────

/// Whole taka with thousands separators and `-` for nothing, as the run
/// export's summary page prints it (`{v:,.0f}` rounds half to even).
String payrollSummaryAmount(dynamic value) {
  final cents = (_asDouble(value) * 100).round();
  if (cents == 0) return '-';
  final sign = cents < 0 ? -1 : 1;
  final abs = cents.abs();
  var whole = abs ~/ 100;
  final rest = abs % 100;
  if (rest > 50 || (rest == 50 && whole.isOdd)) whole += 1;
  if (whole == 0) return '-';
  return NumberFormat('#,##0').format(sign * whole);
}

class PayrollRunSummaryColumn {
  final String key;
  final String header;

  const PayrollRunSummaryColumn({required this.key, required this.header});
}

class PayrollRunSummaryRow {
  final String label;
  final bool isTotal;

  /// A row of words ("Month: Oct'26"), repeated under every column.
  final bool isText;
  final String text;
  final Map<String, dynamic> values;
  final dynamic total;

  const PayrollRunSummaryRow({
    required this.label,
    this.isTotal = false,
    this.isText = false,
    this.text = '',
    this.values = const {},
    this.total,
  });

  factory PayrollRunSummaryRow.fromJson(Map<String, dynamic> json) {
    return PayrollRunSummaryRow(
      label: _asString(json['label']),
      isTotal: json['is_total'] == true,
      isText: json['is_text'] == true,
      text: _asString(json['text']),
      values: _asMap(json['values']),
      total: json['total'],
    );
  }

  String cell(String columnKey) =>
      isText ? text : payrollSummaryAmount(values[columnKey]);

  String get totalCell => isText ? text : payrollSummaryAmount(total);
}

class PayrollRunSummaryTable {
  final String title;
  final List<PayrollRunSummaryRow> rows;

  const PayrollRunSummaryTable({required this.title, required this.rows});

  factory PayrollRunSummaryTable.fromJson(Map<String, dynamic> json) {
    return PayrollRunSummaryTable(
      title: _asString(json['title']),
      rows: _maps(
        json['rows'],
      ).map(PayrollRunSummaryRow.fromJson).toList(growable: false),
    );
  }
}

/// The run's Summary of Salary, location by location.
class PayrollRunSummary {
  final String title;
  final String subtitle;
  final String companyName;
  final List<PayrollRunSummaryColumn> columns;
  final List<PayrollRunSummaryTable> tables;

  const PayrollRunSummary({
    this.title = 'Summary of Salary',
    this.subtitle = '',
    this.companyName = '',
    this.columns = const [],
    this.tables = const [],
  });

  factory PayrollRunSummary.fromJson(Map<String, dynamic> json) {
    final title = _asString(json['title']);
    return PayrollRunSummary(
      title: title.isEmpty ? 'Summary of Salary' : title,
      subtitle: _asString(json['subtitle']),
      companyName: _asString(json['company_name']),
      columns: _maps(json['columns'])
          .map(
            (c) => PayrollRunSummaryColumn(
              key: _asString(c['key']),
              header: _asString(c['header']),
            ),
          )
          .toList(growable: false),
      tables: _maps(
        json['tables'],
      ).map(PayrollRunSummaryTable.fromJson).toList(growable: false),
    );
  }

  bool get isEmpty => tables.isEmpty;
}

// ── Adding employees ────────────────────────────────────────────────────────

/// Someone who could still join an already-calculated run.
class PayrollAddableEmployee {
  final String employeeId;
  final String name;
  final String department;
  final String designation;
  final String location;

  const PayrollAddableEmployee({
    required this.employeeId,
    this.name = '',
    this.department = '',
    this.designation = '',
    this.location = '',
  });

  factory PayrollAddableEmployee.fromJson(Map<String, dynamic> json) {
    final payroll = _asString(json['payroll_location']);
    return PayrollAddableEmployee(
      employeeId: _asString(json['employee_id']),
      name: _asString(json['employee_full_name']),
      department: _asString(json['department']),
      designation: _asString(json['designation']),
      location: payroll.isNotEmpty
          ? payroll
          : _asString(json['working_location']),
    );
  }
}

class PayrollAddEmployeesResult {
  final String message;
  final List<String> errors;

  const PayrollAddEmployeesResult({this.message = '', this.errors = const []});

  factory PayrollAddEmployeesResult.fromJson(Map<String, dynamic> json) {
    return PayrollAddEmployeesResult(
      message: _asString(json['message']),
      errors: [
        for (final e in (json['errors'] is List ? json['errors'] as List : []))
          e.toString(),
      ],
    );
  }
}

// ── The record sheet ────────────────────────────────────────────────────────

/// The families of `{name: amount}` blobs an edit can land in.
const _moneyBlobs = {
  'allowances',
  'overtime',
  'bonuses',
  'attendance_deductions',
  'unpaid_attendance',
  'loan_deductions',
  'advance_deductions',
};

/// The unpaid amounts an operator can type over; every other unpaid figure is
/// derived. Matches the server's `OPERATOR_UNPAID_STATUSES`.
const payrollEditableUnpaid = {
  'Unpaid Days (Not Employed)',
  'Absent Deduction',
  'Unrecorded Deduction',
};

/// Rounds half away from zero to the whole taka, as the server does on save.
double payrollRoundTaka(double value) =>
    value.isNegative ? -(-value).roundToDouble() : value.roundToDouble();

/// One row of the sheet. Immutable: an edit gives back a new row.
class PayrollSheetRecord {
  final Map<String, dynamic> json;

  const PayrollSheetRecord(this.json);

  int get id => _asInt(json['id']);

  /// What the sheet, the search and the disbursement selection key a row by.
  String get employeeId {
    final display = _asString(json['employee_id_display']);
    return display.isNotEmpty ? display : _asString(json['employee']);
  }

  String get employeeName => _asString(json['employee_name']);
  String get designation => _asString(json['employee_designation']);
  String get department => _asString(json['employee_department']);
  String get workingLocation => _asString(json['employee_working_location']);
  String get payrollLocation => _asString(json['employee_payroll_location']);
  String get locationShort => _asString(json['employee_location_short']);
  int? get payrollLocationId => json['employee_payroll_location_id'] == null
      ? null
      : _asInt(json['employee_payroll_location_id']);
  String get remarks => _asString(json['remarks']);

  bool get isPaid => json['is_paid'] == true;
  bool get isEarned => _asString(json['salary_basis']) == 'EARNED';
  double get amountPaid => _asDouble(json['amount_paid']);

  double number(String field) => _asDouble(json[field]);

  Map<String, double> blob(String field) {
    final value = json[field];
    if (value is! Map) return const {};
    return {for (final e in value.entries) '${e.key}': _asDouble(e.value)};
  }

  double blobValue(String field, String key) {
    final value = json[field];
    return value is Map ? _asDouble(value[key]) : 0;
  }

  bool hasKey(String field, String key) {
    final value = json[field];
    return value is Map && value.containsKey(key);
  }

  double blobTotal(String field) =>
      blob(field).values.fold(0.0, (a, b) => a + b);

  double carriedFor(String family) {
    final byFamily = json['carried_by_family'];
    if (byFamily is! Map) return 0;
    final keys = byFamily[family];
    if (keys is! Map) return 0;
    return keys.values.fold(0.0, (a, b) => a + _asDouble(b));
  }

  /// What this record hands to the next period (see
  /// [PayrollSimulationRecord.carriedToNextPeriod]).
  Map<String, double> get carriedToNextPeriod {
    final carried = <String, double>{};
    void add(String key, double amount) {
      if (amount > 0) carried[key] = (carried[key] ?? 0) + amount;
    }

    blob('outstanding_deductions_for_current_month').forEach(add);
    final paid = blob('outstanding_deductions');
    blob('arrears_owed_at_period_start').forEach((key, value) {
      add(key, value - (paid['Paid $key'] ?? 0));
    });
    return carried;
  }

  double get totalBenefits =>
      blobTotal('allowances') +
      blobTotal('overtime') +
      blobTotal('bonuses') +
      blobTotal('remaining_amount_after_company_tax_policy');

  /// The simulation's view of the same JSON, for the line-items, outstanding
  /// and component-breakdown sheets the simulation already has.
  PayrollSimulationRecord toSimulation() =>
      PayrollSimulationRecord.fromJson(json);

  // ── Days ──

  double get totalDays => number('total_days_in_the_month');

  /// A day count outside the month.
  bool dayOutOfRange(String field) {
    final value = number(field);
    return value < 0 || value > totalDays;
  }

  /// The identity the server enforces on save: what the five editable counts
  /// and leave add up to cannot exceed the period's working days.
  String? get dayError {
    final worked =
        number('days_present') +
        number('days_late') +
        number('days_half_day') +
        number('days_on_leave') +
        number('days_absent');
    final working = number('total_working_days');
    if (worked > working) {
      return 'Present, late, half day, leave and absent add up to '
          '${worked.toStringAsFixed(0)}, which is more than the '
          '${working.toStringAsFixed(0)} working days in this pay period.';
    }
    return null;
  }

  /// The whole-day check the sheet colours a row red for.
  bool get hasDayMismatch {
    final holidays = number('weekly_holidays') + number('special_holidays');
    final sum =
        number('days_present') +
        number('days_half_day') +
        number('days_late') +
        number('days_absent') +
        number('days_on_leave') +
        number('days_unrecorded') +
        holidays;
    if (sum == 0) return false;
    return sum + number('unpaid_days') != totalDays;
  }

  // ── Editing ──

  /// A copy with one cell changed. [value] is a number for amounts and day
  /// counts, text for remarks, the location id for a location pick.
  PayrollSheetRecord withValue(String field, String? subkey, Object value) {
    final next = <String, dynamic>{...json};
    if (subkey != null) {
      final blob = <String, dynamic>{
        ...?(json[field] as Map?)?.cast<String, dynamic>(),
      };
      blob[subkey] = value;
      next[field] = blob;
      // A full-salary row keeps these amounts in the deductions, which is what
      // the server reads there; an earned row keeps them as unpaid pay.
      if (field == 'unpaid_attendance' &&
          payrollEditableUnpaid.contains(subkey) &&
          !isEarned) {
        next['attendance_deductions'] = {
          ...?(json['attendance_deductions'] as Map?)?.cast<String, dynamic>(),
          subkey: value,
        };
      }
    } else {
      next[field] = value;
    }
    return PayrollSheetRecord(next);
  }

  /// A copy placed at another salary location (the names follow the id so the
  /// row reads right before the save answers).
  PayrollSheetRecord withLocation({
    required int id,
    required String name,
    required String shortName,
  }) {
    return PayrollSheetRecord({
      ...json,
      'employee_payroll_location_id': id,
      'employee_payroll_location': name,
      'employee_location_short': shortName,
    });
  }

  /// The row as the update route reads it. The server prices gross, tax and
  /// the deduction waterfall itself, so only what the operator owns goes
  /// back: a loan, advance or attendance figure identical to the stored one
  /// is read as an echo and dropped there, and any other is kept as typed.
  ///
  /// So with [stored] (the row as the server last answered it) those dicts go
  /// as stored, with only the cells in [typed] (oldest first) on top. This row
  /// itself can hold older figures: an edit made while a save is out.
  Map<String, dynamic> savePayload({
    PayrollSheetRecord? stored,
    List<(String field, String? subkey)> typed = const [],
  }) {
    Object? copyOf(String field) {
      final value = json[field];
      return value is Map
          ? <String, dynamic>{
              for (final e in value.entries) '${e.key}': e.value,
            }
          : value;
    }

    final cells = <String, Set<String>>{};
    for (final (field, subkey) in typed) {
      if (subkey != null) {
        (cells[field] ??= {}).add(subkey);
        if (field == 'unpaid_attendance' && !isEarned) {
          (cells['attendance_deductions'] ??= {}).add(subkey);
        }
      } else if (field == 'base_salary' || field.startsWith('days_')) {
        // A later day count or salary re-prices an amount typed before it,
        // except the not-employed days (the web's `repricesUnpaid`).
        for (final dict in ['unpaid_attendance', 'attendance_deductions']) {
          cells[dict]?.removeWhere(
            (key) =>
                key != 'Unpaid Days (Not Employed)' &&
                payrollEditableUnpaid.contains(key),
          );
        }
      }
    }

    Object? echoOf(String field) {
      if (stored == null) return copyOf(field);
      return <String, dynamic>{
        ...?(stored.json[field] as Map?)?.cast<String, dynamic>(),
        for (final key in cells[field] ?? const <String>{})
          if (hasKey(field, key)) key: (json[field] as Map)[key],
      };
    }

    return {
      'id': id,
      'employee_id_display': employeeId,
      'employee_name': employeeName,
      'base_salary': json['base_salary'],
      'days_present': _asInt(json['days_present']),
      'days_absent': _asInt(json['days_absent']),
      'days_late': _asInt(json['days_late']),
      'days_half_day': _asInt(json['days_half_day']),
      'days_on_leave': _asInt(json['days_on_leave']),
      'overtime_hours': json['overtime_hours'] ?? 0,
      'allowances': copyOf('allowances') ?? {},
      'overtime': copyOf('overtime') ?? {},
      'bonuses': copyOf('bonuses') ?? {},
      'attendance_deductions': echoOf('attendance_deductions') ?? {},
      'unpaid_attendance': echoOf('unpaid_attendance') ?? {},
      'loan_deductions': echoOf('loan_deductions') ?? {},
      'advance_deductions': echoOf('advance_deductions') ?? {},
      'outstanding_deductions_for_current_month':
          echoOf('outstanding_deductions_for_current_month') ?? {},
      'employee_payroll_location_id': json['employee_payroll_location_id'],
      'remarks': remarks,
    };
  }

  /// Search across what the web's sheet search reads.
  bool matches(String query) {
    final term = query.trim().toLowerCase();
    if (term.isEmpty) return true;
    return [
      employeeName,
      employeeId,
      department,
      designation,
      locationShort,
      workingLocation,
    ].any((v) => v.toLowerCase().contains(term));
  }
}

/// Whether [field] holds money (rounded to the whole taka on save).
bool payrollFieldIsMoney(String field) =>
    field == 'base_salary' || _moneyBlobs.contains(field);

// ── Dynamic keys ────────────────────────────────────────────────────────────

/// Every component key present across the rows, by family and in the order
/// the deductions were applied (the web's `buildDynamicKeys`).
class PayrollSheetKeys {
  final List<String> allowances;
  final List<String> overtime;
  final List<String> bonuses;
  final List<String> attendanceDeductions;
  final List<String> loanDeductions;
  final List<String> advanceDeductions;
  final List<String> outstandingCurrentMonth;
  final List<String> leave;
  final List<String> remainingTax;
  final List<String> regularDeductions;
  final List<String> arrearsOwed;
  final Set<String> carriedFamilies;

  const PayrollSheetKeys({
    this.allowances = const [],
    this.overtime = const [],
    this.bonuses = const [],
    this.attendanceDeductions = const [],
    this.loanDeductions = const [],
    this.advanceDeductions = const [],
    this.outstandingCurrentMonth = const [],
    this.leave = const [],
    this.remainingTax = const [],
    this.regularDeductions = const [],
    this.arrearsOwed = const [],
    this.carriedFamilies = const {},
  });
}

/// The per-record `deduction_order` payloads merged into one order.
Map<String, List<String>> payrollSheetDeductionOrder(
  List<PayrollSheetRecord> records,
) {
  final merged = {
    for (final family in payrollDeductionFamilyOrder) family: <String>[],
  };
  for (final record in records) {
    final order = record.json['deduction_order'];
    if (order is! Map) continue;
    for (final family in payrollDeductionFamilyOrder) {
      final keys = order[family];
      if (keys is! List) continue;
      final target = merged[family]!;
      for (final key in keys) {
        if (!target.contains('$key')) target.add('$key');
      }
    }
  }
  return merged;
}

PayrollSheetKeys buildPayrollSheetKeys(List<PayrollSheetRecord> records) {
  Set<String> keysOf(String field, {bool original = false}) => {
    for (final r in records)
      ...r.blob(original ? 'original_$field' : field).keys,
  };

  final order = payrollSheetDeductionOrder(records);

  // Absent, Late and Unrecorded always have a column.
  final attendance = <String>{
    'Absent Deduction',
    'Late Deduction',
    'Unrecorded Deduction',
    ...keysOf('attendance_deductions'),
    ...keysOf('attendance_deductions', original: true),
    ...keysOf('unpaid_attendance'),
  };
  final outstanding = <String>{
    for (final r in records) ...r.carriedToNextPeriod.keys,
    ...keysOf('outstanding_deductions_for_current_month', original: true),
  };
  final carried = <String>{};
  for (final r in records) {
    final byFamily = r.json['carried_by_family'];
    if (byFamily is! Map) continue;
    for (final e in byFamily.entries) {
      final keys = e.value;
      if (keys is Map && keys.values.any((v) => _asDouble(v) > 0)) {
        carried.add('${e.key}');
      }
    }
  }

  final sourceOrder = [
    for (final family in payrollDeductionFamilyOrder)
      for (final key in order[family] ?? const <String>[]) 'Outstanding $key',
  ];

  return PayrollSheetKeys(
    allowances: keysOf('allowances').toList(),
    overtime: keysOf('overtime').toList(),
    bonuses: keysOf('bonuses').toList(),
    attendanceDeductions: payrollOrderWithinFamily(attendance, [
      'Unpaid Days (Not Employed)',
      'Absent Deduction',
      'Late Deduction',
      'Unrecorded Deduction',
      ...?order['attendance_deductions'],
    ]),
    loanDeductions: payrollOrderWithinFamily({
      ...keysOf('loan_deductions'),
      ...keysOf('loan_deductions', original: true),
    }, order['loan_deductions'] ?? const []),
    advanceDeductions: payrollOrderWithinFamily({
      ...keysOf('advance_deductions'),
      ...keysOf('advance_deductions', original: true),
    }, order['advance_deductions'] ?? const []),
    outstandingCurrentMonth: payrollOrderWithinFamily(outstanding, sourceOrder),
    leave: {for (final r in records) ...r.blob('leave').keys}.toList(),
    remainingTax: keysOf('remaining_amount_after_company_tax_policy').toList(),
    regularDeductions: payrollOrderWithinFamily({
      ...keysOf('regular_deductions'),
      ...keysOf('regular_deductions', original: true),
    }, order['regular_deductions'] ?? const []),
    arrearsOwed: payrollOrderWithinFamily({
      for (final r in records) ...r.blob('arrears_owed_at_period_start').keys,
    }, sourceOrder),
    carriedFamilies: carried,
  );
}

bool payrollIsMessFooding(String name) =>
    name.trim().toLowerCase() == 'mess fooding';

// ── Columns ─────────────────────────────────────────────────────────────────

enum PayrollColumnKind {
  /// A read-only value.
  value,

  /// Typed into: an amount, a day count or text.
  input,

  /// The salary-location picker.
  location,

  /// A button that opens the row's outstanding items.
  outstanding,

  /// A button that opens the row's line items.
  lineItems,

  /// The disbursement tick (or PAID).
  disbursed,

  /// Recalculate and delete.
  actions,
}

class PayrollSheetColumn {
  final String key;
  final String header;

  /// The header group it sits under.
  final String category;
  final double width;
  final PayrollColumnKind kind;

  /// Left-aligned text (names), otherwise numbers sit right and counts centre.
  final bool alignStart;
  final bool bold;

  /// The label for the cell when it is read-only.
  final String Function(PayrollSheetRecord r)? text;

  /// An input column's target: [field] (and [subkey] inside a blob).
  final String? field;
  final String? subkey;
  final bool isText;
  final bool isDay;
  final bool needsSalaryPermission;

  /// A cell on this column that is information only on this row.
  final bool Function(PayrollSheetRecord r)? staticFor;

  /// What an input cell holds, when it is not simply its field (an attendance
  /// amount lives in different blobs on an earned and a full-salary row).
  final double Function(PayrollSheetRecord r)? read;

  /// Spans the group row too (a lone, self-describing column).
  final bool tall;

  const PayrollSheetColumn({
    required this.key,
    required this.header,
    required this.category,
    required this.width,
    this.kind = PayrollColumnKind.value,
    this.alignStart = false,
    this.bold = false,
    this.text,
    this.field,
    this.subkey,
    this.isText = false,
    this.isDay = false,
    this.needsSalaryPermission = false,
    this.staticFor,
    this.read,
    this.tall = false,
  });

  bool get isInput => kind == PayrollColumnKind.input;

  /// The number an input cell holds on [r].
  double readValue(PayrollSheetRecord r) {
    final custom = read;
    if (custom != null) return custom(r);
    final f = field;
    if (f == null) return 0;
    final k = subkey;
    return k == null ? r.number(f) : r.blobValue(f, k);
  }

  /// The text an input cell shows and its editor starts from.
  String textOf(PayrollSheetRecord r) {
    if (isText) return r.remarks;
    final value = readValue(r);
    if (isDay) return _dayText(value);
    return payrollCellMoney(value);
  }

  /// The editor's starting text: no grouping, no trailing zeros.
  String editTextOf(PayrollSheetRecord r) {
    if (isText) return r.remarks;
    final value = readValue(r);
    return value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toString();
  }
}

const Map<String, String> payrollSheetCategoryLabels = {
  'info': 'General Information',
  'attendance': 'Attendance',
  'leave': 'Leave',
  'allowance': 'Benefits (৳)',
  'attendance_deductions': 'Absent/Late Deduction (৳)',
  'ded_attendance': 'Attendance Arrears (৳)',
  'ded_tax': 'TDS (৳)',
  'ded_mess': 'Mess Fooding (৳)',
  'other_deductions': 'Other Deductions (৳)',
  'ded_loan': 'Loan (৳)',
  'ded_advance': 'Advance (৳)',
  'ded_unclassified': 'Other Arrears (৳)',
  'arrears_owed': 'Owed Coming In (৳)',
  'outstanding_this_month': 'Carried to Next Period (৳)',
};

final NumberFormat _cellMoney = NumberFormat('#,##0.00');

/// A money cell: two decimals, never negative, as the web's sheet prints it.
String payrollCellMoney(num value) => _cellMoney.format(value < 0 ? 0 : value);

String _dayText(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

/// Whether [key]'s attendance cell is unpaid salary on this row — shown for
/// information, never deducted (an earned-pay row's days not paid).
bool payrollIsUnpaidAttendanceCell(PayrollSheetRecord r, String key) =>
    r.isEarned &&
    key != 'Late Deduction' &&
    !payrollEditableUnpaid.contains(key) &&
    !r.hasKey('attendance_deductions', key);

/// Every column of the sheet for these rows, in order. Frozen (pinned) and
/// hidden columns are applied by the caller.
List<PayrollSheetColumn> buildPayrollSheetColumns(
  PayrollSheetKeys keys, {
  required bool isApproved,
  required bool canEditSalary,
  required bool showActions,
  required bool hasLocations,
}) {
  final columns = <PayrollSheetColumn>[];

  columns.addAll([
    PayrollSheetColumn(
      key: 'employee_id',
      header: 'Employee ID',
      category: 'info',
      width: 96,
      alignStart: true,
      bold: true,
      tall: true,
      text: (r) => r.employeeId,
    ),
    PayrollSheetColumn(
      key: 'employee_name',
      header: 'Name',
      category: 'info',
      width: 168,
      alignStart: true,
      bold: true,
      tall: true,
      text: (r) => r.employeeName,
    ),
    PayrollSheetColumn(
      key: 'employee_location_short',
      header: 'Salary Location',
      category: 'info',
      width: 132,
      kind: hasLocations ? PayrollColumnKind.location : PayrollColumnKind.value,
      text: (r) => r.locationShort.isEmpty ? '—' : r.locationShort,
    ),
    PayrollSheetColumn(
      key: 'employee_designation',
      header: 'Designation',
      category: 'info',
      width: 130,
      alignStart: true,
      text: (r) => r.designation.isEmpty ? '—' : r.designation,
    ),
    PayrollSheetColumn(
      key: 'employee_working_location',
      header: 'Working Location',
      category: 'info',
      width: 150,
      alignStart: true,
      text: (r) => r.workingLocation.isEmpty ? '—' : r.workingLocation,
    ),
    PayrollSheetColumn(
      key: 'employee_joining_date',
      header: 'Joining Date',
      category: 'info',
      width: 108,
      text: (r) {
        final raw = _asString(r.json['employee_joining_date']);
        final date = DateTime.tryParse(raw);
        return date == null
            ? (raw.isEmpty ? '—' : raw)
            : _joinFormat.format(date);
      },
    ),
  ]);

  PayrollSheetColumn benefit(String field, String prefix, String k) =>
      PayrollSheetColumn(
        key: '${prefix}_$k',
        header: k,
        category: 'allowance',
        width: 112,
        kind: PayrollColumnKind.input,
        field: field,
        subkey: k,
      );
  for (final k in keys.allowances) {
    columns.add(benefit('allowances', 'allowance', k));
  }
  for (final k in keys.overtime) {
    columns.add(benefit('overtime', 'overtime', k));
  }
  for (final k in keys.bonuses) {
    columns.add(benefit('bonuses', 'bonus', k));
  }
  // The server does not read these back, so they are shown, not typed into.
  for (final k in keys.remainingTax) {
    columns.add(
      PayrollSheetColumn(
        key: 'remaining_tax_$k',
        header: k,
        category: 'allowance',
        width: 112,
        text: (r) => payrollCellMoney(
          r.blobValue('remaining_amount_after_company_tax_policy', k),
        ),
      ),
    );
  }
  columns.add(
    PayrollSheetColumn(
      key: 'total_benefits',
      header: 'Total Benefits (৳)',
      category: 'allowance',
      width: 124,
      bold: true,
      text: (r) => payrollCellMoney(r.totalBenefits),
    ),
  );

  columns.add(
    PayrollSheetColumn(
      key: 'base_salary',
      header: 'Monthly Salary (৳)',
      category: 'base_salary',
      width: 124,
      tall: true,
      kind: canEditSalary ? PayrollColumnKind.input : PayrollColumnKind.value,
      field: 'base_salary',
      needsSalaryPermission: true,
      text: (r) => payrollCellMoney(r.number('base_salary')),
    ),
  );

  columns.addAll([
    PayrollSheetColumn(
      key: 'total_days_in_the_month',
      header: 'Total Days',
      category: 'attendance',
      width: 88,
      text: (r) => _dayText(r.totalDays),
    ),
    PayrollSheetColumn(
      key: 'days_worked',
      header: 'Work Days',
      category: 'attendance',
      width: 88,
      text: (r) => _dayText(r.number('total_working_days')),
    ),
    PayrollSheetColumn(
      key: 'days_unrecorded',
      header: 'Unrecorded',
      category: 'attendance',
      width: 94,
      text: (r) => _dayText(r.number('days_unrecorded')),
    ),
    for (final (key, header, field) in const [
      ('days_present', 'Present', 'days_present'),
      ('days_half_day', 'Half Day', 'days_half_day'),
      ('days_absent', 'Absent', 'days_absent'),
      ('days_late', 'Late', 'days_late'),
    ])
      PayrollSheetColumn(
        key: key,
        header: header,
        category: 'attendance',
        width: 82,
        kind: PayrollColumnKind.input,
        field: field,
        isDay: true,
      ),
    PayrollSheetColumn(
      key: 'days_on_leave',
      header: 'On Leave',
      category: 'attendance',
      width: 84,
      text: (r) => _dayText(r.number('days_on_leave')),
    ),
    PayrollSheetColumn(
      key: 'holiday',
      header: 'Holiday',
      category: 'attendance',
      width: 84,
      text: (r) =>
          _dayText(r.number('weekly_holidays') + r.number('special_holidays')),
    ),
    PayrollSheetColumn(
      key: 'unpaid_days',
      header: 'Unpaid',
      category: 'attendance',
      width: 84,
      text: (r) => _dayText(r.number('unpaid_days')),
    ),
    PayrollSheetColumn(
      key: 'overtime_hours',
      header: 'Overtime Hours',
      category: 'attendance',
      width: 110,
      text: (r) {
        final hours = r.number('overtime_hours');
        if (hours == 0) return '0 hours';
        final whole = hours.floor();
        final minutes = ((hours - whole) * 60).round();
        return [
          if (whole > 0) '$whole hour${whole > 1 ? 's' : ''}',
          if (minutes > 0) '$minutes minutes',
        ].join(' ');
      },
    ),
  ]);

  for (final k in keys.leave) {
    columns.add(
      PayrollSheetColumn(
        key: 'leave_$k',
        header: k,
        category: 'leave',
        width: 92,
        text: (r) => _dayText(r.blobValue('leave', k)),
      ),
    );
  }
  columns.add(
    PayrollSheetColumn(
      key: 'total_leave',
      header: 'Total Leave',
      category: 'leave',
      width: 98,
      bold: true,
      text: (r) => _dayText(r.blobTotal('leave')),
    ),
  );

  // The [payrollEditableUnpaid] amounts and the late penalty are typed; any
  // other attendance amount on an earned row is information only.
  for (final k in keys.attendanceDeductions) {
    columns.add(
      PayrollSheetColumn(
        key: 'att_deduction_$k',
        header: k,
        category: 'attendance_deductions',
        width: 122,
        kind: PayrollColumnKind.input,
        field: payrollEditableUnpaid.contains(k)
            ? 'unpaid_attendance'
            : 'attendance_deductions',
        subkey: k,
        staticFor: (r) => payrollIsUnpaidAttendanceCell(r, k),
        read: (r) {
          if (payrollEditableUnpaid.contains(k)) {
            return r.isEarned
                ? r.blobValue('unpaid_attendance', k)
                : (r.hasKey('attendance_deductions', k)
                      ? r.blobValue('attendance_deductions', k)
                      : r.blobValue('unpaid_attendance', k));
          }
          return payrollIsUnpaidAttendanceCell(r, k)
              ? r.blobValue('unpaid_attendance', k)
              : r.blobValue('attendance_deductions', k);
        },
      ),
    );
  }

  columns.add(
    PayrollSheetColumn(
      key: 'total_income',
      header: 'Gross Salary (৳)',
      category: 'total_income',
      width: 124,
      tall: true,
      bold: true,
      text: (r) => payrollCellMoney(r.number('total_income')),
    ),
  );

  PayrollSheetColumn carriedColumn(String family, String category) =>
      PayrollSheetColumn(
        key: 'carried_$family',
        header: 'Carried',
        category: category,
        width: 100,
        text: (r) => payrollCellMoney(r.carriedFor(family)),
      );
  void familyTotal(
    String category,
    double Function(PayrollSheetRecord r) read,
  ) {
    if (columns.where((c) => c.category == category).length < 2) return;
    columns.add(
      PayrollSheetColumn(
        key: 'total_$category',
        header: 'Total',
        category: category,
        width: 110,
        bold: true,
        text: (r) => payrollCellMoney(read(r)),
      ),
    );
  }

  final regular = keys.regularDeductions;
  final mess = regular.where(payrollIsMessFooding).toList();
  final otherRegular = regular.where((k) => !payrollIsMessFooding(k)).toList();
  double messCurrent(PayrollSheetRecord r) =>
      mess.fold(0.0, (s, k) => s + r.blobValue('regular_deductions', k));

  if (keys.carriedFamilies.contains('ATTENDANCE')) {
    columns.add(carriedColumn('ATTENDANCE', 'ded_attendance'));
  }

  columns.add(carriedColumn('TAX', 'ded_tax'));
  columns.add(
    PayrollSheetColumn(
      key: 'tds_current',
      header: 'Current',
      category: 'ded_tax',
      width: 100,
      text: (r) => payrollCellMoney(r.blobTotal('tax_deductions')),
    ),
  );
  familyTotal(
    'ded_tax',
    (r) => r.carriedFor('TAX') + r.blobTotal('tax_deductions'),
  );

  columns.add(carriedColumn('MESS', 'ded_mess'));
  columns.add(
    PayrollSheetColumn(
      key: 'mess_current',
      header: 'Current',
      category: 'ded_mess',
      width: 100,
      text: (r) => payrollCellMoney(messCurrent(r)),
    ),
  );
  familyTotal('ded_mess', (r) => r.carriedFor('MESS') + messCurrent(r));

  if (keys.carriedFamilies.contains('OTHER_REGULAR')) {
    columns.add(carriedColumn('OTHER_REGULAR', 'other_deductions'));
  }
  for (final k in otherRegular) {
    columns.add(
      PayrollSheetColumn(
        key: 'regular_$k',
        header: k,
        category: 'other_deductions',
        width: 100,
        text: (r) => payrollCellMoney(r.blobValue('regular_deductions', k)),
      ),
    );
  }
  familyTotal(
    'other_deductions',
    (r) =>
        r.carriedFor('OTHER_REGULAR') +
        otherRegular.fold(
          0.0,
          (s, k) => s + r.blobValue('regular_deductions', k),
        ),
  );

  columns.add(carriedColumn('LOAN', 'ded_loan'));
  for (final k in keys.loanDeductions) {
    columns.add(
      PayrollSheetColumn(
        key: 'loan_deduction_$k',
        header: keys.loanDeductions.length > 1 ? 'Current — $k' : 'Current',
        category: 'ded_loan',
        width: 112,
        kind: PayrollColumnKind.input,
        field: 'loan_deductions',
        subkey: k,
      ),
    );
  }
  familyTotal(
    'ded_loan',
    (r) => r.carriedFor('LOAN') + r.blobTotal('loan_deductions'),
  );

  columns.add(carriedColumn('ADVANCE', 'ded_advance'));
  for (final k
      in keys.advanceDeductions.isEmpty
          ? const ['Advance Recovery']
          : keys.advanceDeductions) {
    columns.add(
      PayrollSheetColumn(
        key: 'advance_deduction_$k',
        header: 'Current',
        category: 'ded_advance',
        width: 112,
        kind: PayrollColumnKind.input,
        field: 'advance_deductions',
        subkey: k,
      ),
    );
  }
  familyTotal(
    'ded_advance',
    (r) => r.carriedFor('ADVANCE') + r.blobTotal('advance_deductions'),
  );

  if (keys.carriedFamilies.contains('UNCLASSIFIED')) {
    columns.add(carriedColumn('UNCLASSIFIED', 'ded_unclassified'));
  }

  columns.addAll([
    PayrollSheetColumn(
      key: 'total_deductions',
      header: 'Total (৳)',
      category: 'total_deductions',
      width: 120,
      tall: true,
      bold: true,
      text: (r) => payrollCellMoney(r.number('total')),
    ),
    PayrollSheetColumn(
      key: 'net_salary',
      header: 'Net Payable (৳)',
      category: 'net_wages',
      width: 124,
      tall: true,
      bold: true,
      text: (r) => payrollCellMoney(r.number('net_salary')),
    ),
    const PayrollSheetColumn(
      key: 'remarks',
      header: 'Remarks',
      category: 'summary',
      width: 170,
      tall: true,
      alignStart: true,
      kind: PayrollColumnKind.input,
      field: 'remarks',
      isText: true,
    ),
  ]);

  for (final k in keys.outstandingCurrentMonth) {
    columns.add(
      PayrollSheetColumn(
        key: 'outstanding_current_$k',
        header: k.replaceFirst(RegExp(r'^Outstanding '), ''),
        category: 'outstanding_this_month',
        width: 112,
        text: (r) => payrollCellMoney(r.carriedToNextPeriod[k] ?? 0),
      ),
    );
  }
  columns.add(
    PayrollSheetColumn(
      key: 'total_outstanding_current_month',
      header: 'Total Carried Forward (৳)',
      category: 'outstanding_this_month',
      width: 124,
      bold: true,
      text: (r) => payrollCellMoney(
        r.carriedToNextPeriod.values.fold(0.0, (a, b) => a + b),
      ),
    ),
  );

  for (final k in keys.arrearsOwed) {
    columns.add(
      PayrollSheetColumn(
        key: 'arrears_owed_$k',
        header: k,
        category: 'arrears_owed',
        width: 122,
        text: (r) =>
            payrollCellMoney(r.blobValue('arrears_owed_at_period_start', k)),
      ),
    );
  }
  if (keys.arrearsOwed.isNotEmpty) {
    columns.add(
      PayrollSheetColumn(
        key: 'total_arrears_owed',
        header: 'Total Owed (৳)',
        category: 'arrears_owed',
        width: 122,
        bold: true,
        text: (r) =>
            payrollCellMoney(r.blobTotal('arrears_owed_at_period_start')),
      ),
    );
  }

  columns.addAll([
    const PayrollSheetColumn(
      key: 'outstanding_items_col',
      header: 'Outstanding Items (৳)',
      category: 'outstanding_items',
      width: 150,
      tall: true,
      kind: PayrollColumnKind.outstanding,
    ),
    const PayrollSheetColumn(
      key: 'line_items_col',
      header: 'Line Items',
      category: 'line_items',
      width: 96,
      tall: true,
      kind: PayrollColumnKind.lineItems,
    ),
  ]);
  if (isApproved) {
    columns.add(
      const PayrollSheetColumn(
        key: 'disbursed',
        header: 'Disbursed',
        category: 'disbursed',
        width: 92,
        tall: true,
        kind: PayrollColumnKind.disbursed,
      ),
    );
  }
  if (showActions) {
    columns.add(
      const PayrollSheetColumn(
        key: 'action',
        header: 'Action',
        category: 'summary',
        width: 100,
        tall: true,
        kind: PayrollColumnKind.actions,
      ),
    );
  }
  return columns;
}

final DateFormat _joinFormat = DateFormat('dd MMM yyyy');

// ── Totals and breakdown ────────────────────────────────────────────────────

/// The five headline figures over the rows on screen.
class PayrollSheetTotals {
  final double baseSalary;
  final double grossPay;
  final double totalIncome;
  final double afterIncome;
  final double net;

  const PayrollSheetTotals({
    this.baseSalary = 0,
    this.grossPay = 0,
    this.totalIncome = 0,
    this.afterIncome = 0,
    this.net = 0,
  });

  factory PayrollSheetTotals.of(Iterable<PayrollSheetRecord> rows) {
    double base = 0, gross = 0, income = 0, after = 0, net = 0;
    double positive(double v) => v > 0 ? v : 0;
    for (final r in rows) {
      base += positive(r.number('base_salary'));
      gross += positive(r.number('gross_salary'));
      income += positive(r.number('total_income'));
      after += positive(r.number('total'));
      net += positive(r.number('net_salary'));
    }
    return PayrollSheetTotals(
      baseSalary: base,
      grossPay: gross,
      totalIncome: income,
      afterIncome: after,
      net: net,
    );
  }
}

typedef PayrollBreakdownRow = ({String label, double amount});

class PayrollBreakdownGroup {
  final String family;
  final String label;
  final List<PayrollBreakdownRow> rows;

  const PayrollBreakdownGroup({
    required this.family,
    required this.label,
    required this.rows,
  });

  double get subtotal => rows.fold(0, (s, r) => s + r.amount);
}

/// Where the money went, by family (the web's `buildSummaryBreakdown`).
class PayrollSheetBreakdown {
  final List<PayrollBreakdownRow> earnings;
  final List<PayrollBreakdownGroup> deductionGroups;
  final List<PayrollBreakdownRow> carriedForward;
  final List<PayrollBreakdownRow> unpaidDays;
  final double deductionsTotal;
  final int employeeCount;

  const PayrollSheetBreakdown({
    this.earnings = const [],
    this.deductionGroups = const [],
    this.carriedForward = const [],
    this.unpaidDays = const [],
    this.deductionsTotal = 0,
    this.employeeCount = 0,
  });

  double get earningsTotal => earnings.fold(0, (s, r) => s + r.amount);
  double get carriedForwardTotal =>
      carriedForward.fold(0, (s, r) => s + r.amount);
  double get unpaidDaysTotal => unpaidDays.fold(0, (s, r) => s + r.amount);
  double get familySum => deductionGroups.fold(0, (s, g) => s + g.subtotal);

  /// The per-family subtotals tie to the records' own total deductions.
  bool get reconciles => (familySum - deductionsTotal).abs() < 0.5;

  static const Map<String, String> familyLabels = {
    'attendance_deductions': 'Attendance',
    'regular_deductions': 'Regular Deductions',
    'tax_deductions': 'Tax',
    'loan_deductions': 'Loan Recovery',
    'advance_deductions': 'Advance Recovery',
    'outstanding_deductions': 'Arrears Recovered',
  };

  factory PayrollSheetBreakdown.of(List<PayrollSheetRecord> records) {
    final order = payrollSheetDeductionOrder(records);

    List<PayrollBreakdownRow> sumBy(
      Map<String, double> Function(PayrollSheetRecord r) read, [
      List<String> ordered = const [],
    ]) {
      final totals = <String, double>{};
      for (final r in records) {
        read(r).forEach((k, v) => totals[k] = (totals[k] ?? 0) + v);
      }
      return [
        for (final k in payrollOrderWithinFamily(totals.keys, ordered))
          (label: k, amount: totals[k] ?? 0),
      ];
    }

    double salaryEarned(PayrollSheetRecord r) {
      final v = r.isEarned
          ? r.number('earned_base_salary')
          : r.number('base_salary');
      return v > 0 ? v : 0;
    }

    final earnings = [
      (
        label: 'Base Salary',
        amount: records.fold(0.0, (s, r) => s + salaryEarned(r)),
      ),
      ...sumBy((r) => r.blob('allowances')),
      ...sumBy((r) => r.blob('overtime')),
      ...sumBy((r) => r.blob('bonuses')),
    ].where((r) => r.amount != 0).toList();

    final groups = [
      for (final family in payrollDeductionFamilyOrder)
        PayrollBreakdownGroup(
          family: family,
          label: familyLabels[family] ?? family,
          rows: sumBy((r) => r.blob(family), order[family] ?? const []),
        ),
    ].where((g) => g.rows.isNotEmpty).toList();

    return PayrollSheetBreakdown(
      earnings: earnings,
      deductionGroups: groups,
      carriedForward: sumBy((r) => r.carriedToNextPeriod),
      unpaidDays: sumBy((r) => r.blob('unpaid_attendance')),
      deductionsTotal: records.fold(0.0, (s, r) {
        final v = r.number('total_deductions');
        return s + (v > 0 ? v : 0);
      }),
      employeeCount: records.length,
    );
  }
}
