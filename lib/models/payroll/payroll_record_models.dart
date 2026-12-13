import '../../utils/json_read.dart';
import 'payroll_disbursement_models.dart' show PayrollPageInfo;

/// One employee's pay in a run, as the Payroll Records page lists it.
class PayrollRecordRow {
  final int id;
  final String employeeId;
  final String employeeName;
  final String department;
  final String designation;
  final String location;
  final double baseSalary;
  final double totalAllowances;
  final double grossSalary;
  final double attendanceDeductions;
  final double taxDeductions;
  final double loanDeductions;
  final double advanceDeductions;
  final double totalDeductions;
  final double netSalary;
  final double amountPaid;
  final double outstanding;
  final double daysWorked;
  final double daysAbsent;
  final double daysOnLeave;
  final bool isPaid;
  final String remarks;

  const PayrollRecordRow({
    required this.id,
    this.employeeId = '',
    this.employeeName = '',
    this.department = '',
    this.designation = '',
    this.location = '',
    this.baseSalary = 0,
    this.totalAllowances = 0,
    this.grossSalary = 0,
    this.attendanceDeductions = 0,
    this.taxDeductions = 0,
    this.loanDeductions = 0,
    this.advanceDeductions = 0,
    this.totalDeductions = 0,
    this.netSalary = 0,
    this.amountPaid = 0,
    this.outstanding = 0,
    this.daysWorked = 0,
    this.daysAbsent = 0,
    this.daysOnLeave = 0,
    this.isPaid = false,
    this.remarks = '',
  });

  factory PayrollRecordRow.fromJson(Map<String, dynamic> json) =>
      PayrollRecordRow(
        id: jsonInt(json['id']),
        employeeId: jsonString(json['employee_id_display']),
        employeeName: jsonString(json['employee_name']),
        department: jsonString(json['employee_department']),
        designation: jsonString(json['employee_designation']),
        location: jsonString(json['employee_payroll_location']),
        baseSalary: jsonDouble(json['base_salary']),
        totalAllowances: jsonDouble(json['total_allowances']),
        grossSalary: jsonDouble(json['gross_salary']),
        attendanceDeductions: jsonDouble(json['attendance_deductions']),
        taxDeductions: jsonDouble(json['tax_deductions']),
        loanDeductions: jsonDouble(json['loan_deductions']),
        advanceDeductions: jsonDouble(json['advance_deductions']),
        totalDeductions: jsonDouble(json['total_deductions']),
        netSalary: jsonDouble(json['net_salary']),
        amountPaid: jsonDouble(json['amount_paid']),
        outstanding: jsonDouble(json['outstanding_amount']),
        daysWorked: jsonDouble(json['days_worked']),
        daysAbsent: jsonDouble(json['days_absent']),
        daysOnLeave: jsonDouble(json['days_on_leave']),
        isPaid: jsonBool(json['is_paid']),
        remarks: jsonString(json['remarks']),
      );

  /// Paid, part paid (something has gone out) or unpaid.
  String get paymentLabel => isPaid
      ? 'Paid'
      : amountPaid > 0
      ? 'Part paid'
      : 'Unpaid';
}

/// A page of a run's records. The totals are the server's, across every
/// matching record and not just this page.
class PayrollRecordPage {
  final List<PayrollRecordRow> records;
  final PayrollPageInfo page;
  final double totalGross;
  final double totalDeductions;
  final double totalNet;

  const PayrollRecordPage({
    this.records = const [],
    this.page = const PayrollPageInfo(),
    this.totalGross = 0,
    this.totalDeductions = 0,
    this.totalNet = 0,
  });

  factory PayrollRecordPage.fromJson(
    Map<String, dynamic> json,
    int fallbackSize,
  ) {
    final totals = json['totals'] is Map ? json['totals'] as Map : const {};
    return PayrollRecordPage(
      records: [
        for (final item in jsonList(json['results']))
          if (item is Map<String, dynamic>) PayrollRecordRow.fromJson(item),
      ],
      page: PayrollPageInfo.fromJson(json, fallbackSize),
      totalGross: jsonDouble(totals['gross_salary']),
      totalDeductions: jsonDouble(totals['total_deductions']),
      totalNet: jsonDouble(totals['net_salary']),
    );
  }
}
