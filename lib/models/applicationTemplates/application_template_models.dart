import 'package:material_ui/material_ui.dart';

import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';

int _asInt(dynamic v, [int fallback = 0]) =>
    v is int ? v : int.tryParse(v?.toString() ?? '') ?? fallback;

int? _asNullableInt(dynamic v) =>
    v is int ? v : int.tryParse(v?.toString() ?? '');

double _asDouble(dynamic v, [double fallback = 0]) =>
    v is num ? v.toDouble() : double.tryParse(v?.toString() ?? '') ?? fallback;

bool _asBool(dynamic v, [bool fallback = false]) => v is bool ? v : fallback;

List<Map<String, dynamic>> _asMapList(dynamic v) => v is List
    ? [
        for (final entry in v)
          if (entry is Map) entry.cast<String, dynamic>(),
      ]
    : const [];

List<String> _asStringList(dynamic v) =>
    v is List ? [for (final e in v) e.toString()] : const [];

// ── Module configuration ────────────────────────────────────────────────────

/// One on/off rule on a module's General tab.
class ModuleSettingToggle {
  final String key;
  final String label;
  final String help;
  final IconData icon;

  /// Shown while the switch is on, for the toggles whose effect reaches past a
  /// document.
  final String? warning;

  const ModuleSettingToggle({
    required this.key,
    required this.label,
    required this.help,
    required this.icon,
    this.warning,
  });
}

/// Everything a settings screen needs to know about which module it is.
///
/// Loan, Salary Advance and Early Payout settings are the same screen bound to
/// a different module string, so the differences live here as data rather than
/// as three copies of the screen.
class ApplicationTemplateModuleConfig {
  /// The backend's `module` value.
  final String module;
  final String permissionFeature;
  final String title;

  /// "Loan", "Salary Advance" or "Early Payout".
  final String noun;
  final String settingsBaseUrl;
  final IconData icon;

  /// The history block that belongs to this module, if any. The other
  /// module's is refused on save, so the picker must not offer it.
  final String? historyBlock;

  /// Only an early payout carries the payroll slip.
  final bool supportsPayrollBreakdown;
  final List<ModuleSettingToggle> extraToggles;

  const ApplicationTemplateModuleConfig({
    required this.module,
    required this.permissionFeature,
    required this.title,
    required this.noun,
    required this.settingsBaseUrl,
    required this.icon,
    this.historyBlock,
    this.supportsPayrollBreakdown = false,
    this.extraToggles = const [],
  });

  String get nounLower => noun.toLowerCase();

  /// Switches on the General tab: the shared one first, then the module's own.
  List<ModuleSettingToggle> get toggles => [
    _enforceDefaultTemplate,
    ...extraToggles,
  ];

  static const _historyBlocks = {'loan_history', 'advance_history'};

  /// Whether the "Add block" picker may offer [type] on this module.
  bool isBlockAddable(String type) {
    if (_historyBlocks.contains(type)) return type == historyBlock;
    if (type == 'payroll_breakdown') return supportsPayrollBreakdown;
    return true;
  }

  static const _enforceDefaultTemplate = ModuleSettingToggle(
    key: 'enforce_default_template',
    label: 'Enforce the default application template',
    help:
        'On, every download uses the default template. Off, whoever downloads may pick any active template.',
    icon: Icons.note_add_outlined,
  );

  static const advance = ApplicationTemplateModuleConfig(
    module: 'SALARY_ADVANCE',
    permissionFeature: PermissionFeature.salaryAdvanceSettings,
    title: 'Salary Advance Settings',
    noun: 'Salary Advance',
    settingsBaseUrl: ApiEndpoints.advanceSettingsBaseUrl,
    icon: Icons.account_balance_wallet_outlined,
    historyBlock: 'advance_history',
  );

  static const earlyPayout = ApplicationTemplateModuleConfig(
    module: 'PAYROLL_PAYMENT_COLLECTION',
    permissionFeature: PermissionFeature.earlyPayoutSettings,
    title: 'Early Payout Settings',
    noun: 'Early Payout',
    settingsBaseUrl: ApiEndpoints.earlyPayoutSettingsBaseUrl,
    icon: Icons.payments_outlined,
    supportsPayrollBreakdown: true,
  );

  static const loan = ApplicationTemplateModuleConfig(
    module: 'LOAN',
    permissionFeature: PermissionFeature.loanSettings,
    title: 'Loan Settings',
    noun: 'Loan',
    settingsBaseUrl: ApiEndpoints.loanSettingsBaseUrl,
    icon: Icons.handshake_outlined,
    historyBlock: 'loan_history',
    extraToggles: [
      ModuleSettingToggle(
        key: 'enable_interest',
        label: 'Charge interest on loans',
        help:
            'Off, loans are repaid as pure principal and every amount stays exactly as it is today. On, each loan gets an amortization schedule at disbursement and payroll recovers principal and interest separately.',
        icon: Icons.show_chart_rounded,
        warning:
            'This changes payroll arithmetic. Loans disbursed from now on will be recovered from their amortization schedule, and the ledger will book interest as income.',
      ),
    ],
  );
}

// ── Company options ─────────────────────────────────────────────────────────

class ModuleSettingsCompany {
  final int id;
  final String name;

  const ModuleSettingsCompany({required this.id, required this.name});

  factory ModuleSettingsCompany.fromJson(Map<String, dynamic> json) =>
      ModuleSettingsCompany(
        id: _asInt(json['id']),
        name: json['name']?.toString() ?? '',
      );
}

// ── Per-company settings ────────────────────────────────────────────────────

/// A company's settings row, or the defaults the backend answers with while it
/// has never been saved (`id == null`, `configured == false`).
class ModuleSettingsModel {
  final int? id;
  final int companyId;
  final bool configured;

  /// Every boolean the backend sent, by field name.
  final Map<String, bool> flags;
  final DateTime? updatedAt;

  const ModuleSettingsModel({
    required this.id,
    required this.companyId,
    required this.configured,
    required this.flags,
    this.updatedAt,
  });

  bool flag(String key) => flags[key] ?? false;

  factory ModuleSettingsModel.fromJson(Map<String, dynamic> json) {
    return ModuleSettingsModel(
      id: _asNullableInt(json['id']),
      companyId: _asInt(json['company']),
      // A saved row does not carry `configured`; only the defaults payload does.
      configured: json['configured'] is bool
          ? json['configured'] as bool
          : _asNullableInt(json['id']) != null,
      flags: {
        for (final entry in json.entries)
          if (entry.value is bool && entry.key != 'configured')
            entry.key: entry.value as bool,
      },
      updatedAt: DateTime.tryParse(json['updated_at']?.toString() ?? ''),
    );
  }
}

// ── Templates ───────────────────────────────────────────────────────────────

class ApplicationTemplateModel {
  final int id;
  final int companyId;
  final String module;
  final String name;
  final String description;
  final bool isDefault;
  final bool isActive;
  final bool showCompanyLogo;
  final bool showLetterhead;
  final String accentColor;
  final double bodyFontSize;

  /// The stored blocks, each `{type, ...fields}`.
  final List<Map<String, dynamic>> blocks;
  final int blockCount;
  final DateTime? updatedAt;

  const ApplicationTemplateModel({
    required this.id,
    required this.companyId,
    required this.module,
    required this.name,
    required this.description,
    required this.isDefault,
    required this.isActive,
    required this.showCompanyLogo,
    required this.showLetterhead,
    required this.accentColor,
    required this.bodyFontSize,
    required this.blocks,
    required this.blockCount,
    this.updatedAt,
  });

  factory ApplicationTemplateModel.fromJson(Map<String, dynamic> json) {
    final blocks = _asMapList(json['blocks']);
    return ApplicationTemplateModel(
      id: _asInt(json['id']),
      companyId: _asInt(json['company']),
      module: json['module']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      isDefault: _asBool(json['is_default']),
      isActive: _asBool(json['is_active'], true),
      showCompanyLogo: _asBool(json['show_company_logo'], true),
      showLetterhead: _asBool(json['show_letterhead'], true),
      accentColor: json['accent_color']?.toString() ?? kDefaultAccentColor,
      bodyFontSize: _asDouble(json['body_font_size'], kDefaultBodyFontSize),
      blocks: blocks,
      blockCount: _asInt(json['block_count'], blocks.length),
      updatedAt: DateTime.tryParse(json['updated_at']?.toString() ?? ''),
    );
  }
}

const String kDefaultAccentColor = '#4f46e5';
const double kDefaultBodyFontSize = 10;

// ── Editor catalogue ────────────────────────────────────────────────────────

class TemplatePlaceholder {
  final String key;
  final String label;
  final String group;

  /// False for a placeholder that belongs to another module.
  final bool available;

  const TemplatePlaceholder({
    required this.key,
    required this.label,
    required this.group,
    required this.available,
  });

  factory TemplatePlaceholder.fromJson(Map<String, dynamic> json) =>
      TemplatePlaceholder(
        key: json['key']?.toString() ?? '',
        label: json['label']?.toString() ?? '',
        group: json['group']?.toString() ?? '',
        available: _asBool(json['available'], true),
      );
}

class TemplateFieldOption {
  final String key;
  final String label;

  const TemplateFieldOption({required this.key, required this.label});

  factory TemplateFieldOption.fromJson(Map<String, dynamic> json) =>
      TemplateFieldOption(
        key: json['key']?.toString() ?? '',
        label: json['label']?.toString() ?? '',
      );
}

/// What the editor needs from `application-templates/placeholders/`: the
/// insert menu, the block types, and the module's starting block set. It is
/// per module, not per company, so it is fetched once.
class TemplateCatalogue {
  final List<TemplatePlaceholder> placeholders;
  final List<String> blockTypes;
  final Set<String> singletonBlocks;
  final List<TemplateFieldOption> requestFields;
  final List<TemplateFieldOption> salaryFields;
  final List<Map<String, dynamic>> defaultBlocks;

  /// The columns a bank advice's schedule table may show (`schedule_columns`);
  /// empty for an application template.
  final List<TemplateFieldOption> scheduleColumns;

  /// `{block type: {field: default}}` — the bank advice catalogue sends the
  /// schema's defaults so the editor never has to mirror them; empty for an
  /// application template, whose defaults are [kBlockDefaults].
  final Map<String, Map<String, dynamic>> blockSchema;

  const TemplateCatalogue({
    this.placeholders = const [],
    this.blockTypes = const [],
    this.singletonBlocks = const {},
    this.requestFields = const [],
    this.salaryFields = const [],
    this.defaultBlocks = const [],
    this.scheduleColumns = const [],
    this.blockSchema = const {},
  });

  factory TemplateCatalogue.fromJson(Map<String, dynamic> json) {
    List<TemplateFieldOption> options(dynamic v) => [
      for (final entry in _asMapList(v)) TemplateFieldOption.fromJson(entry),
    ];
    final schema = json['block_schema'];
    return TemplateCatalogue(
      placeholders: [
        for (final entry in _asMapList(json['placeholders']))
          TemplatePlaceholder.fromJson(entry),
      ],
      blockTypes: _asStringList(json['block_types']),
      singletonBlocks: _asStringList(json['singleton_blocks']).toSet(),
      requestFields: options(json['request_fields']),
      salaryFields: options(json['salary_fields']),
      defaultBlocks: _asMapList(json['default_blocks']),
      scheduleColumns: options(json['schedule_columns']),
      blockSchema: schema is Map
          ? {
              for (final entry in schema.entries)
                if (entry.value is Map)
                  entry.key.toString(): (entry.value as Map)
                      .cast<String, dynamic>(),
            }
          : const {},
    );
  }
}

// ── Live preview ────────────────────────────────────────────────────────────

/// The resolved document the backend renders for a draft: the same
/// `ApplicationRenderer.resolve()` the PDF is built from, so what the preview
/// draws cannot disagree with the printed page.
class TemplatePreviewModel {
  /// One entry per draft block, in order, with its placeholders substituted.
  final List<Map<String, dynamic>> blocks;
  final List<String> unknownPlaceholders;

  const TemplatePreviewModel({
    required this.blocks,
    this.unknownPlaceholders = const [],
  });

  factory TemplatePreviewModel.fromJson(Map<String, dynamic> json) =>
      TemplatePreviewModel(
        blocks: _asMapList(json['blocks']),
        unknownPlaceholders: _asStringList(json['unknown_placeholders']),
      );
}

/// Parses a `#rrggbb` colour; null when [value] is not one.
Color? parseHexColor(String? value) {
  if (value == null) return null;
  final match = RegExp(r'^#?([0-9a-fA-F]{6})$').firstMatch(value.trim());
  if (match == null) return null;
  return Color(0xFF000000 | int.parse(match.group(1)!, radix: 16));
}

/// `#rrggbb`, lower case, the form the backend validates.
String colorToHex(Color color) =>
    '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
