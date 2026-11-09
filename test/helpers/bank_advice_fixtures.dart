import 'package:nexora/models/applicationTemplates/application_template_models.dart';
import 'package:nexora/models/payroll/bank_advice_models.dart';
import 'package:nexora/models/permission_models.dart';
import 'package:nexora/repositories/payrollRepositories/bank_advice_repository.dart';
import 'package:nexora/utils/api_exception.dart';

import 'my_advance_fixtures.dart' show FakePermissionsProvider;

// ── JSON ────────────────────────────────────────────────────────────────────

/// One row of the register, as `GET payroll/bank-advice/` sends it.
Map<String, dynamic> adviceSummaryJson({
  int id = 1,
  int company = 7,
  String reference = 'ADV/2026/0001',
  String status = 'DRAFT',
  String statusDisplay = '',
  String total = '120000.00',
  int employees = 3,
  List<String> locations = const ['Head Office'],
  String bank = 'City Bank',
  String branch = 'Gulshan',
  String advice = '2026-11-05',
}) => {
  'id': id,
  'company': company,
  'company_name': 'Acme Ltd',
  'payroll_run': 40,
  'run_name': 'October Run',
  'pay_period_name': 'Oct 2026',
  'reference_no': reference,
  'advice_date': advice,
  'bank_name': bank,
  'branch_name': branch,
  'purpose': 'Salary',
  'total_amount': total,
  'status': status,
  'status_display': statusDisplay.isEmpty
      ? BankAdviceStatus.labelOf(status)
      : statusDisplay,
  'employee_count': employees,
  'location_names': locations,
  'created_at': '2026-11-05T10:00:00Z',
};

Map<String, dynamic> adviceLineJson({
  int id = 1,
  int serial = 1,
  String code = 'E001',
  String name = 'Ada Lovelace',
  String account = '1234567890',
  String amount = '40000.00',
  String designation = 'Engineer',
  String project = 'PRJ-1',
}) => {
  'id': id,
  'employee': code,
  'serial': serial,
  'employee_name': name,
  'employee_code': code,
  'designation': designation,
  'account_number': account,
  'project_code': project,
  'amount': amount,
  'purpose': '',
  'remarks': '',
};

/// One letter with its schedule, as `GET payroll/bank-advice/<id>/` sends it.
Map<String, dynamic> adviceJson({
  int id = 1,
  String reference = 'ADV/2026/0001',
  String status = 'DRAFT',
  List<Map<String, dynamic>>? lines,
  String? templateName = 'Standard',
  String disbursementBatch = '',
}) {
  final rows =
      lines ??
      [
        adviceLineJson(),
        adviceLineJson(
          id: 2,
          serial: 2,
          code: 'E002',
          name: 'Alan Turing',
          account: '',
          amount: '80000.00',
        ),
      ];
  return {
    ...adviceSummaryJson(
      id: id,
      reference: reference,
      status: status,
      employees: rows.length,
    ),
    'template': templateName == null ? null : 3,
    'template_name': templateName,
    'bank_short': 'CB',
    'branch_city': 'Dhaka',
    'recipient_designation': 'The Manager',
    'company_account_no': '0011-223344',
    'erp_bank_account_id': '9',
    'signatory_name': 'Grace Hopper',
    'signatory_designation': 'Managing Director',
    'locations': [1],
    'amount_in_words': 'One lakh twenty thousand taka only',
    'notes': '',
    'disbursement_batch_seq': disbursementBatch,
    'issued_at': status == 'DRAFT' ? null : '2026-11-06T09:00:00Z',
    'lines': rows,
  };
}

Map<String, dynamic> bankTemplateJson({
  int id = 1,
  String name = 'Standard',
  bool isDefault = false,
  bool isActive = true,
  List<Map<String, dynamic>>? blocks,
  String accent = '#1f4e79',
  String numberFormat = 'SOUTH_ASIAN',
  bool letterhead = false,
}) {
  final list =
      blocks ??
      [
        {'type': 'ref_date'},
        {'type': 'subject', 'text': 'Salary for {{month_name}}'},
        {'type': 'body', 'text': 'Please credit the accounts.'},
        {'type': 'schedule_table'},
        {'type': 'signatory_block'},
      ];
  return {
    'id': id,
    'company': 7,
    'company_name': 'Acme Ltd',
    'name': name,
    'description': 'A letter layout',
    'is_default': isDefault,
    'is_active': isActive,
    'show_letterhead': letterhead,
    'accent_color': accent,
    'body_font_size': '10.0',
    'number_format': numberFormat,
    'blocks': list,
    'block_count': list.length,
    'created_at': '2026-11-01T00:00:00Z',
    'updated_at': '2026-11-02T00:00:00Z',
  };
}

/// The catalogue, in the shape `bank-advice-templates/placeholders/` sends.
Map<String, dynamic> bankCatalogueJson() => {
  'placeholders': [
    {'key': 'company_name', 'label': 'Company Name', 'group': 'Company'},
    {'key': 'month_name', 'label': 'Month Name', 'group': 'Period'},
  ],
  'block_types': [
    'amount_in_words',
    'body',
    'enclosure',
    'note',
    'recipient',
    'ref_date',
    'salutation',
    'schedule_table',
    'signatory_block',
    'spacer',
    'subject',
    'totals',
  ],
  'singleton_blocks': [
    'amount_in_words',
    'ref_date',
    'salutation',
    'schedule_table',
    'signatory_block',
    'subject',
    'totals',
  ],
  'block_schema': {
    'ref_date': {
      'show_ref': true,
      'ref_label': 'Ref',
      'show_date': true,
      'date_label': 'Date',
    },
    'subject': {'text': '', 'underline': true},
    'body': {'text': ''},
    'note': {'text': ''},
    'spacer': {'height': 12},
    'totals': {'label': 'Total', 'show_employee_count': true},
    'schedule_table': {
      'columns': ['serial', 'employee_name', 'amount'],
      'heading': 'Schedule of Salary Disbursement',
      'group_by_location': false,
      'show_totals': true,
    },
    'signatory_block': {
      'closing': 'Thanking you,',
      'company_line': 'Yours faithfully,',
      'name': '{{md_name}}',
      'designation': '{{md_designation}}',
      'show_rule': true,
    },
  },
  'schedule_columns': [
    {'key': 'serial', 'label': 'S/L'},
    {'key': 'employee_code', 'label': 'Employee ID'},
    {'key': 'employee_name', 'label': 'Name of the Employee'},
    {'key': 'amount', 'label': 'Amount (Tk.)'},
  ],
  'default_blocks': [
    {'type': 'ref_date'},
    {'type': 'subject', 'text': 'Disbursement of Salary'},
    {'type': 'body', 'text': 'Please credit the accounts.'},
    {'type': 'schedule_table'},
    {'type': 'signatory_block'},
  ],
};

TemplateCatalogue bankTestCatalogue() =>
    TemplateCatalogue.fromJson(bankCatalogueJson());

// ── Fakes ───────────────────────────────────────────────────────────────────

/// Grants every action except the ones on [deniedFeatures] — the stock fake can
/// only deny by action, but the register's Templates icon turns on a *feature*
/// (`payroll-settings`).
class FeatureGatedPermissions extends FakePermissionsProvider {
  final Set<String> deniedFeatures;

  FeatureGatedPermissions({this.deniedFeatures = const {}, super.denied});

  @override
  Future<List<PermissionResult>> bulkCheckPermissions({
    required List<PermissionCheckRequest> requests,
    required String userId,
    String? companyId,
    bool forceRefresh = false,
  }) async {
    final results = await super.bulkCheckPermissions(
      requests: requests,
      userId: userId,
      companyId: companyId,
      forceRefresh: forceRefresh,
    );
    return [
      for (final result in results)
        PermissionResult(
          feature: result.feature,
          action: result.action,
          allowed: result.allowed && !deniedFeatures.contains(result.feature),
          details: result.details,
        ),
    ];
  }
}

/// A call to `fetchAdvices`, as the screen made it.
typedef AdviceQuery = ({
  int? companyId,
  String? status,
  String? fromDate,
  String? toDate,
  String? search,
});

/// Records every call and serves canned data.
class FakeBankAdviceRepository implements BankAdviceRepository {
  List<ModuleSettingsCompany> companies = const [
    ModuleSettingsCompany(id: 7, name: 'Acme Ltd'),
    ModuleSettingsCompany(id: 8, name: 'Beta Ltd'),
  ];

  /// When set, `fetchCompanies` throws it (a 403 for a `bank-advice`-only user).
  ApiException? companiesError;

  /// The register, before the server-side filters the fake applies.
  List<Map<String, dynamic>> advices = [
    adviceSummaryJson(id: 1, status: 'DRAFT'),
    adviceSummaryJson(id: 2, reference: 'ADV/2026/0002', status: 'ISSUED'),
  ];
  Map<int, Map<String, dynamic>> details = {};
  List<Map<String, dynamic>> templates = [
    bankTemplateJson(id: 1, name: 'Standard', isDefault: true),
    bankTemplateJson(id: 2, name: 'Short Form', isActive: false),
  ];
  Map<String, dynamic> catalogue = bankCatalogueJson();

  /// Replaces the register answer; may throw or wait on a completer.
  Future<List<BankAdviceSummary>> Function(AdviceQuery query)? advicesHandler;

  /// Replaces the preview answer; may throw or wait on a completer.
  Future<TemplatePreviewModel> Function(Map<String, dynamic> payload)?
  previewHandler;

  final List<AdviceQuery> adviceQueries = [];
  final List<Map<String, dynamic>> previewPayloads = [];
  final List<Map<String, dynamic>> createdTemplates = [];
  final List<(int, Map<String, dynamic>)> updatedTemplates = [];
  final List<String> calls = [];
  ApiException? actionError;
  ApiException? saveError;
  List<String> issueWarnings = const [];
  int catalogueFetches = 0;

  /// The echo of a draft: every block, resolved the way the server would for
  /// the text blocks, with a small sample schedule for the table.
  static TemplatePreviewModel echo(Map<String, dynamic> payload) {
    final blocks = (payload['blocks'] as List).cast<Map<String, dynamic>>();
    return TemplatePreviewModel(
      blocks: [
        for (final block in blocks)
          switch (block['type']) {
            'schedule_table' => {
              ...block,
              'columns': ['serial', 'employee_name', 'amount'],
              'headings': ['S/L', 'Name of the Employee', 'Amount (Tk.)'],
              'weights': [22, 140, 70],
              'heading': block['heading'],
              'rows': [
                ['1', 'Ada Lovelace', '40,000.00'],
                ['2', 'Alan Turing', '80,000.00'],
              ],
              'total_display': '1,20,000.00',
              'total_column': 'Amount (Tk.)',
            },
            'ref_date' => {
              ...block,
              'reference': 'ADV/2026/0001',
              'date': '05 Nov 2026',
            },
            'signatory_block' => {
              ...block,
              'closing_rendered': 'Thanking you,',
              'company_rendered': 'Yours faithfully,',
              'name_rendered': 'Grace Hopper',
              'designation_rendered': 'Managing Director',
            },
            _ => {
              ...block,
              'rendered': 'resolved ${block['text'] ?? block['type']}',
            },
          },
      ],
    );
  }

  @override
  Future<List<ModuleSettingsCompany>> fetchCompanies() async {
    calls.add('companies');
    final error = companiesError;
    if (error != null) throw error;
    return companies;
  }

  @override
  Future<List<BankAdviceSummary>> fetchAdvices({
    int? companyId,
    int? payrollRunId,
    String? status,
    String? fromDate,
    String? toDate,
    String? search,
  }) async {
    final query = (
      companyId: companyId,
      status: (status ?? '').isEmpty ? null : status,
      fromDate: (fromDate ?? '').isEmpty ? null : fromDate,
      toDate: (toDate ?? '').isEmpty ? null : toDate,
      search: (search ?? '').isEmpty ? null : search,
    );
    adviceQueries.add(query);
    final handler = advicesHandler;
    if (handler != null) return handler(query);
    return [
      for (final json in advices)
        if ((companyId == null || json['company'] == companyId) &&
            (query.status == null || json['status'] == query.status) &&
            (query.search == null ||
                (json['reference_no'] as String).contains(query.search!)))
          BankAdviceSummary.fromJson(json),
    ];
  }

  @override
  Future<BankAdviceModel> fetchAdvice(int id) async {
    calls.add('advice:$id');
    return BankAdviceModel.fromJson(details[id] ?? adviceJson(id: id));
  }

  @override
  Future<BankAdviceActionResult> issue(int id) async {
    calls.add('issue:$id');
    if (actionError != null) throw actionError!;
    details[id] = adviceJson(id: id, status: 'ISSUED');
    return BankAdviceActionResult(
      advice: BankAdviceModel.fromJson(details[id]!),
      warnings: issueWarnings,
    );
  }

  @override
  Future<BankAdviceModel> cancel(int id) async {
    calls.add('cancel:$id');
    if (actionError != null) throw actionError!;
    details[id] = adviceJson(id: id, status: 'CANCELLED');
    return BankAdviceModel.fromJson(details[id]!);
  }

  @override
  Future<String?> deleteAdvice(int id) async {
    calls.add('delete-advice:$id');
    if (actionError != null) throw actionError!;
    return 'Bank advice deleted.';
  }

  @override
  Future<void> openLetter(int id, {required String fileName}) async {
    calls.add('letter:$id');
  }

  @override
  Future<List<BankAdviceTemplateModel>> fetchTemplates({
    required int companyId,
  }) async {
    calls.add('templates:$companyId');
    return [
      for (final json in templates)
        if (companyId == 7) BankAdviceTemplateModel.fromJson(json),
    ];
  }

  @override
  Future<TemplateCatalogue> fetchCatalogue() async {
    catalogueFetches++;
    return TemplateCatalogue.fromJson(catalogue);
  }

  @override
  Future<BankAdviceTemplateModel> createTemplate(
    Map<String, dynamic> payload,
  ) async {
    createdTemplates.add(payload);
    if (saveError != null) throw saveError!;
    return BankAdviceTemplateModel.fromJson(
      bankTemplateJson(id: 50, name: payload['name'] as String),
    );
  }

  @override
  Future<BankAdviceTemplateModel> updateTemplate(
    int id,
    Map<String, dynamic> payload,
  ) async {
    updatedTemplates.add((id, payload));
    if (saveError != null) throw saveError!;
    return BankAdviceTemplateModel.fromJson(
      bankTemplateJson(id: id, name: payload['name'] as String),
    );
  }

  @override
  Future<String?> deleteTemplate(int id) async {
    calls.add('delete:$id');
    if (actionError != null) throw actionError!;
    templates.removeWhere((t) => t['id'] == id);
    return 'deleted';
  }

  @override
  Future<BankAdviceTemplateModel> setDefault(int id) async {
    calls.add('default:$id');
    templates = [
      for (final t in templates) {...t, 'is_default': t['id'] == id},
    ];
    return BankAdviceTemplateModel.fromJson(
      templates.firstWhere((t) => t['id'] == id),
    );
  }

  @override
  Future<BankAdviceTemplateModel> duplicate(int id) async {
    calls.add('duplicate:$id');
    final copy = {
      ...templates.firstWhere((t) => t['id'] == id),
      'id': 77,
      'name': 'copy',
      'is_default': false,
    };
    templates = [...templates, copy];
    return BankAdviceTemplateModel.fromJson(copy);
  }

  @override
  Future<TemplatePreviewModel> previewDraft(
    Map<String, dynamic> payload,
  ) async {
    previewPayloads.add(payload);
    final handler = previewHandler;
    return handler != null ? handler(payload) : echo(payload);
  }

  @override
  Future<void> openSamplePdf(int id, {required String fileName}) async {
    calls.add('pdf:$id');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
