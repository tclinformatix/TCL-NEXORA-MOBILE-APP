import '../../utils/json_read.dart';
import '../signatory_details_model.dart';

/// What a loan settlement can be: the whole balance, or a payment towards it.
abstract final class SettlementType {
  static const full = 'FULL';
  static const partial = 'PARTIAL';
}

/// What a part payment does to the installments still to come.
abstract final class SettlementReschedule {
  static const finishSooner = 'FINISH_SOONER';
  static const payLess = 'PAY_LESS';
}

/// What paying a loan off (or part of it) on [date] costs, as the server works
/// it out. The form's own fields ([loanId] and after) are absent from the quote
/// a settlement carries.
class LoanSettlementQuote {
  final DateTime? date;
  final String settlementType;
  final bool interestEnabled;
  final String interestMethodLabel;
  final bool interestWaived;
  final double principalOutstanding;
  final double overdueInterest;
  final double interestDue;

  /// What clears the loan (full), or the most a part payment can be.
  final double payoff;

  /// What is still to be received on the settlement.
  final double receivable;

  final double fullPayoff;
  final double arrears;
  final double installmentAmount;
  final bool canSettle;

  /// How much of the loan has not been paid out yet; it can't be settled in
  /// full until it has.
  final double undisbursed;
  final int? openSettlementId;

  const LoanSettlementQuote({
    this.date,
    this.settlementType = SettlementType.full,
    this.interestEnabled = false,
    this.interestMethodLabel = '',
    this.interestWaived = false,
    this.principalOutstanding = 0,
    this.overdueInterest = 0,
    this.interestDue = 0,
    this.payoff = 0,
    this.receivable = 0,
    this.fullPayoff = 0,
    this.arrears = 0,
    this.installmentAmount = 0,
    this.canSettle = false,
    this.undisbursed = 0,
    this.openSettlementId,
  });

  factory LoanSettlementQuote.fromJson(Map<String, dynamic> json) =>
      LoanSettlementQuote(
        date: jsonDateOrNull(json['date']),
        settlementType: jsonString(json['settlement_type']),
        interestEnabled: jsonBool(json['interest_enabled']),
        interestMethodLabel: jsonString(json['interest_method_label']),
        interestWaived: jsonBool(json['interest_waived']),
        principalOutstanding: jsonDouble(json['principal_outstanding']),
        overdueInterest: jsonDouble(json['overdue_interest']),
        interestDue: jsonDouble(json['interest_due']),
        payoff: jsonDouble(json['payoff']),
        receivable: jsonDouble(json['receivable']),
        fullPayoff: jsonDouble(json['full_payoff']),
        arrears: jsonDouble(json['arrears']),
        installmentAmount: jsonDouble(json['installment_amount']),
        canSettle: jsonBool(json['can_settle']),
        undisbursed: jsonDouble(json['undisbursed']),
        openSettlementId: jsonIntOrNull(json['open_settlement_id']),
      );
}

/// A settlement as a list shows it.
class LoanSettlement {
  final int id;
  final int loanId;
  final String employeeId;
  final String employeeName;
  final String loanTypeName;
  final double loanBalance;
  final String settlementType;
  final String settlementTypeLabel;
  final double amount;
  final DateTime? settlementDate;
  final String status;
  final String statusLabel;
  final double amountReceived;
  final bool closedShort;
  final bool canEdit;
  final bool canCancel;

  const LoanSettlement({
    required this.id,
    this.loanId = 0,
    this.employeeId = '',
    this.employeeName = '',
    this.loanTypeName = '',
    this.loanBalance = 0,
    this.settlementType = SettlementType.full,
    this.settlementTypeLabel = '',
    this.amount = 0,
    this.settlementDate,
    this.status = '',
    this.statusLabel = '',
    this.amountReceived = 0,
    this.closedShort = false,
    this.canEdit = false,
    this.canCancel = false,
  });

  LoanSettlement.fromJson(Map<String, dynamic> json)
    : id = jsonInt(json['id']),
      loanId = jsonInt(json['loan']),
      employeeId = jsonString(json['employee_id']),
      employeeName = jsonString(json['employee_full_name']),
      loanTypeName = jsonString(json['loan_type_name']),
      loanBalance = jsonDouble(json['loan_balance']),
      settlementType = jsonString(json['settlement_type'], SettlementType.full),
      settlementTypeLabel = jsonString(json['settlement_type_label']),
      amount = jsonDouble(json['amount']),
      settlementDate = jsonDateOrNull(json['settlement_date']),
      status = jsonString(json['status']),
      statusLabel = jsonString(json['status_label']),
      amountReceived = jsonDouble(json['amount_received']),
      closedShort = jsonBool(json['closed_short']),
      canEdit = jsonBool(json['can_edit']),
      canCancel = jsonBool(json['can_cancel']);

  bool get isFull => settlementType == SettlementType.full;
  bool get isDraft => status == 'DRAFT';

  /// Not finished one way or the other: the loan can't have a second one.
  bool get isOpen => const {
    'DRAFT',
    'PENDING',
    'APPROVED',
    'PARTIALLY_RECEIVED',
  }.contains(status);
}

/// Money Finance confirmed against a settlement.
class LoanSettlementReceipt {
  final int id;
  final double amount;
  final double principalAmount;
  final double interestAmount;
  final DateTime? receiptDate;
  final String paymentMethodLabel;
  final String chequeNumber;
  final String referenceNo;
  final String statusLabel;
  final bool isVoided;
  final String voidReason;

  LoanSettlementReceipt.fromJson(Map<String, dynamic> json)
    : id = jsonInt(json['id']),
      amount = jsonDouble(json['amount']),
      principalAmount = jsonDouble(json['principal_amount']),
      interestAmount = jsonDouble(json['interest_amount']),
      receiptDate = jsonDateOrNull(json['receipt_date']),
      paymentMethodLabel = jsonString(json['payment_method_label']),
      chequeNumber = jsonString(json['cheque_number']),
      referenceNo = jsonString(json['reference_no']),
      statusLabel = jsonString(json['status_label']),
      isVoided = jsonString(json['status']) == 'VOIDED',
      voidReason = jsonString(json['void_reason']);
}

/// A file the employee or HR added as proof of payment.
class LoanSettlementAttachment {
  final int id;
  final String fileName;
  final int fileSize;
  final DateTime? uploadedAt;

  LoanSettlementAttachment.fromJson(Map<String, dynamic> json)
    : id = jsonInt(json['id']),
      fileName = jsonString(json['original_filename'], 'Attachment'),
      fileSize = jsonInt(json['file_size']),
      uploadedAt = jsonDateOrNull(json['uploaded_at']);
}

/// A settlement with everything its own page shows.
class LoanSettlementDetails extends LoanSettlement {
  final String loanStatusLabel;
  final double loanAmount;
  final double loanPaid;
  final double installmentAmount;
  final String rescheduleOption;
  final String rescheduleOptionLabel;
  final String preferredPaymentMethod;
  final String preferredPaymentMethodLabel;
  final String waiverReason;
  final String reason;
  final String remarks;
  final double principalReceived;
  final double interestReceived;
  final String closeReason;
  final DateTime? closedAt;

  /// What is due today; null once the settlement is closed.
  final LoanSettlementQuote? quote;
  final List<LoanSettlementReceipt> receipts;
  final List<LoanSettlementAttachment> attachments;
  final HrmSignatoryDetails? signatoryDetails;
  final SignatoryHistory? signatoryHistory;

  LoanSettlementDetails.fromJson(super.json)
    : loanStatusLabel = jsonString(
        jsonMap(json['loan_details'])['status_label'],
      ),
      loanAmount = jsonDouble(jsonMap(json['loan_details'])['loan_amount']),
      loanPaid = jsonDouble(jsonMap(json['loan_details'])['total_paid']),
      installmentAmount = jsonDouble(
        jsonMap(json['loan_details'])['installment_amount'],
      ),
      rescheduleOption = jsonString(
        json['reschedule_option'],
        SettlementReschedule.finishSooner,
      ),
      rescheduleOptionLabel = jsonString(json['reschedule_option_label']),
      preferredPaymentMethod = jsonString(json['preferred_payment_method']),
      preferredPaymentMethodLabel = jsonString(
        json['preferred_payment_method_label'],
      ),
      waiverReason = jsonString(json['waiver_reason']),
      reason = jsonString(json['reason']),
      remarks = jsonString(json['remarks']),
      principalReceived = jsonDouble(json['principal_received']),
      interestReceived = jsonDouble(json['interest_received']),
      closeReason = jsonString(json['close_reason']),
      closedAt = jsonDateOrNull(json['closed_at']),
      quote = json['quote'] is Map
          ? LoanSettlementQuote.fromJson(jsonMap(json['quote']))
          : null,
      receipts = [
        for (final item in jsonMaps(json['receipts']))
          LoanSettlementReceipt.fromJson(item),
      ],
      attachments = [
        for (final item in jsonMaps(json['attachments']))
          LoanSettlementAttachment.fromJson(item),
      ],
      signatoryDetails = json['signatory_details'] is Map
          ? HrmSignatoryDetails.fromJson(jsonMap(json['signatory_details']))
          : null,
      signatoryHistory = SignatoryHistory.tryParse(json['signatory_history']),
      super.fromJson();

  /// Proof can be added until the settlement is closed, but only taken away
  /// before anyone has relied on it.
  bool get canAddProof => isOpen;
  bool get canRemoveProof => status == 'DRAFT' || status == 'PENDING';
}
