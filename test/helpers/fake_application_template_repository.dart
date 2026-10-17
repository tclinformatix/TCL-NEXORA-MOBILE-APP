import 'dart:async';

import 'package:nexora/models/applicationTemplates/application_template_models.dart';
import 'package:nexora/repositories/applicationTemplateRepositories/application_template_repository.dart';
import 'package:nexora/utils/api_exception.dart';

/// The placeholder / block catalogue, in the shape `placeholders/` sends.
Map<String, dynamic> catalogueJson({
  List<Map<String, dynamic>>? defaultBlocks,
}) => {
  'placeholders': [
    {
      'key': 'employee_name',
      'label': 'Employee Name',
      'group': 'Employee',
      'available': true,
    },
    {
      'key': 'interest_rate',
      'label': 'Interest Rate',
      'group': 'Request',
      'available': false,
    },
  ],
  'block_types': [
    'advance_history',
    'applicant_signature',
    'body',
    'letterhead',
    'loan_history',
    'note',
    'payroll_breakdown',
    'request_details',
    'signatories',
    'spacer',
    'subject',
  ],
  'singleton_blocks': [
    'applicant_signature',
    'letterhead',
    'payroll_breakdown',
    'signatories',
    'subject',
  ],
  'request_fields': [
    {'key': 'purpose', 'label': 'Purpose'},
    {'key': 'status', 'label': 'Status'},
  ],
  'salary_fields': [
    {'key': 'monthly_gross', 'label': 'Monthly Salary'},
  ],
  'default_blocks':
      defaultBlocks ??
      [
        {
          'type': 'letterhead',
          'show_logo': true,
          'show_address': true,
          'align': 'center',
        },
        {'type': 'subject', 'text': 'Application for {{module_name}}'},
        {'type': 'body', 'text': 'Dear {{employee_name}}'},
        {'type': 'signatories', 'show_pending': true, 'show_comments': true},
      ],
};

TemplateCatalogue testCatalogue({List<Map<String, dynamic>>? defaultBlocks}) =>
    TemplateCatalogue.fromJson(catalogueJson(defaultBlocks: defaultBlocks));

Map<String, dynamic> templateJson({
  int id = 1,
  String name = 'Standard',
  bool isDefault = false,
  bool isActive = true,
  List<Map<String, dynamic>>? blocks,
  String accent = '#4f46e5',
  String module = 'SALARY_ADVANCE',
}) {
  final list =
      blocks ??
      [
        {
          'type': 'letterhead',
          'show_logo': true,
          'show_address': true,
          'align': 'center',
        },
        {'type': 'body', 'text': 'Hello'},
      ];
  return {
    'id': id,
    'company': 7,
    'module': module,
    'name': name,
    'description': 'A template',
    'is_default': isDefault,
    'is_active': isActive,
    'show_company_logo': true,
    'show_letterhead': true,
    'accent_color': accent,
    'body_font_size': '10.0',
    'blocks': list,
    'block_count': list.length,
  };
}

Map<String, dynamic> settingsJson({
  int? id,
  bool configured = true,
  bool enforce = true,
  bool? interest,
}) => {
  'id': id,
  'company': 7,
  'configured': configured,
  'enforce_default_template': enforce,
  'enable_interest': ?interest,
};

/// Records every call and serves canned data. Preview answers echo each block
/// back with a `rendered` marker so order and content can be asserted.
class FakeApplicationTemplateRepository
    implements ApplicationTemplateRepository {
  List<ModuleSettingsCompany> companies = const [
    ModuleSettingsCompany(id: 7, name: 'Acme Ltd'),
    ModuleSettingsCompany(id: 8, name: 'Beta Ltd'),
  ];
  Map<int, Map<String, dynamic>> settingsByCompany = {
    7: settingsJson(id: 3, enforce: true),
    8: settingsJson(id: null, configured: false, enforce: true),
  };
  List<Map<String, dynamic>> templates = [
    templateJson(id: 1, name: 'Standard', isDefault: true),
    templateJson(id: 2, name: 'Short Form', isActive: false),
  ];
  Map<String, dynamic> catalogue = catalogueJson();

  /// Replaces the default preview answer; may throw or wait on a completer.
  Future<TemplatePreviewModel> Function(Map<String, dynamic> payload)?
  previewHandler;

  final List<Map<String, dynamic>> previewPayloads = [];
  final List<Map<String, dynamic>> createdTemplates = [];
  final List<(int, Map<String, dynamic>)> updatedTemplates = [];
  final List<Map<String, dynamic>> createdSettings = [];
  final List<(int, Map<String, dynamic>)> updatedSettings = [];
  final List<String> calls = [];
  ApiException? saveError;
  int catalogueFetches = 0;

  static TemplatePreviewModel echo(Map<String, dynamic> payload) {
    final blocks = (payload['blocks'] as List).cast<Map<String, dynamic>>();
    return TemplatePreviewModel(
      blocks: [
        for (var i = 0; i < blocks.length; i++)
          {
            ...blocks[i],
            'rendered': 'resolved ${blocks[i]['text'] ?? blocks[i]['type']}',
          },
      ],
    );
  }

  @override
  Future<List<ModuleSettingsCompany>> fetchCompanies(
    ApplicationTemplateModuleConfig module,
  ) async {
    calls.add('companies');
    return companies;
  }

  @override
  Future<ModuleSettingsModel> fetchSettings(
    ApplicationTemplateModuleConfig module, {
    required int companyId,
  }) async {
    calls.add('settings:$companyId');
    return ModuleSettingsModel.fromJson(
      settingsByCompany[companyId] ?? settingsJson(id: null, configured: false),
    );
  }

  @override
  Future<ModuleSettingsModel> createSettings(
    ApplicationTemplateModuleConfig module,
    Map<String, dynamic> payload,
  ) async {
    createdSettings.add(payload);
    if (saveError != null) throw saveError!;
    final companyId = payload['company'] as int;
    settingsByCompany[companyId] = settingsJson(
      id: 99,
      enforce: payload['enforce_default_template'] as bool,
    );
    return ModuleSettingsModel.fromJson(settingsByCompany[companyId]!);
  }

  @override
  Future<ModuleSettingsModel> updateSettings(
    ApplicationTemplateModuleConfig module,
    int id,
    Map<String, dynamic> payload,
  ) async {
    updatedSettings.add((id, payload));
    if (saveError != null) throw saveError!;
    final companyId = payload['company'] as int;
    settingsByCompany[companyId] = settingsJson(
      id: id,
      enforce: payload['enforce_default_template'] as bool,
      interest: payload['enable_interest'] as bool?,
    );
    return ModuleSettingsModel.fromJson(settingsByCompany[companyId]!);
  }

  @override
  Future<String?> resetSettings(
    ApplicationTemplateModuleConfig module,
    int id,
  ) async {
    calls.add('reset:$id');
    settingsByCompany[7] = settingsJson(id: null, configured: false);
    return 'reset';
  }

  @override
  Future<List<ApplicationTemplateModel>> fetchTemplates(
    ApplicationTemplateModuleConfig module, {
    required int companyId,
  }) async {
    calls.add('templates:$companyId');
    return [
      for (final json in templates)
        if (companyId == 7) ApplicationTemplateModel.fromJson(json),
    ];
  }

  @override
  Future<TemplateCatalogue> fetchCatalogue(
    ApplicationTemplateModuleConfig module,
  ) async {
    catalogueFetches++;
    return TemplateCatalogue.fromJson(catalogue);
  }

  @override
  Future<ApplicationTemplateModel> createTemplate(
    Map<String, dynamic> payload,
  ) async {
    createdTemplates.add(payload);
    if (saveError != null) throw saveError!;
    return ApplicationTemplateModel.fromJson(
      templateJson(id: 50, name: payload['name'] as String),
    );
  }

  @override
  Future<ApplicationTemplateModel> updateTemplate(
    int id,
    Map<String, dynamic> payload,
  ) async {
    updatedTemplates.add((id, payload));
    if (saveError != null) throw saveError!;
    return ApplicationTemplateModel.fromJson(
      templateJson(id: id, name: payload['name'] as String),
    );
  }

  @override
  Future<String?> deleteTemplate(int id) async {
    calls.add('delete:$id');
    templates.removeWhere((t) => t['id'] == id);
    return 'deleted';
  }

  @override
  Future<ApplicationTemplateModel> setDefault(int id) async {
    calls.add('default:$id');
    templates = [
      for (final t in templates) {...t, 'is_default': t['id'] == id},
    ];
    return ApplicationTemplateModel.fromJson(
      templates.firstWhere((t) => t['id'] == id),
    );
  }

  @override
  Future<ApplicationTemplateModel> duplicate(int id) async {
    calls.add('duplicate:$id');
    final copy = {
      ...templates.firstWhere((t) => t['id'] == id),
      'id': 77,
      'name': 'copy',
      'is_default': false,
    };
    templates = [...templates, copy];
    return ApplicationTemplateModel.fromJson(copy);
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
