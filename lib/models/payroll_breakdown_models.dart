double _asDouble(dynamic value, [double fallback = 0]) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? fallback;
}

int _asInt(dynamic value, [int fallback = 0]) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? fallback;
}

Map<String, dynamic> _asMap(dynamic value) =>
    value is Map<String, dynamic> ? value : const {};

String? _nullableString(dynamic value) {
  final text = value?.toString().trim();
  return text == null || text.isEmpty ? null : text;
}

/// One line of a breakdown section (an allowance, a deduction, an arrear…).
class PayrollBreakdownItem {
  final String key;
  final String label;
  final double amount;

  /// Short category ("Tax", "Arrears"), shown as a tag next to a deduction.
  final String? group;

  /// Machine family (`tax_deductions`, `outstanding_deductions`); its words are
  /// the line's sub-text.
  final String? family;
  final double carriedForward;
  final bool fullyDeducted;

  const PayrollBreakdownItem({
    required this.key,
    required this.label,
    required this.amount,
    this.group,
    this.family,
    this.carriedForward = 0,
    this.fullyDeducted = true,
  });

  factory PayrollBreakdownItem.fromJson(Map<String, dynamic> json) {
    final key = json['key']?.toString() ?? '';
    return PayrollBreakdownItem(
      key: key,
      label: _nullableString(json['label']) ?? key,
      amount: _asDouble(json['amount']),
      group: _nullableString(json['group']),
      family: _nullableString(json['family']),
      carriedForward: _asDouble(json['carried_forward']),
      fullyDeducted: json['fully_deducted'] as bool? ?? true,
    );
  }
}

/// One entry of `payroll_breakdown.sections`: either a single [amount]
/// (`kind: amount`) or a list of [items] with a [total] (`kind: lines`).
class PayrollBreakdownSection {
  final int sequence;
  final String key;
  final String label;
  final String kind;
  final double? amount;
  final List<PayrollBreakdownItem> items;
  final String? totalLabel;
  final double? total;
  final String? formula;
  final String? description;

  const PayrollBreakdownSection({
    required this.sequence,
    required this.key,
    required this.label,
    required this.kind,
    this.amount,
    this.items = const [],
    this.totalLabel,
    this.total,
    this.formula,
    this.description,
  });

  factory PayrollBreakdownSection.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    return PayrollBreakdownSection(
      sequence: _asInt(json['sequence']),
      key: json['key']?.toString() ?? '',
      label: json['label']?.toString() ?? '',
      kind: json['kind']?.toString() ?? '',
      amount: json['amount'] == null ? null : _asDouble(json['amount']),
      items: rawItems is List
          ? rawItems
                .whereType<Map<String, dynamic>>()
                .map(PayrollBreakdownItem.fromJson)
                .toList(growable: false)
          : const [],
      totalLabel: _nullableString(json['total_label']),
      total: json['total'] == null ? null : _asDouble(json['total']),
      formula: _nullableString(json['formula']),
      description: _nullableString(json['description']),
    );
  }
}

/// `payroll_breakdown.totals`. Every field is nullable: the breakdown view
/// prefers the section values and falls back to these.
class PayrollBreakdownTotals {
  final double? grossSalary;

  /// `EARNED` when the salary was priced from attendance (daily rate x paid
  /// days) rather than paid as the full contractual amount.
  final String? salaryBasis;
  final double? earnedSalary;
  final double? totalAllowance;
  final double? grossPay;
  final double? totalAttendanceDeduction;
  final double? totalIncome;
  final double? totalDeduction;
  final double? netWage;
  final double? totalOutstandingThisMonth;
  final double? recordedTotalDeductions;
  final double? recordedNetSalary;

  const PayrollBreakdownTotals({
    this.grossSalary,
    this.salaryBasis,
    this.earnedSalary,
    this.totalAllowance,
    this.grossPay,
    this.totalAttendanceDeduction,
    this.totalIncome,
    this.totalDeduction,
    this.netWage,
    this.totalOutstandingThisMonth,
    this.recordedTotalDeductions,
    this.recordedNetSalary,
  });

  factory PayrollBreakdownTotals.fromJson(Map<String, dynamic> json) {
    double? read(String key) => json[key] == null ? null : _asDouble(json[key]);
    return PayrollBreakdownTotals(
      grossSalary: read('gross_salary'),
      salaryBasis: _nullableString(json['salary_basis']),
      earnedSalary: read('earned_salary'),
      totalAllowance: read('total_allowance'),
      grossPay: read('gross_pay'),
      totalAttendanceDeduction: read('total_attendance_deduction'),
      totalIncome: read('total_income'),
      totalDeduction: read('total_deduction'),
      netWage: read('net_wage'),
      totalOutstandingThisMonth: read('total_outstanding_this_month'),
      recordedTotalDeductions: read('recorded_total_deductions'),
      recordedNetSalary: read('recorded_net_salary'),
    );
  }
}

/// `payroll_breakdown.payment`: whether the payroll record has been disbursed.
class PayrollPaymentInfo {
  final bool isPaid;
  final DateTime? paymentDate;
  final double amountPaid;
  final double outstanding;
  final String paymentStatus;

  const PayrollPaymentInfo({
    this.isPaid = false,
    this.paymentDate,
    this.amountPaid = 0,
    this.outstanding = 0,
    this.paymentStatus = '',
  });

  factory PayrollPaymentInfo.fromJson(Map<String, dynamic> json) {
    return PayrollPaymentInfo(
      isPaid: json['is_paid'] as bool? ?? false,
      paymentDate: DateTime.tryParse(json['payment_date']?.toString() ?? ''),
      amountPaid: _asDouble(json['amount_paid']),
      outstanding: _asDouble(json['outstanding']),
      paymentStatus: json['payment_status']?.toString() ?? '',
    );
  }
}

/// The approved payroll snapshot behind a payroll record: the earnings and
/// deductions that make up the net wage, plus what was carried forward.
///
/// The getters mirror the web `PayrollBreakdownView`: each figure comes from its
/// section first, then from [totals], so a response that omits a section still
/// renders.
class PayrollBreakdownModel {
  final int? payrollRecordId;
  final List<PayrollBreakdownSection> sections;
  final PayrollBreakdownTotals totals;
  final PayrollPaymentInfo payment;

  const PayrollBreakdownModel({
    required this.payrollRecordId,
    required this.sections,
    required this.totals,
    required this.payment,
  });

  /// Null when the response has no breakdown at all (the view then explains
  /// that no snapshot is available).
  static PayrollBreakdownModel? tryParse(dynamic json) {
    if (json is! Map<String, dynamic> || json.isEmpty) return null;
    return PayrollBreakdownModel.fromJson(json);
  }

  factory PayrollBreakdownModel.fromJson(Map<String, dynamic> json) {
    final rawSections = json['sections'];
    return PayrollBreakdownModel(
      payrollRecordId: json['payroll_record_id'] == null
          ? null
          : _asInt(json['payroll_record_id']),
      sections: rawSections is List
          ? rawSections
                .whereType<Map<String, dynamic>>()
                .map(PayrollBreakdownSection.fromJson)
                .toList(growable: false)
          : const [],
      totals: PayrollBreakdownTotals.fromJson(_asMap(json['totals'])),
      payment: PayrollPaymentInfo.fromJson(_asMap(json['payment'])),
    );
  }

  PayrollBreakdownSection? section(String key) {
    for (final section in sections) {
      if (section.key == key) return section;
    }
    return null;
  }

  List<PayrollBreakdownItem> _items(String key) =>
      section(key)?.items ?? const [];

  List<PayrollBreakdownItem> get benefitItems => _items('benefits');
  List<PayrollBreakdownItem> get attendanceItems =>
      _items('attendance_deduction');
  List<PayrollBreakdownItem> get otherDeductionItems =>
      _items('other_deductions');
  List<PayrollBreakdownItem> get outstandingItems =>
      _items('outstanding_this_month');
  List<PayrollBreakdownItem> get arrearsOwedItems => _items('arrears_owed');

  /// Pay is earned (daily rate x paid days) rather than the full contractual
  /// salary: the ledger then starts from [earnedSalary], and the days that were
  /// not paid are listed for information only.
  bool get isEarnedBasis => totals.salaryBasis == 'EARNED';

  /// Days not paid on an earned-basis payroll; never deducted anywhere.
  List<PayrollBreakdownItem> get unpaidAttendanceItems =>
      isEarnedBasis ? _items('unpaid_attendance') : const [];

  double get earnedSalary =>
      section('earned_salary')?.amount ?? totals.earnedSalary ?? 0;

  double get grossSalary =>
      section('gross_salary')?.amount ?? totals.grossSalary ?? 0;

  double get totalAllowance =>
      section('benefits')?.total ?? totals.totalAllowance ?? 0;

  double get grossPay =>
      section('gross_pay')?.amount ??
      totals.grossPay ??
      (grossSalary + totalAllowance);

  double get attendanceDeduction =>
      section('attendance_deduction')?.total ??
      totals.totalAttendanceDeduction ??
      0;

  double get otherDeductionsTotal =>
      section('other_deductions')?.total ??
      totals.totalDeduction ??
      totals.recordedTotalDeductions ??
      0;

  double get totalDeductions => attendanceDeduction + otherDeductionsTotal;

  double get netWage =>
      section('net_wage')?.amount ??
      totals.netWage ??
      totals.recordedNetSalary ??
      0;

  /// What this period could not collect and hands to the next payroll run.
  double get totalOutstanding =>
      section('outstanding_this_month')?.total ??
      totals.totalOutstandingThisMonth ??
      0;

  /// What was already owed from earlier periods when this one began.
  double get totalArrearsOwed => section('arrears_owed')?.total ?? 0;
}
