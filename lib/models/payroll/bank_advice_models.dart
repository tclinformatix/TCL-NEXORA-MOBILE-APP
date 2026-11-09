import '../applicationTemplates/application_template_models.dart';

int _asInt(dynamic v, [int fallback = 0]) =>
    v is int ? v : int.tryParse(v?.toString() ?? '') ?? fallback;

double _asDouble(dynamic v, [double fallback = 0]) =>
    v is num ? v.toDouble() : double.tryParse(v?.toString() ?? '') ?? fallback;

bool _asBool(dynamic v, [bool fallback = false]) => v is bool ? v : fallback;

String _asString(dynamic v) => v?.toString() ?? '';

DateTime? _asDate(dynamic v) => DateTime.tryParse(v?.toString() ?? '');

List<String> _asStringList(dynamic v) =>
    v is List ? [for (final e in v) e.toString()] : const [];

List<Map<String, dynamic>> _asMapList(dynamic v) => v is List
    ? [
        for (final entry in v)
          if (entry is Map) entry.cast<String, dynamic>(),
      ]
    : const [];

// ── Status ──────────────────────────────────────────────────────────────────

/// A letter's life: raised as a draft, handed to the bank (issued, which
/// freezes its figures), paid against, or withdrawn.
class BankAdviceStatus {
  static const draft = 'DRAFT';
  static const issued = 'ISSUED';
  static const disbursed = 'DISBURSED';
  static const cancelled = 'CANCELLED';

  /// The filter's choices, in the order the web offers them.
  static const List<({String value, String label})> options = [
    (value: draft, label: 'Draft'),
    (value: issued, label: 'Issued'),
    (value: disbursed, label: 'Disbursed'),
    (value: cancelled, label: 'Cancelled'),
  ];

  static String labelOf(String value) {
    for (final option in options) {
      if (option.value == value.toUpperCase()) return option.label;
    }
    return value;
  }
}

// ── Register ────────────────────────────────────────────────────────────────

/// One row of the register: everything but the schedule (a year's list is
/// hundreds of letters, so the server leaves the employee lines out).
class BankAdviceSummary {
  final int id;
  final int companyId;
  final String companyName;
  final int payrollRunId;
  final String runName;
  final String payPeriodName;
  final String referenceNo;
  final DateTime? adviceDate;
  final String bankName;
  final String branchName;
  final String purpose;
  final double totalAmount;
  final String status;
  final String statusDisplay;
  final int employeeCount;
  final List<String> locationNames;

  const BankAdviceSummary({
    required this.id,
    required this.referenceNo,
    required this.status,
    this.companyId = 0,
    this.companyName = '',
    this.payrollRunId = 0,
    this.runName = '',
    this.payPeriodName = '',
    this.adviceDate,
    this.bankName = '',
    this.branchName = '',
    this.purpose = '',
    this.totalAmount = 0,
    this.statusDisplay = '',
    this.employeeCount = 0,
    this.locationNames = const [],
  });

  factory BankAdviceSummary.fromJson(Map<String, dynamic> json) {
    return BankAdviceSummary(
      id: _asInt(json['id']),
      companyId: _asInt(json['company']),
      companyName: _asString(json['company_name']),
      payrollRunId: _asInt(json['payroll_run']),
      runName: _asString(json['run_name']),
      payPeriodName: _asString(json['pay_period_name']),
      referenceNo: _asString(json['reference_no']),
      adviceDate: _asDate(json['advice_date']),
      bankName: _asString(json['bank_name']),
      branchName: _asString(json['branch_name']),
      purpose: _asString(json['purpose']),
      totalAmount: _asDouble(json['total_amount']),
      status: _asString(json['status']),
      statusDisplay: _asString(json['status_display']),
      employeeCount: _asInt(json['employee_count']),
      locationNames: _asStringList(json['location_names']),
    );
  }

  String get statusLabel =>
      statusDisplay.isEmpty ? BankAdviceStatus.labelOf(status) : statusDisplay;

  /// "Head Office, Plant 2" — or what the web prints when the letter was raised
  /// for hand-picked employees rather than whole locations.
  String get coverage =>
      locationNames.isEmpty ? 'Selected employees' : locationNames.join(', ');
}

// ── One letter ──────────────────────────────────────────────────────────────

/// One row of a letter's schedule: who the bank was told to credit, and how
/// much, as it stood when the letter was raised.
class BankAdviceLine {
  final int id;
  final int serial;
  final String employeeCode;
  final String employeeName;
  final String designation;
  final String projectCode;
  final String accountNumber;
  final double amount;
  final String purpose;
  final String remarks;

  const BankAdviceLine({
    required this.id,
    required this.serial,
    required this.employeeName,
    required this.amount,
    this.employeeCode = '',
    this.designation = '',
    this.projectCode = '',
    this.accountNumber = '',
    this.purpose = '',
    this.remarks = '',
  });

  factory BankAdviceLine.fromJson(Map<String, dynamic> json) {
    return BankAdviceLine(
      id: _asInt(json['id']),
      serial: _asInt(json['serial']),
      employeeCode: _asString(json['employee_code']),
      employeeName: _asString(json['employee_name']),
      designation: _asString(json['designation']),
      projectCode: _asString(json['project_code']),
      accountNumber: _asString(json['account_number']),
      amount: _asDouble(json['amount']),
      purpose: _asString(json['purpose']),
      remarks: _asString(json['remarks']),
    );
  }

  /// The bank cannot credit a row without an account number.
  bool get missingAccount => accountNumber.trim().isEmpty;
}

class BankAdviceModel {
  final int id;
  final int companyId;
  final String companyName;
  final int payrollRunId;
  final String runName;
  final String payPeriodName;
  final int? templateId;
  final String templateName;
  final String referenceNo;
  final DateTime? adviceDate;
  final String bankName;
  final String bankShort;
  final String branchName;
  final String branchCity;
  final String recipientDesignation;
  final String companyAccountNo;
  final String signatoryName;
  final String signatoryDesignation;
  final String purpose;
  final List<String> locationNames;
  final double totalAmount;
  final String amountInWords;
  final String status;
  final String statusDisplay;
  final String notes;

  /// The payment batch this letter was paid against, once it has been.
  final String disbursementBatchSeq;
  final int employeeCount;
  final DateTime? issuedAt;
  final List<BankAdviceLine> lines;

  const BankAdviceModel({
    required this.id,
    required this.referenceNo,
    required this.status,
    this.companyId = 0,
    this.companyName = '',
    this.payrollRunId = 0,
    this.runName = '',
    this.payPeriodName = '',
    this.templateId,
    this.templateName = '',
    this.adviceDate,
    this.bankName = '',
    this.bankShort = '',
    this.branchName = '',
    this.branchCity = '',
    this.recipientDesignation = '',
    this.companyAccountNo = '',
    this.signatoryName = '',
    this.signatoryDesignation = '',
    this.purpose = '',
    this.locationNames = const [],
    this.totalAmount = 0,
    this.amountInWords = '',
    this.statusDisplay = '',
    this.notes = '',
    this.disbursementBatchSeq = '',
    this.employeeCount = 0,
    this.issuedAt,
    this.lines = const [],
  });

  factory BankAdviceModel.fromJson(Map<String, dynamic> json) {
    final lines = [
      for (final entry in _asMapList(json['lines']))
        BankAdviceLine.fromJson(entry),
    ]..sort((a, b) => a.serial.compareTo(b.serial));
    return BankAdviceModel(
      id: _asInt(json['id']),
      companyId: _asInt(json['company']),
      companyName: _asString(json['company_name']),
      payrollRunId: _asInt(json['payroll_run']),
      runName: _asString(json['run_name']),
      payPeriodName: _asString(json['pay_period_name']),
      templateId: json['template'] == null ? null : _asInt(json['template']),
      templateName: _asString(json['template_name']),
      referenceNo: _asString(json['reference_no']),
      adviceDate: _asDate(json['advice_date']),
      bankName: _asString(json['bank_name']),
      bankShort: _asString(json['bank_short']),
      branchName: _asString(json['branch_name']),
      branchCity: _asString(json['branch_city']),
      recipientDesignation: _asString(json['recipient_designation']),
      companyAccountNo: _asString(json['company_account_no']),
      signatoryName: _asString(json['signatory_name']),
      signatoryDesignation: _asString(json['signatory_designation']),
      purpose: _asString(json['purpose']),
      locationNames: _asStringList(json['location_names']),
      totalAmount: _asDouble(json['total_amount']),
      amountInWords: _asString(json['amount_in_words']),
      status: _asString(json['status']),
      statusDisplay: _asString(json['status_display']),
      notes: _asString(json['notes']),
      disbursementBatchSeq: _asString(json['disbursement_batch_seq']),
      employeeCount: _asInt(json['employee_count'], lines.length),
      issuedAt: _asDate(json['issued_at']),
      lines: lines,
    );
  }

  String get statusLabel =>
      statusDisplay.isEmpty ? BankAdviceStatus.labelOf(status) : statusDisplay;

  bool get isDraft => status == BankAdviceStatus.draft;
  bool get isIssued => status == BankAdviceStatus.issued;
  bool get isDisbursed => status == BankAdviceStatus.disbursed;
  bool get isCancelled => status == BankAdviceStatus.cancelled;

  String get coverage =>
      locationNames.isEmpty ? 'Selected employees' : locationNames.join(', ');

  /// Rows the bank cannot credit.
  List<BankAdviceLine> get linesMissingAccount => [
    for (final line in lines)
      if (line.missingAccount) line,
  ];

  /// The layout it prints on; the web says "Built-in" when it has none.
  String get layoutLabel => templateName.isEmpty ? 'Built-in' : templateName;
}

/// What issuing answers with: the letter, and what a person must know before
/// walking it to the branch (employees with no account number, people already
/// on another advice for the run).
class BankAdviceActionResult {
  final BankAdviceModel advice;
  final List<String> warnings;

  const BankAdviceActionResult({
    required this.advice,
    this.warnings = const [],
  });

  factory BankAdviceActionResult.fromJson(Map<String, dynamic> json) {
    return BankAdviceActionResult(
      advice: BankAdviceModel.fromJson(json),
      warnings: _asStringList(json['warnings']),
    );
  }
}

// ── Templates ───────────────────────────────────────────────────────────────

/// How every figure on the letter is grouped. A clerk at a Dhaka branch checks
/// 20,83,301, not 2,083,301, so this is worth getting right once.
class BankAdviceNumberFormat {
  static const southAsian = 'SOUTH_ASIAN';
  static const international = 'INTERNATIONAL';

  static const List<({String value, String label})> options = [
    (value: southAsian, label: 'Lakh / Crore — 20,83,301'),
    (value: international, label: 'Thousands — 2,083,301'),
  ];

  static String labelOf(String value) {
    for (final option in options) {
      if (option.value == value) return option.label;
    }
    return value;
  }
}

/// The accent a new bank advice layout starts with (the web's, a bank blue).
const String kBankAdviceAccentColor = '#1f4e79';

class BankAdviceTemplateModel {
  final int id;
  final int companyId;
  final String name;
  final String description;
  final bool isDefault;
  final bool isActive;

  /// Off by default: these letters are printed on the company's own letterhead
  /// paper, so drawing one would print a second over the first.
  final bool showLetterhead;
  final String accentColor;
  final double bodyFontSize;
  final String numberFormat;

  /// The stored blocks, each `{type, ...fields}`.
  final List<Map<String, dynamic>> blocks;
  final int blockCount;
  final DateTime? updatedAt;

  const BankAdviceTemplateModel({
    required this.id,
    required this.companyId,
    required this.name,
    required this.description,
    required this.isDefault,
    required this.isActive,
    required this.showLetterhead,
    required this.accentColor,
    required this.bodyFontSize,
    required this.numberFormat,
    required this.blocks,
    required this.blockCount,
    this.updatedAt,
  });

  factory BankAdviceTemplateModel.fromJson(Map<String, dynamic> json) {
    final blocks = _asMapList(json['blocks']);
    return BankAdviceTemplateModel(
      id: _asInt(json['id']),
      companyId: _asInt(json['company']),
      name: _asString(json['name']),
      description: _asString(json['description']),
      isDefault: _asBool(json['is_default']),
      isActive: _asBool(json['is_active'], true),
      showLetterhead: _asBool(json['show_letterhead']),
      accentColor: json['accent_color']?.toString().isNotEmpty == true
          ? json['accent_color'].toString()
          : kBankAdviceAccentColor,
      bodyFontSize: _asDouble(json['body_font_size'], kDefaultBodyFontSize),
      numberFormat: json['number_format']?.toString().isNotEmpty == true
          ? json['number_format'].toString()
          : BankAdviceNumberFormat.southAsian,
      blocks: blocks,
      blockCount: _asInt(json['block_count'], blocks.length),
      updatedAt: _asDate(json['updated_at']),
    );
  }
}

/// The starting value of each block's fields. Mirrors `BLOCK_SCHEMA` in
/// `service_payroll/utils/bank_advice_templates/blocks.py`, which is the
/// authority; the catalogue's `block_schema` carries the same defaults and is
/// preferred when present, so this is the fallback rather than a second source.
const Map<String, Map<String, dynamic>> kBankAdviceBlockDefaults = {
  'ref_date': {
    'show_ref': true,
    'ref_label': 'Ref',
    'show_date': true,
    'date_label': 'Date',
  },
  'recipient': {'text': ''},
  'subject': {'text': '', 'underline': true},
  'salutation': {'text': 'Dear Sir,'},
  'body': {'text': ''},
  'schedule_table': {
    'columns': <String>[
      'serial',
      'employee_code',
      'employee_name',
      'designation',
      'project_code',
      'account_number',
      'amount',
    ],
    'heading': 'Schedule of Salary Disbursement',
    'group_by_location': false,
    'show_totals': true,
  },
  'totals': {'label': 'Total', 'show_employee_count': true},
  'amount_in_words': {'label': 'In words'},
  'signatory_block': {
    'closing': 'Thanking you,',
    'company_line': 'Yours faithfully,\nFor {{company_name}}',
    'name': '{{md_name}}',
    'designation': '{{md_designation}}',
    'show_rule': true,
  },
  'enclosure': {'text': ''},
  'note': {'text': ''},
  'spacer': {'height': 12},
};
