import '../../utils/json_read.dart';

/// One row of `GET loan-repayments/browse/`: an amount taken off a loan.
class LoanRepayment {
  final int id;
  final int loanId;
  final String employeeId;
  final String employeeName;
  final String department;
  final String designation;
  final String loanTypeName;
  final String payPeriodName;
  final DateTime? repaymentDate;
  final double amountPaid;
  final double principalAmount;
  final double interestAmount;
  final String remarks;

  /// Where the money came from: payroll, a settlement, or entered by hand.
  final String sourceLabel;
  final double balanceAfter;

  /// The settlement it was paid under, which has a page of its own.
  final int? settlementId;

  const LoanRepayment({
    required this.id,
    this.loanId = 0,
    this.employeeId = '',
    this.employeeName = '',
    this.department = '',
    this.designation = '',
    this.loanTypeName = '',
    this.payPeriodName = '',
    this.repaymentDate,
    this.amountPaid = 0,
    this.principalAmount = 0,
    this.interestAmount = 0,
    this.remarks = '',
    this.sourceLabel = '',
    this.balanceAfter = 0,
    this.settlementId,
  });

  factory LoanRepayment.fromJson(Map<String, dynamic> json) => LoanRepayment(
    id: jsonInt(json['id']),
    loanId: jsonInt(json['loan_id']),
    employeeId: jsonString(json['employee_id']),
    employeeName: jsonString(json['employee_full_name']),
    department: jsonString(json['employee_department']),
    designation: jsonString(json['employee_designation']),
    loanTypeName: jsonString(json['loan_type_name']),
    payPeriodName: jsonString(json['pay_period_name']),
    repaymentDate: DateTime.tryParse(jsonString(json['repayment_date'])),
    amountPaid: jsonDouble(json['amount_paid']),
    principalAmount: jsonDouble(json['principal_amount']),
    interestAmount: jsonDouble(json['interest_amount']),
    remarks: jsonString(json['remarks']),
    sourceLabel: jsonString(json['source_label']),
    balanceAfter: jsonDouble(json['balance_after']),
    settlementId: jsonIntOrNull(json['settlement_id']),
  );

}
