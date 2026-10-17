import 'package:dio/dio.dart';

import '../../models/applicationTemplates/application_template_models.dart';
import '../../services/api_service.dart';
import '../../services/download_manager.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';

/// Application templates and the per-company settings beside them, for every
/// module that has them (Loan, Salary Advance, Early Payout).
///
/// One repository rather than one per module: the three backends expose the
/// same routes under different prefixes, so each settings call takes the
/// module's [ApplicationTemplateModuleConfig] and builds its URL from that.
class ApplicationTemplateRepository {
  final ApiService _apiService;
  final DownloadManager _downloadManager;
  final BackendSource backend;

  ApplicationTemplateRepository({
    required ApiService apiService,
    required DownloadManager downloadManager,
    this.backend = BackendSource.hrm,
  }) : _apiService = apiService,
       _downloadManager = downloadManager;

  // ── module settings ───────────────────────────────────────────────────────

  /// The company selector's source, gated on the settings feature itself.
  Future<List<ModuleSettingsCompany>> fetchCompanies(
    ApplicationTemplateModuleConfig module,
  ) async {
    final json = await _getJson(
      ApiEndpoints.moduleSettingsUtils(module.settingsBaseUrl),
      failureMessage: 'Failed to load companies',
    );
    final companies = json['companies'];
    return [
      if (companies is List)
        for (final entry in companies)
          if (entry is Map)
            ModuleSettingsCompany.fromJson(entry.cast<String, dynamic>()),
    ];
  }

  /// Always resolves: a company that was never configured gets the model
  /// defaults back (`id == null`, `configured == false`).
  Future<ModuleSettingsModel> fetchSettings(
    ApplicationTemplateModuleConfig module, {
    required int companyId,
  }) async {
    final json = await _getJson(
      ApiEndpoints.moduleSettingsFetch(module.settingsBaseUrl),
      queryParams: {'company_id': companyId},
      failureMessage: 'Failed to load ${module.nounLower} settings',
    );
    return ModuleSettingsModel.fromJson(json);
  }

  Future<ModuleSettingsModel> createSettings(
    ApplicationTemplateModuleConfig module,
    Map<String, dynamic> payload,
  ) async {
    final response = await _apiService.post(
      ApiEndpoints.moduleSettingsCreate(module.settingsBaseUrl),
      data: payload,
      requiresAuth: true,
      backend: backend,
    );
    return ModuleSettingsModel.fromJson(
      _expectMap(response, 'Failed to save ${module.nounLower} settings'),
    );
  }

  Future<ModuleSettingsModel> updateSettings(
    ApplicationTemplateModuleConfig module,
    int id,
    Map<String, dynamic> payload,
  ) async {
    final response = await _apiService.patch(
      ApiEndpoints.moduleSettingsUpdate(module.settingsBaseUrl, id),
      data: payload,
      requiresAuth: true,
      backend: backend,
    );
    return ModuleSettingsModel.fromJson(
      _expectMap(response, 'Failed to save ${module.nounLower} settings'),
    );
  }

  /// Reverts the company to the model defaults by deleting its row.
  Future<String?> resetSettings(
    ApplicationTemplateModuleConfig module,
    int id,
  ) async {
    final response = await _apiService.delete(
      ApiEndpoints.moduleSettingsDelete(module.settingsBaseUrl, id),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    _throwUnlessOk(
      response,
      decoded,
      'Failed to reset ${module.nounLower} settings',
    );
    return decoded is Map<String, dynamic>
        ? decoded['success']?.toString()
        : null;
  }

  // ── templates ─────────────────────────────────────────────────────────────

  Future<List<ApplicationTemplateModel>> fetchTemplates(
    ApplicationTemplateModuleConfig module, {
    required int companyId,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.applicationTemplates,
      queryParams: {'module': module.module, 'company_id': companyId},
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    _throwUnlessOk(response, decoded, 'Failed to load the templates');
    return [
      if (decoded is List)
        for (final entry in decoded)
          if (entry is Map)
            ApplicationTemplateModel.fromJson(entry.cast<String, dynamic>()),
    ];
  }

  /// The placeholder / block catalogue. Per module, not per company.
  Future<TemplateCatalogue> fetchCatalogue(
    ApplicationTemplateModuleConfig module,
  ) async {
    final json = await _getJson(
      ApiEndpoints.applicationTemplatePlaceholders,
      queryParams: {'module': module.module},
      failureMessage: 'Failed to load the template catalogue',
    );
    return TemplateCatalogue.fromJson(json);
  }

  Future<ApplicationTemplateModel> createTemplate(
    Map<String, dynamic> payload,
  ) async {
    final response = await _apiService.post(
      ApiEndpoints.applicationTemplates,
      data: payload,
      requiresAuth: true,
      backend: backend,
    );
    return ApplicationTemplateModel.fromJson(
      _expectMap(response, 'Failed to create the template'),
    );
  }

  Future<ApplicationTemplateModel> updateTemplate(
    int id,
    Map<String, dynamic> payload,
  ) async {
    final response = await _apiService.patch(
      ApiEndpoints.applicationTemplateDetail(id),
      data: payload,
      requiresAuth: true,
      backend: backend,
    );
    return ApplicationTemplateModel.fromJson(
      _expectMap(response, 'Failed to update the template'),
    );
  }

  Future<String?> deleteTemplate(int id) async {
    final response = await _apiService.delete(
      ApiEndpoints.applicationTemplateDetail(id),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    _throwUnlessOk(response, decoded, 'Failed to delete the template');
    return decoded is Map<String, dynamic>
        ? decoded['success']?.toString()
        : null;
  }

  Future<ApplicationTemplateModel> setDefault(int id) async {
    final response = await _apiService.post(
      ApiEndpoints.applicationTemplateSetDefault(id),
      data: const {},
      requiresAuth: true,
      backend: backend,
    );
    return ApplicationTemplateModel.fromJson(
      _expectMap(response, 'Failed to make the template the default'),
    );
  }

  Future<ApplicationTemplateModel> duplicate(int id) async {
    final response = await _apiService.post(
      ApiEndpoints.applicationTemplateDuplicate(id),
      data: const {},
      requiresAuth: true,
      backend: backend,
    );
    return ApplicationTemplateModel.fromJson(
      _expectMap(response, 'Failed to duplicate the template'),
    );
  }

  // ── preview ───────────────────────────────────────────────────────────────

  /// Renders blocks the editor has not saved yet. Validated by the same block
  /// rules as a save, so a draft that previews will also save — and a draft
  /// that does not throws the backend's own message.
  Future<TemplatePreviewModel> previewDraft(
    Map<String, dynamic> payload,
  ) async {
    final response = await _apiService.post(
      ApiEndpoints.applicationTemplatePreviewDraft,
      data: payload,
      requiresAuth: true,
      backend: backend,
    );
    return TemplatePreviewModel.fromJson(
      _expectMap(response, 'Could not render the preview'),
    );
  }

  /// Opens the saved template rendered with sample data as a PDF.
  Future<void> openSamplePdf(int id, {required String fileName}) async {
    final url = _apiService.absoluteUrl(
      backend: backend,
      endpoint: ApiEndpoints.applicationTemplatePreviewPdf(id),
    );
    try {
      await _downloadManager.openRemoteFile(url: url, fileName: fileName);
    } on DioException catch (error) {
      final decoded = _apiService.safeDecode(error.response?.data);
      throw ApiException(
        statusCode: error.response?.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Could not open the sample PDF',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  // ── plumbing ──────────────────────────────────────────────────────────────

  Future<Map<String, dynamic>> _getJson(
    String endpoint, {
    Map<String, dynamic>? queryParams,
    required String failureMessage,
  }) async {
    final response = await _apiService.get(
      endpoint,
      queryParams: queryParams,
      requiresAuth: true,
      backend: backend,
    );
    return _expectMap(response, failureMessage);
  }

  Map<String, dynamic> _expectMap(Response<dynamic> response, String failure) {
    final decoded = _apiService.safeDecode(response.data);
    _throwUnlessOk(response, decoded, failure);
    if (decoded is Map<String, dynamic>) return decoded;
    throw ApiException(statusCode: response.statusCode, message: failure);
  }

  void _throwUnlessOk(
    Response<dynamic> response,
    dynamic decoded,
    String failure,
  ) {
    final status = response.statusCode;
    if (status != null && status >= 200 && status < 300) return;
    throw ApiException(
      statusCode: status,
      message: _apiService.extractMessage(decoded) ?? failure,
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }
}
