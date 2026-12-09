import '../../utils/json_read.dart';

/// One row of `GET loan-repayments/fetch-all/`: an amount taken off a loan.
class LoanRepayment {
  final int id;
  final int loanId;
  final String employeeId;
  final String employeeName;
  final String department;
  final String designation;
  final String loanTypeName;
  final int? payPeriodId;
  final String payPeriodName;
  final DateTime? repaymentDate;
  final double amountPaid;
  final double principalAmount;
  final double interestAmount;
  final String remarks;

  const LoanRepayment({
    required this.id,
    this.loanId = 0,
    this.employeeId = '',
    this.employeeName = '',
    this.department = '',
    this.designation = '',
    this.loanTypeName = '',
    this.payPeriodId,
    this.payPeriodName = '',
    this.repaymentDate,
    this.amountPaid = 0,
    this.principalAmount = 0,
    this.interestAmount = 0,
    this.remarks = '',
  });

  factory LoanRepayment.fromJson(Map<String, dynamic> json) => LoanRepayment(
    id: jsonInt(json['id']),
    loanId: jsonInt(json['loan']),
    employeeId: jsonString(json['employee_id']),
    employeeName: jsonString(json['employee_full_name']),
    department: jsonString(json['employee_department']),
    designation: jsonString(json['employee_designation']),
    loanTypeName: jsonString(json['loan_type_name']),
    payPeriodId: jsonIntOrNull(json['pay_period']),
    payPeriodName: jsonString(json['pay_period_name']),
    repaymentDate: DateTime.tryParse(jsonString(json['repayment_date'])),
    amountPaid: jsonDouble(json['amount_paid']),
    principalAmount: jsonDouble(json['principal_amount']),
    interestAmount: jsonDouble(json['interest_amount']),
    remarks: jsonString(json['remarks']),
  );

  bool matches(String query) {
    final q = query.trim().toLowerCase();
    return q.isEmpty ||
        employeeId.toLowerCase().contains(q) ||
        employeeName.toLowerCase().contains(q) ||
        loanTypeName.toLowerCase().contains(q) ||
        payPeriodName.toLowerCase().contains(q);
  }
}
