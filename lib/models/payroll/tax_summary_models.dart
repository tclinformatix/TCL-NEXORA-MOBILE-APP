import 'dart:convert';

import 'tax_common_models.dart';

// ── Payroll runs (the list)──────────────────────────────────────────────────

/// A payroll run as `tax/fetch-all/` sends it (`PayrollRunListSerializer`).
class TaxPayrollRunModel {
  final int id;
  final String runName;
  final String companyName;
  final String locationNames;
  final int locationCount;
  final String payPeriodName;
  final DateTime? fiscalStartYear;
  final DateTime? fiscalEndYear;
  final String status;
  final String statusDisplay;
  final int totalEmployees;
  final double totalNetPay;
  final DateTime? createdAt;

  const TaxPayrollRunModel({
    required this.id,
    required this.runName,
    required this.companyName,
    required this.locationNames,
    required this.locationCount,
    required this.payPeriodName,
    this.fiscalStartYear,
    this.fiscalEndYear,
    required this.status,
    required this.statusDisplay,
    required this.totalEmployees,
    required this.totalNetPay,
    this.createdAt,
  });

  factory TaxPayrollRunModel.fromJson(Map<String, dynamic> json) {
    final status = json['status']?.toString() ?? '';
    return TaxPayrollRunModel(
      id: taxAsInt(json['id']),
      runName: json['run_name'] as String? ?? '',
      companyName: json['company_name'] as String? ?? '',
      locationNames: json['location_names']?.toString() ?? '',
      locationCount: taxAsInt(json['location_count']),
      payPeriodName: json['pay_period_name']?.toString() ?? '',
      fiscalStartYear: taxAsDate(json['fiscal_start_year']),
      fiscalEndYear: taxAsDate(json['fiscal_end_year']),
      status: status,
      statusDisplay: json['status_display']?.toString() ?? status,
      totalEmployees: taxAsInt(json['total_employees']),
      totalNetPay: taxAsDouble(json['total_net_pay']),
      createdAt: taxAsDate(json['created_at']),
    );
  }
}

class TaxSummaryListResponse {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final List<TaxPayrollRunModel> results;

  const TaxSummaryListResponse({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.results,
  });

  factory TaxSummaryListResponse.fromJson(Map<String, dynamic> json) {
    final raw = json['results'] as List<dynamic>? ?? const [];
    return TaxSummaryListResponse(
      count: taxAsInt(json['count']),
      totalPages: taxAsInt(json['total_pages'], 1),
      currentPage: taxAsInt(json['current_page'], 1),
      pageSize: taxAsInt(json['page_size'], 20),
      results: raw
          .whereType<Map<String, dynamic>>()
          .map(TaxPayrollRunModel.fromJson)
          .toList(growable: false),
    );
  }
}

// ── A payroll run's summary ──────────────────────────────────────────────────

/// The run block that heads every summary answer.
class TaxRunInfo {
  final int id;
  final String runName;
  final String? company;
  final String? payPeriod;
  final DateTime? fiscalStartYear;
  final DateTime? fiscalEndYear;

  const TaxRunInfo({
    required this.id,
    required this.runName,
    this.company,
    this.payPeriod,
    this.fiscalStartYear,
    this.fiscalEndYear,
  });

  factory TaxRunInfo.fromJson(dynamic json) {
    final map = json is Map<String, dynamic> ? json : const <String, dynamic>{};
    return TaxRunInfo(
      id: taxAsInt(map['id']),
      runName: map['run_name'] as String? ?? '',
      company: map['company']?.toString(),
      payPeriod: map['pay_period']?.toString(),
      fiscalStartYear: taxAsDate(map['fiscal_start_year']),
      fiscalEndYear: taxAsDate(map['fiscal_end_year']),
    );
  }
}

/// `tax/{run}/payroll-run-summary/`.
class TaxPayrollRunSummary {
  final TaxRunInfo run;
  final double totalNetSalary;
  final double totalTaxDeducted;
  final int employeesCount;

  const TaxPayrollRunSummary({
    required this.run,
    required this.totalNetSalary,
    required this.totalTaxDeducted,
    required this.employeesCount,
  });

  factory TaxPayrollRunSummary.fromJson(Map<String, dynamic> json) {
    return TaxPayrollRunSummary(
      run: TaxRunInfo.fromJson(json['payroll_run']),
      totalNetSalary: taxAsDouble(json['total_net_salary']),
      totalTaxDeducted: taxAsDouble(json['total_tax_deducted']),
      employeesCount: taxAsInt(json['employees_count']),
    );
  }
}

// ── A fiscal year's summary ──────────────────────────────────────────────────

class TaxFiscalRunRow {
  final int id;
  final String runName;
  final String? payPeriod;
  final double totalNetSalary;
  final double totalTaxDeducted;
  final int employeesCount;

  const TaxFiscalRunRow({
    required this.id,
    required this.runName,
    this.payPeriod,
    required this.totalNetSalary,
    required this.totalTaxDeducted,
    required this.employeesCount,
  });

  factory TaxFiscalRunRow.fromJson(Map<String, dynamic> json) {
    return TaxFiscalRunRow(
      id: taxAsInt(json['id']),
      runName: json['run_name'] as String? ?? '',
      payPeriod: json['pay_period']?.toString(),
      totalNetSalary: taxAsDouble(json['total_net_salary']),
      totalTaxDeducted: taxAsDouble(json['total_tax_deducted']),
      employeesCount: taxAsInt(json['employees_count']),
    );
  }
}

/// `tax/fiscal-year-summary/`.
///
/// The backend's `payroll_runs` list is built inside a loop that `return`s on
/// its first pass, so it carries **at most one** run while the totals above it
/// cover them all (and the whole body is `null` when no run falls in the
/// range). [runs] is read as sent; [runsCount] is the true figure.
class TaxFiscalYearSummary {
  final DateTime? startDate;
  final DateTime? endDate;
  final double totalNetSalary;
  final double totalTaxDeducted;
  final int runsCount;
  final List<TaxFiscalRunRow> runs;

  const TaxFiscalYearSummary({
    this.startDate,
    this.endDate,
    required this.totalNetSalary,
    required this.totalTaxDeducted,
    required this.runsCount,
    required this.runs,
  });

  factory TaxFiscalYearSummary.empty({DateTime? start, DateTime? end}) {
    return TaxFiscalYearSummary(
      startDate: start,
      endDate: end,
      totalNetSalary: 0,
      totalTaxDeducted: 0,
      runsCount: 0,
      runs: const [],
    );
  }

  factory TaxFiscalYearSummary.fromJson(Map<String, dynamic> json) {
    final fiscal = json['fiscal_year'];
    final runsRaw = json['payroll_runs'] as List<dynamic>? ?? const [];
    return TaxFiscalYearSummary(
      startDate: fiscal is Map<String, dynamic>
          ? taxAsDate(fiscal['start_date'])
          : null,
      endDate: fiscal is Map<String, dynamic>
          ? taxAsDate(fiscal['end_date'])
          : null,
      totalNetSalary: taxAsDouble(json['total_net_salary']),
      totalTaxDeducted: taxAsDouble(json['total_tax_deducted']),
      runsCount: taxAsInt(json['payroll_runs_count']),
      runs: runsRaw
          .whereType<Map<String, dynamic>>()
          .map(TaxFiscalRunRow.fromJson)
          .toList(growable: false),
    );
  }
}

// ── Employees a run taxed ────────────────────────────────────────────────────

Map<String, double> _parseBreakdown(dynamic raw) {
  if (raw is! Map) return const {};
  return {
    for (final entry in raw.entries)
      entry.key.toString(): taxAsDouble(entry.value),
  };
}

class TaxEmployeeWithTax {
  final String employeeId;
  final String employeeName;
  final double netSalary;
  final double totalTaxDeducted;
  final Map<String, double> breakdown;

  const TaxEmployeeWithTax({
    required this.employeeId,
    required this.employeeName,
    required this.netSalary,
    required this.totalTaxDeducted,
    required this.breakdown,
  });

  factory TaxEmployeeWithTax.fromJson(Map<String, dynamic> json) {
    return TaxEmployeeWithTax(
      employeeId: json['employee_id']?.toString() ?? '',
      employeeName: json['employee_name'] as String? ?? '',
      netSalary: taxAsDouble(json['net_salary']),
      totalTaxDeducted: taxAsDouble(json['total_tax_deducted']),
      breakdown: _parseBreakdown(json['tax_breakdown']),
    );
  }
}

/// `tax/employee-with-tax/?payroll_run_id=` — only employees whose tax is
/// above zero.
class TaxEmployeesWithTax {
  final TaxRunInfo run;
  final int totalEmployees;
  final double totalTaxDeducted;
  final List<TaxEmployeeWithTax> employees;

  const TaxEmployeesWithTax({
    required this.run,
    required this.totalEmployees,
    required this.totalTaxDeducted,
    required this.employees,
  });

  factory TaxEmployeesWithTax.fromJson(Map<String, dynamic> json) {
    final raw = json['employees'] as List<dynamic>? ?? const [];
    return TaxEmployeesWithTax(
      run: TaxRunInfo.fromJson(json['payroll_run']),
      totalEmployees: taxAsInt(json['total_employees_with_tax']),
      totalTaxDeducted: taxAsDouble(json['total_tax_deducted']),
      employees: raw
          .whereType<Map<String, dynamic>>()
          .map(TaxEmployeeWithTax.fromJson)
          .toList(growable: false),
    );
  }
}

// ── One employee's calculation ───────────────────────────────────────────────

/// One step of the stored calculation (`TaxDetails.tax_details`).
class TaxLineItem {
  final String type;
  final String description;
  final double amount;
  final String? formula;
  final String? explanation;
  final DateTime? createdAt;

  const TaxLineItem({
    required this.type,
    required this.description,
    required this.amount,
    this.formula,
    this.explanation,
    this.createdAt,
  });

  bool get isProgressiveTax => type.toUpperCase() == 'PROGRESSIVE TAX';

  factory TaxLineItem.fromJson(Map<String, dynamic> json) {
    String? text(String key) {
      final value = json[key]?.toString().trim();
      return value == null || value.isEmpty ? null : value;
    }

    return TaxLineItem(
      type: json['line_item_type']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      amount: taxAsDouble(json['amount']),
      formula: text('formula'),
      explanation: text('explanation'),
      createdAt: taxAsDate(json['created_at']),
    );
  }
}

/// One row of the progressive-tax table that the backend stores as a Python
/// `repr` inside the PROGRESSIVE TAX line's description.
class TaxBracketBreakdownRow {
  final String bracketName;
  final double minAmount;
  final double? maxAmount;
  final double taxRate;
  final double taxableAmount;
  final double taxAmount;

  const TaxBracketBreakdownRow({
    required this.bracketName,
    required this.minAmount,
    this.maxAmount,
    required this.taxRate,
    required this.taxableAmount,
    required this.taxAmount,
  });

  factory TaxBracketBreakdownRow.fromJson(Map<String, dynamic> json) {
    return TaxBracketBreakdownRow(
      bracketName: json['bracket_name']?.toString() ?? '',
      minAmount: taxAsDouble(json['min_amount']),
      maxAmount: taxAsDoubleOrNull(json['max_amount']),
      taxRate: taxAsDouble(json['tax_rate']),
      taxableAmount: taxAsDouble(json['taxable_amount']),
      taxAmount: taxAsDouble(json['tax_amount']),
    );
  }
}

/// `tax/employee-tax-details/?payroll_run_id=&employee_id=`.
class TaxEmployeeDetails {
  final TaxRunInfo run;
  final String employeeId;
  final String employeeName;
  final double netSalary;
  final double totalTaxDeducted;
  final Map<String, double> breakdown;
  final List<TaxLineItem> lines;

  const TaxEmployeeDetails({
    required this.run,
    required this.employeeId,
    required this.employeeName,
    required this.netSalary,
    required this.totalTaxDeducted,
    required this.breakdown,
    required this.lines,
  });

  factory TaxEmployeeDetails.fromJson(Map<String, dynamic> json) {
    final employee = json['employee'] is Map<String, dynamic>
        ? json['employee'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final summary = json['tax_summary'] is Map<String, dynamic>
        ? json['tax_summary'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final linesRaw =
        json['detailed_tax_information'] as List<dynamic>? ?? const [];
    return TaxEmployeeDetails(
      run: TaxRunInfo.fromJson(json['payroll_run']),
      employeeId: employee['employee_id']?.toString() ?? '',
      employeeName: employee['name'] as String? ?? '',
      netSalary: taxAsDouble(json['net_salary']),
      totalTaxDeducted: taxAsDouble(summary['total_tax_deducted']),
      breakdown: _parseBreakdown(summary['tax_breakdown']),
      lines: linesRaw
          .whereType<Map<String, dynamic>>()
          .map(TaxLineItem.fromJson)
          .toList(growable: false),
    );
  }
}

/// Reads the bracket table out of a PROGRESSIVE TAX line's description:
///
/// ```
/// Calculated Total Tax
/// Total breakdown : [{'bracket_name': 'First 350k', 'min_amount': Decimal('0.00'), …}]
/// ```
///
/// The list is a Python `repr`, so `Decimal('…')`, `None`, `True` and single
/// quotes are rewritten to JSON first. Anything that still does not parse (a
/// bracket name holding a quote, say) answers `null` and the table is simply
/// left out — the line itself still shows.
List<TaxBracketBreakdownRow>? parseTaxBracketBreakdown(String description) {
  const marker = 'Total breakdown :';
  final at = description.indexOf(marker);
  if (at < 0) return null;

  var text = description.substring(at + marker.length).trim();
  if (text.isEmpty) return null;

  text = text
      .replaceAllMapped(RegExp(r"Decimal\('([^']*)'\)"), (m) => '"${m[1]}"')
      .replaceAll(RegExp(r'\bNone\b'), 'null')
      .replaceAll(RegExp(r'\bTrue\b'), 'true')
      .replaceAll(RegExp(r'\bFalse\b'), 'false')
      .replaceAll("'", '"');

  try {
    final decoded = jsonDecode(text);
    if (decoded is! List) return null;
    final rows = decoded
        .whereType<Map<String, dynamic>>()
        .map(TaxBracketBreakdownRow.fromJson)
        .toList(growable: false);
    return rows.isEmpty ? null : rows;
  } catch (_) {
    return null;
  }
}
