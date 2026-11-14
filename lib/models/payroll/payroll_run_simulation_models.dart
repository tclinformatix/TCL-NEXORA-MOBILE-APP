// Payroll simulations (`payroll-runs/simulations/`): the real calculation, run
// and rolled back, so no run and no record is created. A simulated employee is
// the record sheet's own row shape — families of `{component name: amount}`
// blobs — which is why the breakdown helpers here mirror the web's
// `recordDynamicKeys` / `deductionOrder`.

int _asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

double _asDouble(dynamic v) {
  if (v is num) return v.toDouble();
  return double.tryParse(v?.toString() ?? '') ?? 0;
}

String _asString(dynamic v) => v?.toString() ?? '';

DateTime? _asDate(dynamic v) {
  if (v == null) return null;
  final text = v.toString();
  return text.isEmpty ? null : DateTime.tryParse(text);
}

List<Map<String, dynamic>> _maps(dynamic v) {
  if (v is! List) return const [];
  return [
    for (final e in v)
      if (e is Map) e.cast<String, dynamic>(),
  ];
}

List<String> _strings(dynamic v) {
  if (v is! List) return const [];
  return [for (final e in v) e.toString()];
}

/// A `{name: amount}` blob, keeping the order it arrived in.
Map<String, double> _blob(dynamic v) {
  if (v is! Map) return const {};
  return {for (final e in v.entries) e.key.toString(): _asDouble(e.value)};
}

/// The deduction families, in the order the waterfall applies them.
const List<String> payrollDeductionFamilyOrder = [
  'attendance_deductions',
  'tax_deductions',
  'regular_deductions',
  'loan_deductions',
  'advance_deductions',
  'outstanding_deductions',
];

/// Every amount added to or taken from one employee's pay.
class PayrollLineItem {
  final String type;
  final String description;
  final String explanation;
  final String formula;
  final double amount;

  const PayrollLineItem({
    required this.type,
    this.description = '',
    this.explanation = '',
    this.formula = '',
    this.amount = 0,
  });

  factory PayrollLineItem.fromJson(Map<String, dynamic> json) {
    return PayrollLineItem(
      type: _asString(json['line_item_type']),
      description: _asString(json['description']),
      explanation: _asString(json['explanation']),
      formula: _asString(json['formula']),
      amount: _asDouble(json['amount']),
    );
  }

  String get _upper => type.toUpperCase();

  bool get isProgressiveTax => type == 'PROGRESSIVE TAX';

  /// Taken from the pay rather than added to it.
  bool get isDeduction =>
      _upper.contains('DEDUCTION') ||
      _upper.contains('TAX') ||
      _upper.contains('LOAN') ||
      _upper.contains('ADVANCE');

  /// `deduction`, `bonus`, `exemption`, `tax` or `other` — the badge's tone.
  String get tone {
    if (_upper.contains('BONUS')) return 'bonus';
    if (_upper.contains('EXEMPTION')) return 'exemption';
    if (_upper.contains('DEDUCTION') ||
        _upper.contains('LOAN') ||
        _upper.contains('ADVANCE')) {
      return 'deduction';
    }
    if (_upper.contains('TAX')) return 'tax';
    return 'other';
  }

  /// The badge's wording, as the record sheet words it.
  String get typeLabel {
    if (type.isEmpty) return 'Other';
    if (_upper.contains('ABSENT-DEDUCTION') ||
        _upper.contains('ABSENT_DEDUCTION')) {
      return 'Absent Deduction';
    }
    if (_upper.contains('LATE-DEDUCTION') ||
        _upper.contains('LATE_DEDUCTION')) {
      return 'Late Deduction';
    }
    if (_upper.contains('BONUS')) return 'Bonus';
    if (_upper.contains('EXEMPTION')) return 'Exemption';
    if (_upper.contains('TAX')) return 'Tax';
    if (_upper.contains('DEDUCTION')) return 'Deduction';
    return type
        .replaceAll(RegExp(r'[-_]'), ' ')
        .split(' ')
        .where((w) => w.isNotEmpty)
        .map((w) => w[0].toUpperCase() + w.substring(1).toLowerCase())
        .join(' ');
  }

  String get title =>
      isProgressiveTax ? 'Progressive Tax Calculation' : description;
}

/// A deduction an earlier salary could not cover, owed going forward.
class PayrollOutstandingItem {
  final String employeeName;
  final String location;
  final String payPeriodName;
  final double totalOutstanding;
  final Map<String, double> outstanding;

  const PayrollOutstandingItem({
    this.employeeName = '',
    this.location = '',
    this.payPeriodName = '',
    this.totalOutstanding = 0,
    this.outstanding = const {},
  });

  factory PayrollOutstandingItem.fromJson(Map<String, dynamic> json) {
    return PayrollOutstandingItem(
      employeeName: _asString(json['employee_name']),
      location: _asString(json['employee_working_location']),
      payPeriodName: _asString(json['payroll_run']),
      totalOutstanding: _asDouble(json['total_outstanding']),
      outstanding: _blob(json['outstanding']),
    );
  }
}

/// One simulated employee: the record sheet's row.
class PayrollSimulationRecord {
  final String employeeId;
  final String employeeName;
  final String designation;
  final String department;
  final String location;
  final bool earnedBasis;
  final double baseSalary;
  final double earnedBaseSalary;
  final double grossSalary;
  final double totalDeductions;
  final double netSalary;

  final Map<String, double> allowances;
  final Map<String, double> overtime;
  final Map<String, double> bonuses;
  final Map<String, double> attendanceDeductions;
  final Map<String, double> regularDeductions;
  final Map<String, double> taxDeductions;
  final Map<String, double> loanDeductions;
  final Map<String, double> advanceDeductions;

  /// Arrears from earlier periods collected out of this one.
  final Map<String, double> outstandingDeductions;

  /// Not paid, so not deducted (earned-basis payrolls).
  final Map<String, double> unpaidAttendance;
  final Map<String, double> outstandingForCurrentMonth;
  final Map<String, double> arrearsOwedAtPeriodStart;

  /// Per family, the order the engine applied its deductions in.
  final Map<String, List<String>> deductionOrder;

  /// "Working Days" → "26", in display order.
  final List<({String label, String value})> attendance;
  final List<PayrollLineItem> lineItems;
  final List<PayrollOutstandingItem> outstandingItems;

  const PayrollSimulationRecord({
    required this.employeeId,
    this.employeeName = '',
    this.designation = '',
    this.department = '',
    this.location = '',
    this.earnedBasis = false,
    this.baseSalary = 0,
    this.earnedBaseSalary = 0,
    this.grossSalary = 0,
    this.totalDeductions = 0,
    this.netSalary = 0,
    this.allowances = const {},
    this.overtime = const {},
    this.bonuses = const {},
    this.attendanceDeductions = const {},
    this.regularDeductions = const {},
    this.taxDeductions = const {},
    this.loanDeductions = const {},
    this.advanceDeductions = const {},
    this.outstandingDeductions = const {},
    this.unpaidAttendance = const {},
    this.outstandingForCurrentMonth = const {},
    this.arrearsOwedAtPeriodStart = const {},
    this.deductionOrder = const {},
    this.attendance = const [],
    this.lineItems = const [],
    this.outstandingItems = const [],
  });

  factory PayrollSimulationRecord.fromJson(Map<String, dynamic> json) {
    final display = _asString(json['employee_id_display']);
    final order = json['deduction_order'];
    return PayrollSimulationRecord(
      employeeId: display.isNotEmpty ? display : _asString(json['employee']),
      employeeName: _asString(json['employee_name']),
      designation: _asString(json['employee_designation']),
      department: _asString(json['employee_department']),
      location: _asString(json['employee_payroll_location']),
      earnedBasis: _asString(json['salary_basis']) == 'EARNED',
      baseSalary: _asDouble(json['base_salary']),
      earnedBaseSalary: _asDouble(json['earned_base_salary']),
      grossSalary: _asDouble(json['gross_salary']),
      totalDeductions: _asDouble(json['total_deductions']),
      netSalary: _asDouble(json['net_salary']),
      allowances: _blob(json['allowances']),
      overtime: _blob(json['overtime']),
      bonuses: _blob(json['bonuses']),
      attendanceDeductions: _blob(json['attendance_deductions']),
      regularDeductions: _blob(json['regular_deductions']),
      taxDeductions: _blob(json['tax_deductions']),
      loanDeductions: _blob(json['loan_deductions']),
      advanceDeductions: _blob(json['advance_deductions']),
      outstandingDeductions: _blob(json['outstanding_deductions']),
      unpaidAttendance: _blob(json['unpaid_attendance']),
      outstandingForCurrentMonth: _blob(
        json['outstanding_deductions_for_current_month'],
      ),
      arrearsOwedAtPeriodStart: _blob(json['arrears_owed_at_period_start']),
      deductionOrder: {
        if (order is Map)
          for (final e in order.entries) e.key.toString(): _strings(e.value),
      },
      attendance: [
        for (final (label, key) in const [
          ('Working Days', 'total_working_days'),
          ('Present', 'days_present'),
          ('Absent', 'days_absent'),
          ('Late', 'days_late'),
          ('On Leave', 'days_on_leave'),
          ('Unpaid Days', 'unpaid_days'),
          ('Holidays', 'total_holidays'),
        ])
          if (json[key] != null) (label: label, value: json[key].toString()),
      ],
      lineItems: _maps(
        json['line_items'],
      ).map(PayrollLineItem.fromJson).toList(growable: false),
      outstandingItems: _maps(
        json['outstanding_items'],
      ).map(PayrollOutstandingItem.fromJson).toList(growable: false),
    );
  }

  /// What this record hands to the next period: what this month billed and
  /// could not collect, plus what it was owed coming in and did not clear
  /// (never negative). Derived, never stored — mirrors the backend's
  /// `carried_to_next_period`.
  Map<String, double> get carriedToNextPeriod {
    final carried = <String, double>{};
    void add(String key, double amount) {
      if (amount > 0) carried[key] = (carried[key] ?? 0) + amount;
    }

    outstandingForCurrentMonth.forEach(add);
    arrearsOwedAtPeriodStart.forEach((key, value) {
      add(key, value - (outstandingDeductions['Paid $key'] ?? 0));
    });
    return carried;
  }

  Map<String, double> _family(String family) => switch (family) {
    'allowances' => allowances,
    'overtime' => overtime,
    'bonuses' => bonuses,
    'attendance_deductions' => attendanceDeductions,
    'regular_deductions' => regularDeductions,
    'tax_deductions' => taxDeductions,
    'loan_deductions' => loanDeductions,
    'advance_deductions' => advanceDeductions,
    'outstanding_deductions' => outstandingDeductions,
    _ => const {},
  };

  /// The record's earnings rows (zeros the engine pads with dropped).
  List<MapEntry<String, double>> get earningRows => [
    MapEntry(
      earnedBasis ? 'Base Salary (earned)' : 'Base Salary',
      earnedBasis ? earnedBaseSalary : baseSalary,
    ),
    ..._nonZero(allowances),
    ..._nonZero(overtime),
    ..._nonZero(bonuses),
  ];

  List<MapEntry<String, double>> get deductionRows => [
    ..._nonZero(attendanceDeductions),
    ..._nonZero(regularDeductions),
    ..._nonZero(taxDeductions),
    ..._nonZero(loanDeductions),
    ..._nonZero(advanceDeductions),
    ..._nonZero(outstandingDeductions),
  ];

  List<MapEntry<String, double>> get carriedRows =>
      _nonZero(carriedToNextPeriod);
  List<MapEntry<String, double>> get unpaidRows => _nonZero(unpaidAttendance);

  static List<MapEntry<String, double>> _nonZero(Map<String, double> blob) => [
    for (final e in blob.entries)
      if (e.value != 0) e,
  ];

  bool matches(String search, Set<String> locations) {
    if (locations.isNotEmpty && !locations.contains(location)) return false;
    final term = search.trim().toLowerCase();
    if (term.isEmpty) return true;
    return employeeName.toLowerCase().contains(term) ||
        employeeId.toLowerCase().contains(term) ||
        designation.toLowerCase().contains(term) ||
        department.toLowerCase().contains(term);
  }
}

class PayrollSimulationSummary {
  final int totalEmployees;
  final double totalGrossPay;
  final double totalDeductions;
  final double totalNetPay;

  const PayrollSimulationSummary({
    this.totalEmployees = 0,
    this.totalGrossPay = 0,
    this.totalDeductions = 0,
    this.totalNetPay = 0,
  });

  factory PayrollSimulationSummary.fromJson(dynamic json) {
    if (json is! Map) return const PayrollSimulationSummary();
    return PayrollSimulationSummary(
      totalEmployees: _asInt(json['total_employees']),
      totalGrossPay: _asDouble(json['total_gross_pay']),
      totalDeductions: _asDouble(json['total_deductions']),
      totalNetPay: _asDouble(json['total_net_pay']),
    );
  }
}

String _periodName(dynamic period) =>
    period is Map ? _asString(period['name']) : '';

String _locationNames(dynamic locations) => [
  for (final l in _maps(locations)) _asString(l['name']),
].where((n) => n.isNotEmpty).join(', ');

/// A fresh simulation, or a saved one reopened: totals, the problems it hit
/// and every employee's pay.
class PayrollSimulationResult {
  /// `null` for a simulation that has not been saved.
  final int? id;
  final String name;
  final String notes;
  final String payPeriodName;
  final String locationNames;
  final PayrollSimulationSummary summary;

  /// Employees that could not be calculated (left out of the totals).
  final List<String> errors;
  final List<String> warnings;
  final List<PayrollSimulationRecord> records;
  final DateTime? createdAt;
  final String createdBy;

  /// Saving re-runs the calculation: `true` when an input moved since the
  /// figures on screen, so the saved (current) ones differ.
  final bool totalsChanged;

  const PayrollSimulationResult({
    this.id,
    this.name = '',
    this.notes = '',
    this.payPeriodName = '',
    this.locationNames = '',
    this.summary = const PayrollSimulationSummary(),
    this.errors = const [],
    this.warnings = const [],
    this.records = const [],
    this.createdAt,
    this.createdBy = '',
    this.totalsChanged = false,
  });

  factory PayrollSimulationResult.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    return PayrollSimulationResult(
      id: id == null ? null : _asInt(id),
      name: _asString(json['name']),
      notes: _asString(json['notes']),
      payPeriodName: _periodName(json['pay_period']),
      locationNames: _locationNames(json['locations']),
      summary: PayrollSimulationSummary.fromJson(json['summary']),
      errors: _strings(json['errors']),
      warnings: _strings(json['warnings']),
      records: _maps(
        json['records'],
      ).map(PayrollSimulationRecord.fromJson).toList(growable: false),
      createdAt: _asDate(json['created_at']),
      createdBy: _asString(json['created_by']),
      totalsChanged: json['totals_changed'] == true,
    );
  }

  /// "January 2026 · Head Office, Plant 2".
  String get scope =>
      [payPeriodName, locationNames].where((s) => s.isNotEmpty).join(' · ');

  /// The payroll locations present in the result, sorted.
  List<String> get locations {
    final names = {
      for (final r in records)
        if (r.location.isNotEmpty) r.location,
    }.toList()..sort();
    return names;
  }
}

/// A saved simulation as the History tab lists it.
class PayrollSimulationRow {
  final int id;
  final String name;
  final String notes;
  final String payPeriodName;
  final String locationNames;
  final int totalEmployees;
  final double totalNetPay;
  final int errorCount;
  final DateTime? createdAt;
  final String createdBy;

  const PayrollSimulationRow({
    required this.id,
    this.name = '',
    this.notes = '',
    this.payPeriodName = '',
    this.locationNames = '',
    this.totalEmployees = 0,
    this.totalNetPay = 0,
    this.errorCount = 0,
    this.createdAt,
    this.createdBy = '',
  });

  factory PayrollSimulationRow.fromJson(Map<String, dynamic> json) {
    final summary = PayrollSimulationSummary.fromJson(json['summary']);
    return PayrollSimulationRow(
      id: _asInt(json['id']),
      name: _asString(json['name']),
      notes: _asString(json['notes']),
      payPeriodName: _periodName(json['pay_period']),
      locationNames: _locationNames(json['locations']),
      totalEmployees: summary.totalEmployees,
      totalNetPay: summary.totalNetPay,
      errorCount: _asInt(json['error_count']),
      createdAt: _asDate(json['created_at']),
      createdBy: _asString(json['created_by']),
    );
  }
}

class PayrollSimulationPage {
  final List<PayrollSimulationRow> rows;
  final int count;

  const PayrollSimulationPage({this.rows = const [], this.count = 0});

  factory PayrollSimulationPage.fromJson(Map<String, dynamic> json) {
    final rows = _maps(
      json['results'],
    ).map(PayrollSimulationRow.fromJson).toList(growable: false);
    return PayrollSimulationPage(
      rows: rows,
      count: _asInt(json['count'], rows.length),
    );
  }
}

// ── Component breakdown ─────────────────────────────────────────────────────

/// One pay component across the simulated employees: its total and who
/// carries it, largest first.
class PayrollComponentTotal {
  final String category;
  final String name;
  final double total;
  final List<({String employeeId, String employeeName, double amount})>
  employees;

  const PayrollComponentTotal({
    required this.category,
    required this.name,
    required this.total,
    required this.employees,
  });

  bool get isDeduction => category.toLowerCase().contains('deduction');
  String get key => '$category-$name';
  double get average => employees.isEmpty ? 0 : total / employees.length;
  double get highest =>
      employees.fold(0, (m, e) => e.amount > m ? e.amount : m);
  double get lowest => employees.isEmpty
      ? 0
      : employees.fold(
          employees.first.amount,
          (m, e) => e.amount < m ? e.amount : m,
        );
}

/// Sorts [keys] into [ordered] order; anything [ordered] does not know keeps a
/// stable alphabetical place at the end.
List<String> payrollOrderWithinFamily(
  Iterable<String> keys,
  List<String> ordered,
) {
  final position = {for (final (i, key) in ordered.indexed) key: i};
  final unknown = ordered.length;
  return keys.toList()..sort((a, b) {
    final pa = position[a] ?? unknown;
    final pb = position[b] ?? unknown;
    return pa != pb ? pa.compareTo(pb) : a.compareTo(b);
  });
}

/// The per-record `deduction_order` payloads merged into one order (first
/// appearance wins), because a deduction only some employees carry appears
/// only on their records.
Map<String, List<String>> payrollMergeDeductionOrder(
  List<PayrollSimulationRecord> records,
) {
  final merged = {
    for (final family in payrollDeductionFamilyOrder) family: <String>[],
  };
  for (final record in records) {
    for (final family in payrollDeductionFamilyOrder) {
      final target = merged[family]!;
      for (final key in record.deductionOrder[family] ?? const <String>[]) {
        if (!target.contains(key)) target.add(key);
      }
    }
  }
  return merged;
}

/// Totals per component for [records], grouped the way the record sheet groups
/// them and ordered the way the deductions were applied.
List<PayrollComponentTotal> buildPayrollComponentBreakdown(
  List<PayrollSimulationRecord> records,
) {
  final order = payrollMergeDeductionOrder(records);
  final result = <PayrollComponentTotal>[];

  void addCategory(String title, String family, {List<String>? lead}) {
    final keys = <String>{
      ...?lead,
      for (final r in records) ...r._family(family).keys,
    };
    final ordered = switch (family) {
      'allowances' || 'overtime' || 'bonuses' => keys.toList(),
      _ => payrollOrderWithinFamily(keys, [
        ...?lead,
        for (final k in order[family] ?? const <String>[])
          if (!(lead ?? const []).contains(k)) k,
      ]),
    };
    for (final key in ordered) {
      final employees =
          <({String employeeId, String employeeName, double amount})>[];
      double total = 0;
      for (final r in records) {
        final value = r._family(family)[key] ?? 0;
        if (value > 0) {
          total += value;
          employees.add((
            employeeId: r.employeeId.isEmpty ? '—' : r.employeeId,
            employeeName: r.employeeName.isEmpty ? '—' : r.employeeName,
            amount: value,
          ));
        }
      }
      if (total > 0) {
        employees.sort((a, b) => b.amount.compareTo(a.amount));
        result.add(
          PayrollComponentTotal(
            category: title,
            name: key,
            total: total,
            employees: employees,
          ),
        );
      }
    }
  }

  addCategory('Allowance', 'allowances');
  addCategory('Overtime', 'overtime');
  addCategory('Bonus', 'bonuses');
  addCategory(
    'Att. Deduction',
    'attendance_deductions',
    lead: const [
      'Unpaid Days (Not Employed)',
      'Absent Deduction',
      'Late Deduction',
      'Unrecorded Deduction',
    ],
  );
  addCategory('Loan Deduction', 'loan_deductions');
  addCategory('Advance Deduction', 'advance_deductions');
  addCategory('Tax Deduction', 'tax_deductions');
  addCategory('Outstanding Deduction', 'outstanding_deductions');
  return result;
}
