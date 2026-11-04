import '../utils_paginated_list_model.dart';

int _asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

int? _asNullableInt(dynamic v) {
  if (v == null) return null;
  if (v is int) return v;
  return int.tryParse(v.toString());
}

String _asString(dynamic v) => v?.toString() ?? '';

DateTime? _asDateTime(dynamic v) => DateTime.tryParse(v?.toString() ?? '');

// ── Utils ───────────────────────────────────────────────────────────────────

/// One entry of a fixed choice list: the stored `value` and its display
/// `label` (an ID format template and "Company + Location + Number").
class EmployeeIdChoice {
  final String value;
  final String label;

  const EmployeeIdChoice(this.value, this.label);
}

/// A company the user may scope the list to (`companies` in the static utils).
class EmployeeIdCompany {
  final int id;
  final String name;
  final String shortName;

  const EmployeeIdCompany({
    required this.id,
    required this.name,
    this.shortName = '',
  });

  factory EmployeeIdCompany.fromJson(Map<String, dynamic> json) {
    return EmployeeIdCompany(
      id: _asInt(json['id']),
      name: _asString(json['name']),
      shortName: _asString(json['short_name']),
    );
  }
}

/// `?static=true`: the companies the user can see and the three choice lists
/// the form offers. The choices arrive as maps (`{value: "Label"}`); a
/// `[{value, label}]` list is read too.
class EmployeeIdSettingsUtilsResponse {
  final List<EmployeeIdCompany> companies;
  final List<EmployeeIdChoice> idFormats;
  final List<EmployeeIdChoice> paddingTypes;
  final List<EmployeeIdChoice> caseFormats;

  const EmployeeIdSettingsUtilsResponse({
    this.companies = const [],
    this.idFormats = const [],
    this.paddingTypes = const [],
    this.caseFormats = const [],
  });

  factory EmployeeIdSettingsUtilsResponse.fromJson(Map<String, dynamic> json) {
    final companiesRaw = json['companies'];
    return EmployeeIdSettingsUtilsResponse(
      companies: companiesRaw is List
          ? List.unmodifiable(
              companiesRaw
                  .whereType<Map<String, dynamic>>()
                  .map(EmployeeIdCompany.fromJson)
                  .where((c) => c.id != 0),
            )
          : const [],
      idFormats: _parseChoices(json['id_format']),
      paddingTypes: _parseChoices(json['padding_type']),
      caseFormats: _parseChoices(json['case_format']),
    );
  }
}

List<EmployeeIdChoice> _parseChoices(dynamic raw) {
  final choices = <EmployeeIdChoice>[];
  if (raw is Map) {
    raw.forEach((key, label) {
      final value = key.toString();
      choices.add(EmployeeIdChoice(value, label?.toString() ?? value));
    });
  } else if (raw is List) {
    for (final item in raw) {
      if (item is Map) {
        final value = item['value']?.toString() ?? '';
        if (value.isEmpty) continue;
        choices.add(
          EmployeeIdChoice(value, item['label']?.toString() ?? value),
        );
      }
    }
  }
  return List.unmodifiable(choices);
}

/// A location of the company, from the `location=true` utils list.
class EmployeeIdLocationOption {
  final int id;
  final String name;
  final String code;

  const EmployeeIdLocationOption({
    required this.id,
    required this.name,
    this.code = '',
  });

  factory EmployeeIdLocationOption.fromJson(Map<String, dynamic> json) {
    return EmployeeIdLocationOption(
      id: _asInt(json['id']),
      name: _asString(json['name']),
      code: _asString(json['location_code']),
    );
  }

  /// "Head Office [TCL-HQ-001]", as the web's picker shows it.
  String get label {
    final title = name.isEmpty ? 'Location #$id' : name;
    return code.isEmpty ? title : '$title [$code]';
  }
}

/// A department of the company, from the `department=true` utils list. A name
/// is not an identifier on its own (one company can hold "Store" nine times,
/// once per location), so the location rides along.
class EmployeeIdDepartmentOption {
  final int id;
  final String name;
  final String code;
  final String locationName;

  const EmployeeIdDepartmentOption({
    required this.id,
    required this.name,
    this.code = '',
    this.locationName = '',
  });

  factory EmployeeIdDepartmentOption.fromJson(Map<String, dynamic> json) {
    return EmployeeIdDepartmentOption(
      id: _asInt(json['id']),
      name: _asString(json['name']),
      code: _asString(json['department_code']),
      locationName: _asString(json['location__name']),
    );
  }

  /// "Store [DEP-0012] · Ashulia Plant".
  String get label {
    final title = name.isEmpty ? 'Department #$id' : name;
    final withCode = code.isEmpty ? title : '$title [$code]';
    return locationName.isEmpty ? withCode : '$withCode · $locationName';
  }
}

/// The location and department pickers of one company. A list is `null` when
/// the call did not ask for it.
class EmployeeIdScopeOptions {
  final UtilsPaginatedList<EmployeeIdLocationOption>? locations;
  final UtilsPaginatedList<EmployeeIdDepartmentOption>? departments;

  const EmployeeIdScopeOptions({this.locations, this.departments});

  factory EmployeeIdScopeOptions.fromJson(Map<String, dynamic> json) {
    return EmployeeIdScopeOptions(
      locations: json.containsKey('locations')
          ? UtilsPaginatedList<EmployeeIdLocationOption>.fromJson(
              json['locations'],
              EmployeeIdLocationOption.fromJson,
            )
          : null,
      departments: json.containsKey('departments')
          ? UtilsPaginatedList<EmployeeIdDepartmentOption>.fromJson(
              json['departments'],
              EmployeeIdDepartmentOption.fromJson,
            )
          : null,
    );
  }
}

// ── Settings (list row) ─────────────────────────────────────────────────────

/// A company's ID settings as `fetch-all/` sends them.
class EmployeeIdSettingsListItem {
  final int id;
  final int companyId;
  final String companyName;

  /// The prefix as the settings apply it (already cased; empty while the
  /// company prefix is switched off).
  final String companyPrefix;
  final bool useCompanyPrefix;
  final bool useLocationPrefix;
  final bool useDepartmentPrefix;

  /// The template ("{company_prefix}{location_prefix}{id_number}") and its
  /// display name ("Company + Location + Number").
  final String idFormat;
  final String idFormatDisplay;
  final int idLength;
  final String paddingType;
  final String paddingTypeDisplay;
  final int startingNumber;
  final String separator;
  final String caseFormat;
  final String caseFormatDisplay;
  final bool analyzeExistingIds;
  final bool allowDuplicates;
  final bool isActive;

  /// What the next ID would look like for the company's first location and
  /// department; empty when the server could not work it out.
  final String samplePreview;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const EmployeeIdSettingsListItem({
    required this.id,
    required this.companyId,
    this.companyName = '',
    this.companyPrefix = '',
    this.useCompanyPrefix = true,
    this.useLocationPrefix = true,
    this.useDepartmentPrefix = false,
    this.idFormat = '',
    this.idFormatDisplay = '',
    this.idLength = 4,
    this.paddingType = '0',
    this.paddingTypeDisplay = '',
    this.startingNumber = 1,
    this.separator = '',
    this.caseFormat = 'upper',
    this.caseFormatDisplay = '',
    this.analyzeExistingIds = true,
    this.allowDuplicates = false,
    this.isActive = true,
    this.samplePreview = '',
    this.createdAt,
    this.updatedAt,
  });

  String get statusLabel => isActive ? 'Active' : 'Inactive';

  /// The case style as people read it ("UPPERCASE"); the stored code when the
  /// server sent no display text.
  String get caseLabel =>
      caseFormatDisplay.isNotEmpty ? caseFormatDisplay : caseFormat;

  String get formatLabel =>
      idFormatDisplay.isNotEmpty ? idFormatDisplay : idFormat;

  /// The server's wording ("Zero Padding (001, 002, 003)").
  String get paddingLabel {
    if (paddingTypeDisplay.isNotEmpty) return paddingTypeDisplay;
    return paddingShortLabel;
  }

  /// Just "Zero Padding" / "No Padding", for tight spaces.
  String get paddingShortLabel =>
      paddingType == '0' ? 'Zero Padding' : 'No Padding';

  /// The prefixes the ID carries, in the order they appear in it.
  List<String> get enabledPrefixes => [
    if (useCompanyPrefix) 'Company',
    if (useLocationPrefix) 'Location',
    if (useDepartmentPrefix) 'Department',
  ];

  factory EmployeeIdSettingsListItem.fromJson(Map<String, dynamic> json) {
    return EmployeeIdSettingsListItem(
      id: _asInt(json['id']),
      companyId: _asInt(json['company']),
      companyName: _asString(json['company_name']),
      companyPrefix: _asString(json['company_prefix']),
      useCompanyPrefix: json['use_company_prefix'] != false,
      useLocationPrefix: json['use_location_prefix'] != false,
      useDepartmentPrefix: json['use_department_prefix'] == true,
      idFormat: _asString(json['id_format']),
      idFormatDisplay: _asString(json['id_format_display']),
      idLength: _asInt(json['id_length'], 4),
      paddingType: _asString(json['padding_type']).isEmpty
          ? '0'
          : _asString(json['padding_type']),
      paddingTypeDisplay: _asString(json['padding_type_display']),
      startingNumber: _asInt(json['starting_number'], 1),
      separator: _asString(json['separator']),
      caseFormat: _asString(json['case_format']).isEmpty
          ? 'upper'
          : _asString(json['case_format']),
      caseFormatDisplay: _asString(json['case_format_display']),
      analyzeExistingIds: json['analyze_existing_ids'] != false,
      allowDuplicates: json['allow_duplicates'] == true,
      isActive: json['is_active'] != false,
      samplePreview: _asString(json['sample_preview']),
      createdAt: _asDateTime(json['created_at']),
      updatedAt: _asDateTime(json['updated_at']),
    );
  }
}

class EmployeeIdSettingsListResponseModel {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final List<EmployeeIdSettingsListItem> results;

  const EmployeeIdSettingsListResponseModel({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.results,
  });

  factory EmployeeIdSettingsListResponseModel.fromJson(
    Map<String, dynamic> json,
  ) {
    final resultsRaw = json['results'] as List<dynamic>? ?? const [];
    return EmployeeIdSettingsListResponseModel(
      count: _asInt(json['count']),
      totalPages: _asInt(json['total_pages'], 1),
      currentPage: _asInt(json['current_page'], 1),
      pageSize: _asInt(json['page_size'], 20),
      results: resultsRaw
          .whereType<Map<String, dynamic>>()
          .map(EmployeeIdSettingsListItem.fromJson)
          .toList(growable: false),
    );
  }
}

// ── Settings (details) ──────────────────────────────────────────────────────

/// One row of the details' "branch combinations" sample: what the next ID is
/// for one of the company's first five locations.
class EmployeeIdCombinationPreview {
  final int locationId;
  final String locationName;
  final String locationPrefix;
  final String previewId;
  final int? nextNumber;

  const EmployeeIdCombinationPreview({
    required this.locationId,
    required this.locationName,
    this.locationPrefix = '',
    this.previewId = '',
    this.nextNumber,
  });

  factory EmployeeIdCombinationPreview.fromJson(Map<String, dynamic> json) {
    return EmployeeIdCombinationPreview(
      locationId: _asInt(json['location_id']),
      locationName: _asString(json['location_name']),
      locationPrefix: _asString(json['location_prefix']),
      previewId: _asString(json['preview_id']),
      nextNumber: _asNullableInt(json['next_number']),
    );
  }
}

/// The settings as `{pk}/details/` sends them: the list row plus how many
/// locations and departments the company has and a sample per location.
class EmployeeIdSettingsDetailModel extends EmployeeIdSettingsListItem {
  final int locationsCount;
  final int departmentsCount;
  final List<EmployeeIdCombinationPreview> combinationsPreview;

  const EmployeeIdSettingsDetailModel({
    required super.id,
    required super.companyId,
    super.companyName,
    super.companyPrefix,
    super.useCompanyPrefix,
    super.useLocationPrefix,
    super.useDepartmentPrefix,
    super.idFormat,
    super.idFormatDisplay,
    super.idLength,
    super.paddingType,
    super.paddingTypeDisplay,
    super.startingNumber,
    super.separator,
    super.caseFormat,
    super.caseFormatDisplay,
    super.analyzeExistingIds,
    super.allowDuplicates,
    super.isActive,
    super.samplePreview,
    super.createdAt,
    super.updatedAt,
    this.locationsCount = 0,
    this.departmentsCount = 0,
    this.combinationsPreview = const [],
  });

  factory EmployeeIdSettingsDetailModel.fromJson(Map<String, dynamic> json) {
    final base = EmployeeIdSettingsListItem.fromJson(json);
    final combos = json['combinations_preview'];
    return EmployeeIdSettingsDetailModel(
      id: base.id,
      companyId: base.companyId,
      companyName: base.companyName,
      companyPrefix: base.companyPrefix,
      useCompanyPrefix: base.useCompanyPrefix,
      useLocationPrefix: base.useLocationPrefix,
      useDepartmentPrefix: base.useDepartmentPrefix,
      idFormat: base.idFormat,
      idFormatDisplay: base.idFormatDisplay,
      idLength: base.idLength,
      paddingType: base.paddingType,
      paddingTypeDisplay: base.paddingTypeDisplay,
      startingNumber: base.startingNumber,
      separator: base.separator,
      caseFormat: base.caseFormat,
      caseFormatDisplay: base.caseFormatDisplay,
      analyzeExistingIds: base.analyzeExistingIds,
      allowDuplicates: base.allowDuplicates,
      isActive: base.isActive,
      samplePreview: base.samplePreview,
      createdAt: base.createdAt,
      updatedAt: base.updatedAt,
      locationsCount: _asInt(json['locations_count']),
      departmentsCount: _asInt(json['departments_count']),
      combinationsPreview: combos is List
          ? List.unmodifiable(
              combos.whereType<Map<String, dynamic>>().map(
                EmployeeIdCombinationPreview.fromJson,
              ),
            )
          : const [],
    );
  }
}

// ── Form payload ────────────────────────────────────────────────────────────

/// What the create / edit form hands back. Every field is sent on create and on
/// update, as the web does.
class EmployeeIdSettingsFormData {
  final int companyId;
  final bool useCompanyPrefix;
  final bool useLocationPrefix;
  final bool useDepartmentPrefix;
  final String idFormat;
  final int idLength;
  final String paddingType;
  final int startingNumber;
  final String separator;
  final String caseFormat;
  final bool analyzeExistingIds;
  final bool allowDuplicates;
  final bool isActive;

  const EmployeeIdSettingsFormData({
    required this.companyId,
    required this.useCompanyPrefix,
    required this.useLocationPrefix,
    required this.useDepartmentPrefix,
    required this.idFormat,
    required this.idLength,
    required this.paddingType,
    required this.startingNumber,
    this.separator = '',
    required this.caseFormat,
    this.analyzeExistingIds = true,
    this.allowDuplicates = false,
    this.isActive = true,
  });

  Map<String, dynamic> toJson() => {
    'company': companyId,
    'use_company_prefix': useCompanyPrefix,
    'use_location_prefix': useLocationPrefix,
    'use_department_prefix': useDepartmentPrefix,
    'id_format': idFormat,
    'id_length': idLength,
    'padding_type': paddingType,
    'starting_number': startingNumber,
    'separator': separator,
    'case_format': caseFormat,
    'analyze_existing_ids': analyzeExistingIds,
    'allow_duplicates': allowDuplicates,
    'is_active': isActive,
  };
}

// ── Tool results ────────────────────────────────────────────────────────────

/// `preview/`: what the next ID would be for a location (and department),
/// without taking it.
class EmployeeIdPreviewResult {
  final String previewId;
  final int nextNumber;
  final String company;
  final String location;
  final String? department;

  /// The prefixes as applied (cased; empty when switched off).
  final String companyPrefix;
  final String locationPrefix;
  final String departmentPrefix;

  /// How many existing employee IDs matched this combination's prefix.
  final int matchingCount;
  final int highestNumber;

  const EmployeeIdPreviewResult({
    required this.previewId,
    required this.nextNumber,
    this.company = '',
    this.location = '',
    this.department,
    this.companyPrefix = '',
    this.locationPrefix = '',
    this.departmentPrefix = '',
    this.matchingCount = 0,
    this.highestNumber = 0,
  });

  factory EmployeeIdPreviewResult.fromJson(Map<String, dynamic> json) {
    final prefixes = json['prefixes'] is Map
        ? Map<String, dynamic>.from(json['prefixes'] as Map)
        : const <String, dynamic>{};
    final analysis = json['analysis'] is Map
        ? Map<String, dynamic>.from(json['analysis'] as Map)
        : const <String, dynamic>{};
    return EmployeeIdPreviewResult(
      previewId: _asString(json['preview_id']),
      nextNumber: _asInt(json['next_number'], 1),
      company: _asString(json['company']),
      location: _asString(json['location']),
      department: json['department']?.toString(),
      companyPrefix: _asString(prefixes['company']),
      locationPrefix: _asString(prefixes['location']),
      departmentPrefix: _asString(prefixes['department']),
      matchingCount: _asInt(analysis['matching_count']),
      highestNumber: _asInt(analysis['max_number']),
    );
  }
}

/// `generate-employee-id/`: the next free ID for a location (and department).
/// Generating reserves nothing — the ID is only taken once an employee is
/// saved with it.
class EmployeeIdGenerateResult {
  final String employeeId;
  final String company;
  final String location;
  final String? department;

  const EmployeeIdGenerateResult({
    required this.employeeId,
    this.company = '',
    this.location = '',
    this.department,
  });

  factory EmployeeIdGenerateResult.fromJson(Map<String, dynamic> json) {
    return EmployeeIdGenerateResult(
      employeeId: _asString(json['employee_id']),
      company: _asString(json['company']),
      location: _asString(json['location']),
      department: json['department']?.toString(),
    );
  }
}

/// One location / department combination of the company's ID sequences.
class EmployeeIdCombinationStat {
  final String location;
  final String department;
  final String expectedPrefix;
  final int maxNumber;
  final int matchingCount;
  final int nextNumber;

  const EmployeeIdCombinationStat({
    this.location = '',
    this.department = '',
    this.expectedPrefix = '',
    this.maxNumber = 0,
    this.matchingCount = 0,
    this.nextNumber = 1,
  });

  factory EmployeeIdCombinationStat.fromJson(Map<String, dynamic> json) {
    return EmployeeIdCombinationStat(
      location: _asString(json['location']),
      department: _asString(json['department']),
      expectedPrefix: _asString(json['expected_prefix']),
      maxNumber: _asInt(json['max_number']),
      matchingCount: _asInt(json['matching_count']),
      nextNumber: _asInt(json['next_number'], 1),
    );
  }
}

List<EmployeeIdCombinationStat> _parseStats(dynamic raw) => raw is List
    ? List.unmodifiable(
        raw.whereType<Map<String, dynamic>>().map(
          EmployeeIdCombinationStat.fromJson,
        ),
      )
    : const [];

/// `{pk}/analyze-existing-ids/`: every combination's sequence.
class EmployeeIdAnalysisResult {
  final String companyName;
  final List<EmployeeIdCombinationStat> combinations;

  const EmployeeIdAnalysisResult({
    this.companyName = '',
    this.combinations = const [],
  });

  factory EmployeeIdAnalysisResult.fromJson(Map<String, dynamic> json) {
    return EmployeeIdAnalysisResult(
      companyName: _asString(json['company_name']),
      combinations: _parseStats(json['analysis_results']),
    );
  }

  int get totalMatching =>
      combinations.fold(0, (sum, c) => sum + c.matchingCount);

  int get highestNumber => combinations.fold(
    0,
    (highest, c) => c.maxNumber > highest ? c.maxNumber : highest,
  );
}

/// `analyze-specific-combination/`: one location / department's sequence. The
/// server does not send the next number here; the controller derives it.
class EmployeeIdSpecificAnalysis {
  final String location;
  final String? department;
  final String expectedPrefix;
  final int maxNumber;
  final int matchingCount;

  const EmployeeIdSpecificAnalysis({
    this.location = '',
    this.department,
    this.expectedPrefix = '',
    this.maxNumber = 0,
    this.matchingCount = 0,
  });

  factory EmployeeIdSpecificAnalysis.fromJson(Map<String, dynamic> json) {
    final analysis = json['analysis'] is Map
        ? Map<String, dynamic>.from(json['analysis'] as Map)
        : const <String, dynamic>{};
    return EmployeeIdSpecificAnalysis(
      location: _asString(json['location']),
      department: json['department']?.toString(),
      expectedPrefix: _asString(analysis['expected_prefix']),
      maxNumber: _asInt(analysis['max_number']),
      matchingCount: _asInt(analysis['matching_count']),
    );
  }

  /// The next number the sequence would use, given the settings' starting
  /// number (the server's rule: the higher of highest + 1 and the start).
  int nextNumber(int startingNumber) =>
      maxNumber + 1 > startingNumber ? maxNumber + 1 : startingNumber;
}

/// One location's line of the rules check.
class EmployeeIdValidationRow {
  final String locationName;
  final String previewId;
  final bool valid;
  final String message;

  const EmployeeIdValidationRow({
    this.locationName = '',
    this.previewId = '',
    this.valid = true,
    this.message = '',
  });

  factory EmployeeIdValidationRow.fromJson(Map<String, dynamic> json) {
    return EmployeeIdValidationRow(
      locationName: _asString(json['location_name']),
      previewId: _asString(json['preview_id']),
      valid: json['valid'] != false,
      message: _asString(json['message']),
    );
  }
}

/// `{pk}/validate-settings/`: the settings checked against up to five of the
/// company's locations.
class EmployeeIdValidationResult {
  final String company;
  final List<EmployeeIdValidationRow> rows;

  const EmployeeIdValidationResult({this.company = '', this.rows = const []});

  factory EmployeeIdValidationResult.fromJson(Map<String, dynamic> json) {
    final rows = json['validation_results'];
    return EmployeeIdValidationResult(
      company: _asString(json['company']),
      rows: rows is List
          ? List.unmodifiable(
              rows.whereType<Map<String, dynamic>>().map(
                EmployeeIdValidationRow.fromJson,
              ),
            )
          : const [],
    );
  }

  int get invalidCount => rows.where((r) => !r.valid).length;
}

/// `{pk}/sync-with-existing-data/`: the sequences re-read from the employees.
class EmployeeIdSyncResult {
  final String message;
  final int combinationsAnalyzed;

  const EmployeeIdSyncResult({
    this.message = '',
    this.combinationsAnalyzed = 0,
  });

  factory EmployeeIdSyncResult.fromJson(Map<String, dynamic> json) {
    return EmployeeIdSyncResult(
      message: _asString(json['message']),
      combinationsAnalyzed: _asInt(json['combinations_analyzed']),
    );
  }
}

// ── Audit history module data ───────────────────────────────────────────────

/// What `{pk}/history/` says about the record itself: the model name and id.
class EmployeeIdSettingsHistoryByIdData {
  final String? modelName;
  final String? recordId;

  const EmployeeIdSettingsHistoryByIdData({this.modelName, this.recordId});

  factory EmployeeIdSettingsHistoryByIdData.fromJson(
    Map<String, dynamic> json,
  ) {
    return EmployeeIdSettingsHistoryByIdData(
      modelName: json['model_name']?.toString(),
      recordId: json['record_id']?.toString(),
    );
  }
}
