import 'dart:async';

import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/businessCompany/employee_id_settings_models.dart';
import 'package:nexora/models/utils_paginated_list_model.dart';
import 'package:nexora/repositories/businessCompanyRepositories/employee_id_settings_repository.dart';
import 'package:nexora/utils/api_exception.dart';

ApiException apiError(String message, {int statusCode = 400}) =>
    ApiException(statusCode: statusCode, message: message);

const List<EmployeeIdCompany> defaultIdCompanies = [
  EmployeeIdCompany(id: 1, name: 'Tanvir Constructions', shortName: 'TCL'),
  EmployeeIdCompany(id: 2, name: 'Apex Textiles', shortName: 'APX'),
];

const List<EmployeeIdChoice> defaultIdFormats = [
  EmployeeIdChoice(
    '{company_prefix}{location_prefix}{department_prefix}{id_number}',
    'All Prefixes + Number',
  ),
  EmployeeIdChoice(
    '{company_prefix}{location_prefix}{id_number}',
    'Company + Location + Number',
  ),
  EmployeeIdChoice('{company_prefix}{id_number}', 'Company + Number'),
  EmployeeIdChoice('{id_number}', 'Number Only'),
  EmployeeIdChoice(
    '{company_prefix}-{location_prefix}-{id_number}',
    'Company-Location-Number',
  ),
];

const List<EmployeeIdChoice> defaultPaddingTypes = [
  EmployeeIdChoice('0', 'Zero Padding (001, 002, 003)'),
  EmployeeIdChoice('none', 'No Padding (1, 2, 3)'),
];

const List<EmployeeIdChoice> defaultCaseFormats = [
  EmployeeIdChoice('upper', 'UPPERCASE'),
  EmployeeIdChoice('lower', 'lowercase'),
  EmployeeIdChoice('title', 'Title Case'),
  EmployeeIdChoice('original', 'Original Case'),
];

const String companyLocationFormat =
    '{company_prefix}{location_prefix}{id_number}';

EmployeeIdSettingsListItem settings({
  required int id,
  int companyId = 1,
  String companyName = 'Tanvir Constructions',
  String companyPrefix = 'TCL',
  bool useCompany = true,
  bool useLocation = true,
  bool useDepartment = false,
  String format = companyLocationFormat,
  String formatDisplay = 'Company + Location + Number',
  int length = 4,
  String padding = '0',
  String paddingDisplay = 'Zero Padding (001, 002, 003)',
  int start = 1,
  String separator = '',
  String caseFormat = 'upper',
  String caseDisplay = 'UPPERCASE',
  bool analyze = true,
  bool duplicates = false,
  bool isActive = true,
  String sample = 'TCL1010001',
}) => EmployeeIdSettingsListItem(
  id: id,
  companyId: companyId,
  companyName: companyName,
  companyPrefix: companyPrefix,
  useCompanyPrefix: useCompany,
  useLocationPrefix: useLocation,
  useDepartmentPrefix: useDepartment,
  idFormat: format,
  idFormatDisplay: formatDisplay,
  idLength: length,
  paddingType: padding,
  paddingTypeDisplay: paddingDisplay,
  startingNumber: start,
  separator: separator,
  caseFormat: caseFormat,
  caseFormatDisplay: caseDisplay,
  analyzeExistingIds: analyze,
  allowDuplicates: duplicates,
  isActive: isActive,
  samplePreview: sample,
  createdAt: DateTime(2025, 3, 14, 10, 30),
  updatedAt: DateTime(2025, 4, 2, 9, 5),
);

/// Company 1's settings: company + location prefixes, four zero-padded digits.
EmployeeIdSettingsListItem defaultSettings() => settings(id: 5);

/// Company 2's settings: inactive, a bare lower-case number.
EmployeeIdSettingsListItem apexSettings() => settings(
  id: 6,
  companyId: 2,
  companyName: 'Apex Textiles',
  companyPrefix: '',
  useCompany: false,
  useLocation: false,
  format: '{id_number}',
  formatDisplay: 'Number Only',
  length: 6,
  padding: 'none',
  paddingDisplay: 'No Padding (1, 2, 3)',
  start: 100,
  caseFormat: 'lower',
  caseDisplay: 'lowercase',
  isActive: false,
  sample: '100',
);

EmployeeIdSettingsDetailModel settingsDetails({
  int id = 5,
  int companyId = 1,
  String companyName = 'Tanvir Constructions',
  String companyPrefix = 'TCL',
  bool useCompany = true,
  bool useLocation = true,
  bool useDepartment = false,
  String format = companyLocationFormat,
  String formatDisplay = 'Company + Location + Number',
  int length = 4,
  String padding = '0',
  String paddingDisplay = 'Zero Padding (001, 002, 003)',
  int start = 1,
  String separator = '',
  String caseFormat = 'upper',
  String caseDisplay = 'UPPERCASE',
  bool analyze = true,
  bool duplicates = false,
  bool isActive = true,
  String sample = 'TCL1010001',
  int locations = 3,
  int departments = 7,
  List<EmployeeIdCombinationPreview>? combinations,
  DateTime? updatedAt,
}) => EmployeeIdSettingsDetailModel(
  id: id,
  companyId: companyId,
  companyName: companyName,
  companyPrefix: companyPrefix,
  useCompanyPrefix: useCompany,
  useLocationPrefix: useLocation,
  useDepartmentPrefix: useDepartment,
  idFormat: format,
  idFormatDisplay: formatDisplay,
  idLength: length,
  paddingType: padding,
  paddingTypeDisplay: paddingDisplay,
  startingNumber: start,
  separator: separator,
  caseFormat: caseFormat,
  caseFormatDisplay: caseDisplay,
  analyzeExistingIds: analyze,
  allowDuplicates: duplicates,
  isActive: isActive,
  samplePreview: sample,
  createdAt: DateTime(2025, 3, 14, 10, 30),
  updatedAt: updatedAt ?? DateTime(2025, 4, 2, 9, 5),
  locationsCount: locations,
  departmentsCount: departments,
  combinationsPreview:
      combinations ??
      const [
        EmployeeIdCombinationPreview(
          locationId: 3,
          locationName: 'Head Office',
          locationPrefix: '101',
          previewId: 'TCL1010001',
          nextNumber: 1,
        ),
        EmployeeIdCombinationPreview(
          locationId: 2,
          locationName: 'Rampura Site',
          locationPrefix: '102',
          previewId: 'TCL1020014',
          nextNumber: 14,
        ),
      ],
);

const List<EmployeeIdLocationOption> defaultLocationOptions = [
  EmployeeIdLocationOption(id: 3, name: 'Head Office', code: 'TCL-HQ-001'),
  EmployeeIdLocationOption(id: 2, name: 'Rampura Site', code: 'TCL-SITE-002'),
  EmployeeIdLocationOption(id: 1, name: 'Chattogram Branch'),
];

const List<EmployeeIdDepartmentOption> defaultDepartmentOptions = [
  EmployeeIdDepartmentOption(
    id: 11,
    name: 'Engineering',
    code: 'DEP-11',
    locationName: 'Head Office',
  ),
  EmployeeIdDepartmentOption(
    id: 12,
    name: 'Store',
    code: 'DEP-12',
    locationName: 'Rampura Site',
  ),
];

const List<EmployeeIdCombinationStat> defaultStats = [
  EmployeeIdCombinationStat(
    location: 'Head Office',
    department: 'No Department',
    expectedPrefix: 'TCL101',
    maxNumber: 12,
    matchingCount: 12,
    nextNumber: 13,
  ),
  EmployeeIdCombinationStat(
    location: 'Rampura Site',
    department: 'No Department',
    expectedPrefix: 'TCL102',
    maxNumber: 0,
    matchingCount: 0,
    nextNumber: 1,
  ),
];

/// Serves the utils, the list per company, the details, the location and
/// department pickers and every tool; records what it was asked. An id format /
/// status filter and a company-name search are applied to the list so a test can
/// see results narrow.
class FakeEmployeeIdSettingsRepository extends Fake
    implements EmployeeIdSettingsRepository {
  final Map<int, List<EmployeeIdSettingsListItem>> settingsByCompany;
  final Map<int, EmployeeIdSettingsDetailModel> detailsById;
  List<EmployeeIdCompany> companies;
  List<EmployeeIdChoice> idFormats;
  List<EmployeeIdChoice> paddingTypes;
  List<EmployeeIdChoice> caseFormats;
  List<EmployeeIdLocationOption> locations;
  List<EmployeeIdDepartmentOption> departments;

  /// How many picker options one page holds (so a test can force "Load More").
  int optionPageSize;

  FakeEmployeeIdSettingsRepository({
    Map<int, List<EmployeeIdSettingsListItem>>? settingsByCompany,
    Map<int, EmployeeIdSettingsDetailModel>? detailsById,
    List<EmployeeIdCompany>? companies,
    List<EmployeeIdChoice>? idFormats,
    List<EmployeeIdChoice>? paddingTypes,
    List<EmployeeIdChoice>? caseFormats,
    List<EmployeeIdLocationOption>? locations,
    List<EmployeeIdDepartmentOption>? departments,
    this.optionPageSize = 20,
  }) : settingsByCompany =
           settingsByCompany ??
           {
             1: [defaultSettings()],
             2: [apexSettings()],
           },
       detailsById = detailsById ?? {5: settingsDetails()},
       companies = companies ?? defaultIdCompanies,
       idFormats = idFormats ?? defaultIdFormats,
       paddingTypes = paddingTypes ?? defaultPaddingTypes,
       caseFormats = caseFormats ?? defaultCaseFormats,
       locations = locations ?? defaultLocationOptions,
       departments = departments ?? defaultDepartmentOptions;

  /// One map per `fetchSettings` call, in order.
  final List<Map<String, dynamic>> listQueries = [];
  int utilsCalls = 0;
  final List<EmployeeIdSettingsFormData> created = [];
  final List<({int id, EmployeeIdSettingsFormData data})> updated = [];
  final List<int> deleted = [];
  final List<int> detailRequests = [];
  final List<int> historyRequests = [];

  /// Every picker request: which list, the search text and the page asked for.
  final List<({String list, String? search, Object? page})> optionRequests = [];
  final List<({int location, int? department, int? company, int? setting})>
  previews = [];
  final List<({int location, int? department})> generations = [];
  final List<({int location, int? department})> specificAnalyses = [];
  final List<int> analyzed = [];
  final List<int> validated = [];
  final List<int> synced = [];

  /// Thrown by the next create / update / delete when set.
  ApiException? mutationError;
  ApiException? listError;
  ApiException? utilsError;
  ApiException? detailsError;
  ApiException? optionsError;
  ApiException? toolError;
  ApiException? analyzeError;

  /// When true, `fetchSettings` waits for the test to complete it.
  bool deferList = false;
  final List<Completer<EmployeeIdSettingsListResponseModel>> pendingLists = [];

  /// The ID the next `generate` answers with.
  String generatedId = 'TCL1010013';

  EmployeeIdValidationResult validation = const EmployeeIdValidationResult(
    company: 'Tanvir Constructions',
    rows: [
      EmployeeIdValidationRow(
        locationName: 'Head Office',
        previewId: 'TCL1010001',
        valid: true,
        message: 'Valid configuration',
      ),
      EmployeeIdValidationRow(
        locationName: 'Rampura Site',
        valid: false,
        message: 'Location has no ID prefix',
      ),
    ],
  );

  EmployeeIdSettingsListResponseModel page(
    List<EmployeeIdSettingsListItem> all,
    int page,
    int pageSize,
  ) {
    final totalPages = all.isEmpty ? 1 : (all.length / pageSize).ceil();
    final start = (page - 1) * pageSize;
    final results = start >= all.length
        ? <EmployeeIdSettingsListItem>[]
        : all.skip(start).take(pageSize).toList();
    return EmployeeIdSettingsListResponseModel(
      count: all.length,
      totalPages: totalPages,
      currentPage: page,
      pageSize: pageSize,
      results: results,
    );
  }

  @override
  Future<EmployeeIdSettingsUtilsResponse> fetchUtils() async {
    utilsCalls++;
    final error = utilsError;
    if (error != null) throw error;
    return EmployeeIdSettingsUtilsResponse(
      companies: companies,
      idFormats: idFormats,
      paddingTypes: paddingTypes,
      caseFormats: caseFormats,
    );
  }

  @override
  Future<EmployeeIdSettingsListResponseModel> fetchSettings({
    required int companyId,
    String? idFormat,
    bool? isActive,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) {
    listQueries.add({
      'company_id': companyId,
      'id_format': idFormat,
      'is_active': isActive,
      'search': search,
      'page': page,
      'page_size': pageSize,
    });
    final error = listError;
    if (error != null) return Future.error(error);
    final all = <EmployeeIdSettingsListItem>[
      for (final item
          in settingsByCompany[companyId] ??
              const <EmployeeIdSettingsListItem>[])
        if ((idFormat == null || item.idFormat == idFormat) &&
            (isActive == null || item.isActive == isActive) &&
            (search == null ||
                item.companyName.toLowerCase().contains(search.toLowerCase())))
          item,
    ];
    final response = this.page(all, page ?? 1, pageSize);
    if (deferList) {
      final completer = Completer<EmployeeIdSettingsListResponseModel>();
      pendingLists.add(completer);
      completer.future.ignore();
      // The test answers it; until then the call hangs.
      return completer.future;
    }
    return Future.value(response);
  }

  @override
  Future<EmployeeIdSettingsDetailModel> fetchDetails(int pk) async {
    detailRequests.add(pk);
    final error = detailsError;
    if (error != null) throw error;
    return detailsById[pk] ?? settingsDetails(id: pk);
  }

  @override
  Future<EmployeeIdSettingsDetailModel> createSettings(
    EmployeeIdSettingsFormData data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    created.add(data);
    final company = companies.where((c) => c.id == data.companyId).firstOrNull;
    final record = settingsDetails(
      id: 100 + created.length,
      companyId: data.companyId,
      companyName: company?.name ?? '',
      format: data.idFormat,
      length: data.idLength,
      padding: data.paddingType,
      start: data.startingNumber,
      caseFormat: data.caseFormat,
    );
    detailsById[record.id] = record;
    settingsByCompany[data.companyId] = [
      record,
      ...?settingsByCompany[data.companyId],
    ];
    return record;
  }

  @override
  Future<EmployeeIdSettingsDetailModel> updateSettings(
    int pk,
    EmployeeIdSettingsFormData data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    updated.add((id: pk, data: data));
    final previous = detailsById[pk];
    detailsById[pk] = settingsDetails(
      id: pk,
      companyId: data.companyId,
      companyName: previous?.companyName ?? '',
      useCompany: data.useCompanyPrefix,
      useLocation: data.useLocationPrefix,
      useDepartment: data.useDepartmentPrefix,
      format: data.idFormat,
      formatDisplay: data.idFormat,
      length: data.idLength,
      padding: data.paddingType,
      start: data.startingNumber,
      separator: data.separator,
      caseFormat: data.caseFormat,
      caseDisplay: data.caseFormat,
      analyze: data.analyzeExistingIds,
      duplicates: data.allowDuplicates,
      isActive: data.isActive,
      updatedAt: DateTime(2025, 5, 1, 8),
    );
    return detailsById[pk]!;
  }

  @override
  Future<void> deleteSettings(int pk) async {
    final error = mutationError;
    if (error != null) throw error;
    deleted.add(pk);
  }

  // ── Pickers ───────────────────────────────────────────────────────────────

  UtilsPaginatedList<T> _optionPage<T>(
    List<T> all,
    String listName,
    String Function(T) text,
    String? search,
    Map<String, dynamic>? pageParams,
  ) {
    final cursor = '${listName}_page';
    final pageNumber = int.tryParse('${pageParams?[cursor] ?? 1}') ?? 1;
    optionRequests.add((list: listName, search: search, page: pageNumber));
    final matching = [
      for (final item in all)
        if (search == null || text(item).toLowerCase().contains(search)) item,
    ];
    final start = (pageNumber - 1) * optionPageSize;
    final results = matching.skip(start).take(optionPageSize).toList();
    final hasMore = start + optionPageSize < matching.length;
    return UtilsPaginatedList<T>(
      count: matching.length,
      next: hasMore
          ? 'https://api.test/utils/?company_id=1&$cursor=${pageNumber + 1}'
          : null,
      results: results,
    );
  }

  @override
  Future<EmployeeIdScopeOptions> fetchScopeOptions({
    required int companyId,
    bool locations = false,
    bool departments = false,
    String? locationSearch,
    String? departmentSearch,
    Map<String, dynamic>? pageParams,
  }) async {
    final error = optionsError;
    if (error != null) throw error;
    return EmployeeIdScopeOptions(
      locations: locations
          ? _optionPage(
              this.locations,
              'locations',
              (l) => l.label,
              locationSearch?.toLowerCase(),
              pageParams,
            )
          : null,
      departments: departments
          ? _optionPage(
              this.departments,
              'departments',
              (d) => d.label,
              departmentSearch?.toLowerCase(),
              pageParams,
            )
          : null,
    );
  }

  @override
  Future<UtilsPaginatedList<EmployeeIdLocationOption>?> fetchLocationOptions({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    if (optionsError != null) return null;
    return _optionPage(
      locations,
      'locations',
      (l) => l.label,
      search?.toLowerCase(),
      pageParams,
    );
  }

  @override
  Future<UtilsPaginatedList<EmployeeIdDepartmentOption>?>
  fetchDepartmentOptions({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    if (optionsError != null) return null;
    return _optionPage(
      departments,
      'departments',
      (d) => d.label,
      search?.toLowerCase(),
      pageParams,
    );
  }

  // ── Tools ─────────────────────────────────────────────────────────────────

  @override
  Future<EmployeeIdPreviewResult> preview({
    required int locationId,
    int? departmentId,
    int? companyId,
    int? settingId,
  }) async {
    previews.add((
      location: locationId,
      department: departmentId,
      company: companyId,
      setting: settingId,
    ));
    final error = toolError;
    if (error != null) throw error;
    return EmployeeIdPreviewResult(
      previewId: 'PRV-L$locationId-D${departmentId ?? 0}',
      nextNumber: 7,
      company: 'Tanvir Constructions',
      location: 'Head Office',
      companyPrefix: 'TCL',
      locationPrefix: '101',
      matchingCount: 6,
      highestNumber: 6,
    );
  }

  @override
  Future<EmployeeIdGenerateResult> generate({
    required int locationId,
    int? departmentId,
  }) async {
    generations.add((location: locationId, department: departmentId));
    final error = toolError;
    if (error != null) throw error;
    return EmployeeIdGenerateResult(
      employeeId: generatedId,
      company: 'Tanvir Constructions',
      location: 'Head Office',
      department: departmentId == null ? null : 'Engineering',
    );
  }

  @override
  Future<EmployeeIdAnalysisResult> analyze(int pk) async {
    analyzed.add(pk);
    final error = analyzeError;
    if (error != null) throw error;
    return const EmployeeIdAnalysisResult(
      companyName: 'Tanvir Constructions',
      combinations: defaultStats,
    );
  }

  @override
  Future<EmployeeIdSpecificAnalysis> analyzeSpecific({
    required int locationId,
    int? departmentId,
  }) async {
    specificAnalyses.add((location: locationId, department: departmentId));
    final error = toolError;
    if (error != null) throw error;
    return const EmployeeIdSpecificAnalysis(
      location: 'Head Office',
      expectedPrefix: 'TCL101',
      maxNumber: 12,
      matchingCount: 12,
    );
  }

  @override
  Future<EmployeeIdValidationResult> validate(int pk) async {
    validated.add(pk);
    final error = toolError;
    if (error != null) throw error;
    return validation;
  }

  @override
  Future<EmployeeIdSyncResult> sync(int pk) async {
    synced.add(pk);
    final error = toolError;
    if (error != null) throw error;
    return const EmployeeIdSyncResult(
      message: 'Successfully synchronized with existing data.',
      combinationsAnalyzed: 2,
    );
  }

  @override
  Future<AuditHistoryByIdResponse<EmployeeIdSettingsHistoryByIdData>>
  fetchHistoryById(int pk) async {
    historyRequests.add(pk);
    return AuditHistoryByIdResponse.fromJson(
      json: {
        'model_name': 'EmployeeIDCreationSettings',
        'record_id': '$pk',
        'total_changes': 0,
        'history': <dynamic>[],
      },
      moduleDataParser: EmployeeIdSettingsHistoryByIdData.fromJson,
    );
  }
}

/// A repository whose every call throws something that is not an
/// [ApiException] — the "no network" case.
class ThrowingIdSettingsRepository extends Fake
    implements EmployeeIdSettingsRepository {
  @override
  Future<EmployeeIdSettingsUtilsResponse> fetchUtils() =>
      Future.error(StateError('offline'));

  @override
  Future<EmployeeIdSettingsListResponseModel> fetchSettings({
    required int companyId,
    String? idFormat,
    bool? isActive,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) => Future.error(StateError('offline'));

  @override
  Future<EmployeeIdSettingsDetailModel> fetchDetails(int pk) =>
      Future.error(StateError('offline'));

  @override
  Future<EmployeeIdSettingsDetailModel> createSettings(
    EmployeeIdSettingsFormData data,
  ) => Future.error(StateError('offline'));

  @override
  Future<EmployeeIdSettingsDetailModel> updateSettings(
    int pk,
    EmployeeIdSettingsFormData data,
  ) => Future.error(StateError('offline'));

  @override
  Future<void> deleteSettings(int pk) => Future.error(StateError('offline'));

  @override
  Future<EmployeeIdScopeOptions> fetchScopeOptions({
    required int companyId,
    bool locations = false,
    bool departments = false,
    String? locationSearch,
    String? departmentSearch,
    Map<String, dynamic>? pageParams,
  }) => Future.error(StateError('offline'));

  @override
  Future<EmployeeIdPreviewResult> preview({
    required int locationId,
    int? departmentId,
    int? companyId,
    int? settingId,
  }) => Future.error(StateError('offline'));

  @override
  Future<EmployeeIdGenerateResult> generate({
    required int locationId,
    int? departmentId,
  }) => Future.error(StateError('offline'));

  @override
  Future<EmployeeIdAnalysisResult> analyze(int pk) =>
      Future.error(StateError('offline'));

  @override
  Future<EmployeeIdValidationResult> validate(int pk) =>
      Future.error(StateError('offline'));

  @override
  Future<EmployeeIdSyncResult> sync(int pk) =>
      Future.error(StateError('offline'));
}
