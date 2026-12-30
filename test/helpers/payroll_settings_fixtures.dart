import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/payroll/attendance_pay_rule_models.dart';
import 'package:nexora/models/payroll/payroll_disbursement_settings_models.dart';
import 'package:nexora/models/payroll/payroll_settings_models.dart';
import 'package:nexora/models/salaryAdvance/salary_advance_management_models.dart';
import 'package:nexora/models/utils_paginated_list_model.dart';
import 'package:nexora/repositories/payrollRepositories/attendance_pay_rule_repository.dart';
import 'package:nexora/repositories/payrollRepositories/payroll_disbursement_settings_repository.dart';
import 'package:nexora/repositories/payrollRepositories/payroll_settings_repository.dart';
import 'package:nexora/utils/api_exception.dart';

ApiException apiError(String message, {int statusCode = 400}) =>
    ApiException(statusCode: statusCode, message: message);

// ── Payroll settings ────────────────────────────────────────────────────────

/// A configured record, in the shape `company-payroll-settings/` sends
/// (decimals as strings, dates as `YYYY-MM-DD`).
Map<String, dynamic> payrollSettingsJson({
  int id = 5,
  int company = 7,
  String companyName = 'Tanvir Constructions',
  bool taxEnabled = true,
  bool autoTax = true,
  bool overtime = true,
  bool latePenalty = true,
  String exemptionType = 'FIXED',
  int exemptionAmount = 450000,
}) => {
  'id': id,
  'company': company,
  'company_name': companyName,
  'payroll_frequency': 'MONTHLY',
  'currency': 'BDT',
  'pay_period_start_day': 1,
  'pay_period_end_day': 31,
  'default_payment_date': 5,
  'overtime_calculation_enabled': overtime,
  'standard_working_hours_per_day': '8.00',
  'overtime_multiplier': '1.50',
  'tax_calculation_enabled': taxEnabled,
  'auto_calculate_tax': autoTax,
  'round_tax': true,
  'auto_calculate_statutory_deductions': true,
  'allow_negative_pay': false,
  'allow_late_penalty': latePenalty,
  'round_to_nearest_cent': true,
  'fiscal_start': '2026-07-01',
  'fiscal_end': '2027-06-30',
  'exemption_type': exemptionType,
  'exemption_amount': exemptionAmount,
  'company_tax_percentage': '100.00',
  'rebate_percentage': '3.00',
  'late_days_amount': '1.00',
  'late_days_threshold': 3,
  'late_penalty_percentage': '80.00',
  'use_fixed_30_days': true,
  'created_at': '2026-10-01T09:30:00+06:00',
  'updated_at': '2026-10-05T14:00:00+06:00',
};

PayrollSettingsModel payrollSettings({
  bool taxEnabled = true,
  bool autoTax = true,
  bool overtime = true,
  bool latePenalty = true,
  String exemptionType = 'FIXED',
  int exemptionAmount = 450000,
}) => PayrollSettingsModel.fromJson(
  payrollSettingsJson(
    taxEnabled: taxEnabled,
    autoTax: autoTax,
    overtime: overtime,
    latePenalty: latePenalty,
    exemptionType: exemptionType,
    exemptionAmount: exemptionAmount,
  ),
);

const List<PayrollSettingsCompanyModel> payrollCompanies = [
  PayrollSettingsCompanyModel(
    id: 7,
    name: 'Tanvir Constructions',
    shortName: 'TCL',
  ),
  PayrollSettingsCompanyModel(id: 8, name: 'Tanvir Textiles', shortName: 'TTL'),
];

const PayrollSettingsUtils payrollSettingsUtils = PayrollSettingsUtils(
  companies: payrollCompanies,
  frequencyChoices: {'WEEKLY': 'Weekly', 'MONTHLY': 'Monthly'},
  currencyChoices: {'BDT': 'Bangladeshi Taka', 'USD': 'US Dollar'},
  exemptionChoices: {'FIXED': 'fixed', 'PERCENTAGE': 'percentage'},
);

/// Serves one company's settings (or none) and records every write.
class FakePayrollSettingsRepository extends Fake
    implements PayrollSettingsRepository {
  /// Settings by company id; a company without an entry is "not configured".
  final Map<int, PayrollSettingsModel> byCompany;
  PayrollSettingsUtils utils;

  FakePayrollSettingsRepository({
    Map<int, PayrollSettingsModel>? byCompany,
    this.utils = payrollSettingsUtils,
  }) : byCompany = byCompany ?? {7: payrollSettings()};

  final List<int> settingsRequests = [];
  final List<Map<String, dynamic>> created = [];
  final List<({String id, Map<String, dynamic> data})> updated = [];
  final List<String> deleted = [];

  ApiException? utilsError;
  ApiException? settingsError;
  ApiException? mutationError;

  @override
  Future<PayrollSettingsUtils> fetchUtils() async {
    final error = utilsError;
    if (error != null) throw error;
    return utils;
  }

  @override
  Future<PayrollSettingsModel?> fetchSettings({required int companyId}) async {
    settingsRequests.add(companyId);
    final error = settingsError;
    if (error != null) throw error;
    return byCompany[companyId];
  }

  @override
  Future<PayrollSettingsModel> createSettings(Map<String, dynamic> body) async {
    final error = mutationError;
    if (error != null) throw error;
    created.add(body);
    final settings = PayrollSettingsModel.fromJson({
      ...payrollSettingsJson(company: body['company'] as int),
      ...body,
    });
    byCompany[settings.company] = settings;
    return settings;
  }

  @override
  Future<PayrollSettingsModel> updateSettings(
    String pk,
    Map<String, dynamic> body,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    updated.add((id: pk, data: body));
    final settings = PayrollSettingsModel.fromJson({
      ...payrollSettingsJson(company: body['company'] as int),
      ...body,
    });
    byCompany[settings.company] = settings;
    return settings;
  }

  @override
  Future<String?> deleteSettings(String pk) async {
    final error = mutationError;
    if (error != null) throw error;
    deleted.add(pk);
    byCompany.removeWhere((_, s) => s.id.toString() == pk);
    return null;
  }

  @override
  Future<AuditHistoryByIdResponse<PayrollSettingsHistoryByIdData>>
  fetchHistoryById(String pk) async => throw apiError('history not faked');
}

// ── Disbursement defaults ───────────────────────────────────────────────────

Map<String, dynamic> disbursementSettingsJson({
  int? id = 3,
  int company = 7,
  String method = 'BANK',
  String bankAccountId = 'bank-1',
  String cashAccountId = '',
  bool allowOverride = true,
  bool followsApproval = false,
  String pattern = '{company_short}/{serial:04d}',
  int serial = 12,
  int? template,
}) => {
  'id': id,
  'company': company,
  'company_name': id == null ? null : 'Tanvir Constructions',
  'configured': id != null,
  'default_payment_method': method,
  'default_erp_bank_account_id': bankAccountId,
  'default_cash_account_id': cashAccountId,
  'allow_method_override': allowOverride,
  'bank_advice_follows_approval': followsApproval,
  'bank_advice_ref_pattern': pattern,
  'bank_advice_serial': serial,
  'default_advice_template': template,
  'default_advice_template_name': template == null ? '' : 'Standard Letter',
};

Map<String, dynamic> bankAccountJson({
  String id = 'bank-1',
  String bank = 'City Bank',
  String number = '1234567890',
  bool isDefault = false,
}) => {
  'id': id,
  'bank_name': bank,
  'account_number': number,
  'is_default': isDefault,
  'ledger_account_code': '1010',
};

class FakePayrollDisbursementSettingsRepository extends Fake
    implements PayrollDisbursementSettingsRepository {
  PayrollDisbursementSettingsModel settings;
  List<PayrollBankAdviceTemplateOption> templates;
  List<SalaryAdvanceErpBankAccountModel> bankAccounts;
  List<SalaryAdvanceErpCashAccountModel> cashAccounts;

  FakePayrollDisbursementSettingsRepository({
    PayrollDisbursementSettingsModel? settings,
    List<PayrollBankAdviceTemplateOption>? templates,
    List<SalaryAdvanceErpBankAccountModel>? bankAccounts,
    List<SalaryAdvanceErpCashAccountModel>? cashAccounts,
  }) : settings =
           settings ??
           PayrollDisbursementSettingsModel.fromJson(
             disbursementSettingsJson(),
           ),
       templates =
           templates ??
           const [
             PayrollBankAdviceTemplateOption(
               id: 1,
               name: 'Standard Letter',
               isDefault: true,
             ),
           ],
       bankAccounts =
           bankAccounts ??
           [
             SalaryAdvanceErpBankAccountModel.fromJson(bankAccountJson()),
             SalaryAdvanceErpBankAccountModel.fromJson(
               bankAccountJson(
                 id: 'bank-2',
                 bank: 'Dutch Bangla Bank',
                 number: '99887766',
               ),
             ),
           ],
       cashAccounts =
           cashAccounts ??
           [
             SalaryAdvanceErpCashAccountModel.fromJson({
               'id': 'cash-1',
               'code': 'CASH-01',
               'name': 'Petty Cash',
               'is_default': false,
             }),
           ];

  final List<({int? id, Map<String, dynamic> body})> saved = [];
  ApiException? settingsError;
  ApiException? templatesError;
  ApiException? bankAccountsError;
  ApiException? saveError;

  @override
  Future<PayrollDisbursementSettingsModel> fetchSettings({
    required int companyId,
  }) async {
    final error = settingsError;
    if (error != null) throw error;
    return settings;
  }

  @override
  Future<PayrollDisbursementSettingsModel> saveSettings({
    required int? id,
    required Map<String, dynamic> body,
  }) async {
    final error = saveError;
    if (error != null) throw error;
    saved.add((id: id, body: body));
    settings = PayrollDisbursementSettingsModel.fromJson({
      ...disbursementSettingsJson(id: id ?? 99),
      ...body,
    });
    return settings;
  }

  @override
  Future<List<PayrollBankAdviceTemplateOption>> fetchAdviceTemplates({
    required int companyId,
  }) async {
    final error = templatesError;
    if (error != null) throw error;
    return templates;
  }

  @override
  Future<List<SalaryAdvanceErpBankAccountModel>> fetchErpBankAccounts({
    required int companyId,
  }) async {
    final error = bankAccountsError;
    if (error != null) throw error;
    return bankAccounts;
  }

  @override
  Future<List<SalaryAdvanceErpCashAccountModel>> fetchErpCashAccounts({
    required int companyId,
  }) async => cashAccounts;
}

// ── Attendance pay rules ────────────────────────────────────────────────────

Map<String, dynamic> attendancePayRuleJson({
  required int id,
  String status = 'half_day',
  String statusDisplay = 'Half Day',
  String mode = 'PER_OCCURRENCE',
  String modeDisplay = 'Per Occurrence',
  String payPercentage = '50.00',
  int threshold = 1,
  String penaltyDays = '1.00',
  String penaltyPercentage = '100.00',
  int? location,
  String? locationName,
  int? department,
  String? departmentName,
  String scopeLabel = 'Company-wide',
  String effectiveFrom = '2026-07-01',
  String? effectiveTo,
  bool isActive = true,
  String summary =
      'Each day of half day is paid at 50.00% of the daily wage (50.00% deducted).',
  int company = 7,
}) => {
  'id': id,
  'company': company,
  'company_name': 'Tanvir Constructions',
  'location': location,
  'location_name': locationName,
  'department': department,
  'department_name': departmentName,
  'scope_label': scopeLabel,
  'status': status,
  'status_display': statusDisplay,
  'mode': mode,
  'mode_display': modeDisplay,
  'pay_percentage': payPercentage,
  'occurrence_threshold': threshold,
  'penalty_days': penaltyDays,
  'penalty_percentage': penaltyPercentage,
  'effective_from': effectiveFrom,
  'effective_to': effectiveTo,
  'is_active': isActive,
  'summary': summary,
  'created_at': '2026-10-01T09:30:00+06:00',
  'updated_at': '2026-10-05T14:00:00+06:00',
};

AttendancePayRuleModel attendancePayRule({
  required int id,
  String status = 'half_day',
  String statusDisplay = 'Half Day',
  bool isActive = true,
}) => AttendancePayRuleModel.fromJson(
  attendancePayRuleJson(
    id: id,
    status: status,
    statusDisplay: statusDisplay,
    isActive: isActive,
  ),
);

/// Three rules: a company-wide half-day rule, a company-wide threshold late
/// rule (the one the backend mirrors onto the settings) and an inactive,
/// location-scoped absent rule.
List<AttendancePayRuleModel> defaultRules() => [
  attendancePayRule(id: 1),
  AttendancePayRuleModel.fromJson(
    attendancePayRuleJson(
      id: 2,
      status: 'late',
      statusDisplay: 'Late',
      mode: 'THRESHOLD',
      modeDisplay: 'Threshold',
      threshold: 3,
      penaltyDays: '1.00',
      penaltyPercentage: '80.00',
      summary: 'Every 3 day(s) of late deducts 80.00% of 1.00 day(s) of wage.',
    ),
  ),
  AttendancePayRuleModel.fromJson(
    attendancePayRuleJson(
      id: 3,
      status: 'absent',
      statusDisplay: 'Absent',
      payPercentage: '0.00',
      location: 4,
      locationName: 'Ashulia Plant',
      scopeLabel: 'Ashulia Plant (all departments)',
      isActive: false,
      summary: 'Each day of absent is paid at 0.00% of the daily wage.',
    ),
  ),
];

const AttendancePayRuleUtils attendancePayRuleUtils = AttendancePayRuleUtils(
  companies: payrollCompanies,
  statusChoices: {
    'present': 'Present',
    'absent': 'Absent',
    'late': 'Late',
    'half_day': 'Half Day',
    'unrecorded': 'Unrecorded (No Attendance Record)',
  },
  modeChoices: {'PER_OCCURRENCE': 'Per Occurrence', 'THRESHOLD': 'Threshold'},
);

UtilsPaginatedList<T> pageOf<T>(List<T> items, {String? next}) =>
    UtilsPaginatedList<T>(count: items.length, next: next, results: items);

/// Serves rules and the pickers, recording what it was asked. Filters are
/// recorded, not applied: the tests are about what the app sends.
class FakeAttendancePayRuleRepository extends Fake
    implements AttendancePayRuleRepository {
  List<AttendancePayRuleModel> rules;
  AttendancePayRuleUtils utils;

  FakeAttendancePayRuleRepository({
    List<AttendancePayRuleModel>? rules,
    this.utils = attendancePayRuleUtils,
  }) : rules = rules ?? defaultRules();

  /// One map per `fetchRules` call, in order.
  final List<Map<String, dynamic>> ruleQueries = [];
  final List<Map<String, dynamic>> created = [];
  final List<({String id, Map<String, dynamic> data})> updated = [];
  final List<String> deleted = [];
  final List<({String employeeId, int payPeriodId})> previews = [];
  final List<String?> locationSearches = [];

  ApiException? utilsError;
  ApiException? rulesError;
  ApiException? mutationError;
  ApiException? previewError;

  List<AttendancePayRuleScopeOption> locations = const [
    AttendancePayRuleScopeOption(id: 4, label: 'Ashulia Plant'),
    AttendancePayRuleScopeOption(id: 5, label: 'Head Office'),
  ];
  List<AttendancePayRuleScopeOption> departments = const [
    AttendancePayRuleScopeOption(
      id: 11,
      label: 'Civil Engineering — Ashulia Plant',
    ),
    AttendancePayRuleScopeOption(id: 12, label: 'Store — Head Office'),
  ];

  /// What a successful preview answers.
  AttendancePayPreviewResult previewResult =
      AttendancePayPreviewResult.fromJson({
        'employee_id': 'TCL10125',
        'pay_period': 'October 2026',
        'daily_wage': '1666.67',
        'scope': {'location': 'Ashulia Plant', 'department': null},
        'day_counts': {'present': 20, 'half_day': 2, 'late': 3},
        'line_items': [
          {
            'description': 'Half Day Deduction',
            'amount': '1666.67',
            'explanation': '2 half day(s) at 50% pay.',
            'formula': '1666.67 x 50% x 2',
          },
        ],
        'total': '1666.67',
      });

  @override
  Future<AttendancePayRuleUtils> fetchUtils() async {
    final error = utilsError;
    if (error != null) throw error;
    return utils;
  }

  @override
  Future<AttendancePayRuleScopeUtils> fetchScopeOptions({
    required int companyId,
    bool locations = false,
    bool departments = false,
    String? locationSearch,
    String? departmentSearch,
    Map<String, dynamic>? pageParams,
  }) async => AttendancePayRuleScopeUtils(
    locations: locations ? pageOf(this.locations) : null,
    departments: departments ? pageOf(this.departments) : null,
  );

  @override
  Future<UtilsPaginatedList<AttendancePayRuleScopeOption>?>
  fetchLocationOptions({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    locationSearches.add(search);
    return pageOf(
      search == null
          ? locations
          : locations.where((l) => l.label.contains(search)).toList(),
    );
  }

  @override
  Future<UtilsPaginatedList<AttendancePayRuleScopeOption>?>
  fetchDepartmentOptions({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async => pageOf(departments);

  @override
  Future<UtilsPaginatedList<AttendancePayPreviewEmployeeOption>?>
  fetchEmployeeOptions({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async => pageOf(const [
    AttendancePayPreviewEmployeeOption(
      employeeId: 'TCL10125',
      label: 'Ahsanul Amin Shanto (TCL10125)',
    ),
  ]);

  @override
  Future<UtilsPaginatedList<AttendancePayPreviewPeriodOption>?>
  fetchPayPeriodOptions({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async => pageOf(const [
    AttendancePayPreviewPeriodOption(id: 21, name: 'October 2026'),
  ]);

  @override
  Future<List<AttendancePayRuleModel>> fetchRules({
    required int companyId,
    String? status,
    int? locationId,
    int? departmentId,
    bool? isActive,
    String? search,
  }) async {
    ruleQueries.add({
      'company_id': companyId,
      'status': status,
      'location_id': locationId,
      'department_id': departmentId,
      'is_active': isActive,
      'search': search,
    });
    final error = rulesError;
    if (error != null) throw error;
    return rules;
  }

  @override
  Future<AttendancePayRuleModel> createRule(Map<String, dynamic> body) async {
    final error = mutationError;
    if (error != null) throw error;
    created.add(body);
    final rule = AttendancePayRuleModel.fromJson(
      attendancePayRuleJson(id: 100 + created.length),
    );
    rules = [...rules, rule];
    return rule;
  }

  @override
  Future<AttendancePayRuleModel> updateRule(
    String pk,
    Map<String, dynamic> body,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    updated.add((id: pk, data: body));
    return rules.firstWhere((r) => r.id.toString() == pk);
  }

  @override
  Future<String?> deleteRule(String pk) async {
    final error = mutationError;
    if (error != null) throw error;
    deleted.add(pk);
    rules = rules.where((r) => r.id.toString() != pk).toList();
    return 'Rule deleted. This status is now paid in full unless a broader rule still covers it.';
  }

  @override
  Future<AttendancePayPreviewResult> fetchPreview({
    required String employeeId,
    required int payPeriodId,
  }) async {
    previews.add((employeeId: employeeId, payPeriodId: payPeriodId));
    final error = previewError;
    if (error != null) throw error;
    return previewResult;
  }

  @override
  Future<AuditHistoryByIdResponse<AttendancePayRuleHistoryByIdData>>
  fetchHistoryById(String pk) async => throw apiError('history not faked');
}
