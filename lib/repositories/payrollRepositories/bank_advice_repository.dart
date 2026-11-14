import 'package:dio/dio.dart';

import '../../models/applicationTemplates/application_template_models.dart';
import '../../models/payroll/bank_advice_models.dart';
import '../../models/payroll/payroll_run_models.dart';
import '../../services/api_service.dart';
import '../../services/download_manager.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';

/// Bank Advice: the register of salary advice letters, one letter, the writes
/// that issue / cancel / delete it, and the layouts (templates) it is printed
/// from (`payroll/bank-advice/` and `payroll/bank-advice-templates/`).
///
/// One repository for both halves, as the web's `bankAdviceApi`: the register
/// links to the template editor, and a letter's PDF is rendered from both.
class BankAdviceRepository {
  final ApiService _apiService;
  final DownloadManager _downloadManager;
  final BackendSource backend;

  BankAdviceRepository({
    required ApiService apiService,
    required DownloadManager downloadManager,
    this.backend = BackendSource.hrm,
  }) : _apiService = apiService,
       _downloadManager = downloadManager;

  // ── Companies ─────────────────────────────────────────────────────────────

  /// The companies this user may configure payroll for. Gated on
  /// `payroll-settings` (the web's source too), so a user who holds only
  /// `bank-advice` gets a 403 — the caller then lists without a company.
  Future<List<ModuleSettingsCompany>> fetchCompanies() async {
    final json = await _getMap(
      ApiEndpoints.bankAdviceCompanies,
      'Failed to load companies',
    );
    final companies = json['companies'];
    return [
      if (companies is List)
        for (final entry in companies)
          if (entry is Map)
            ModuleSettingsCompany.fromJson(entry.cast<String, dynamic>()),
    ];
  }

  // ── The register ──────────────────────────────────────────────────────────

  /// A plain array, not paginated: the server leaves each letter's schedule
  /// out of the list, and filters (including the reference search) are its own.
  Future<List<BankAdviceSummary>> fetchAdvices({
    int? companyId,
    int? payrollRunId,
    String? status,
    String? fromDate,
    String? toDate,
    String? search,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.bankAdviceList,
      queryParams: _query({
        'company_id': companyId,
        'payroll_run_id': payrollRunId,
        'status': status,
        'from_date': fromDate,
        'to_date': toDate,
        'search': search,
      }),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    _throwUnlessOk(response, decoded, 'Failed to load the bank advices');
    return [
      if (decoded is List)
        for (final entry in decoded)
          if (entry is Map)
            BankAdviceSummary.fromJson(entry.cast<String, dynamic>()),
    ];
  }

  Future<BankAdviceModel> fetchAdvice(int id) async {
    final json = await _getMap(
      ApiEndpoints.bankAdviceDetail('$id'),
      'Failed to load the bank advice',
    );
    return BankAdviceModel.fromJson(json);
  }

  /// Marks the letter as handed to the bank, which freezes its figures.
  Future<BankAdviceActionResult> issue(int id) async {
    final response = await _apiService.post(
      ApiEndpoints.bankAdviceIssue(id),
      data: const {},
      requiresAuth: true,
      backend: backend,
    );
    return BankAdviceActionResult.fromJson(
      _expectMap(response, 'Failed to issue the bank advice'),
    );
  }

  /// Withdraws the letter. Its reference number stays used.
  Future<BankAdviceModel> cancel(int id) async {
    final response = await _apiService.post(
      ApiEndpoints.bankAdviceCancel(id),
      data: const {},
      requiresAuth: true,
      backend: backend,
    );
    return BankAdviceModel.fromJson(
      _expectMap(response, 'Failed to cancel the bank advice'),
    );
  }

  Future<String?> deleteAdvice(int id) => _delete(
    ApiEndpoints.bankAdviceDetail('$id'),
    'Failed to delete the bank advice',
  );

  /// Opens the letter as a PDF, regenerated from the stored rows.
  Future<void> openLetter(int id, {required String fileName}) =>
      _openPdf(ApiEndpoints.bankAdvicePdf(id), fileName);

  // ── Raising a letter (from a payroll run) ─────────────────────────────────

  /// Who the run could be advised for, answered from the same payroll records
  /// `generate` reads — so the picker cannot disagree with the letter.
  Future<BankAdviceEligibility> fetchEligibleEmployees(int payrollRunId) async {
    return BankAdviceEligibility.fromJson(
      await _getMap(
        ApiEndpoints.bankAdviceEligibleEmployees,
        "Could not load this run's employees",
        queryParams: {'payroll_run_id': payrollRunId},
      ),
    );
  }

  /// The active layouts of the company, and the one a letter defaults to.
  Future<BankAdviceLayoutOptions> fetchLayoutOptions(int companyId) async {
    return BankAdviceLayoutOptions.fromJson(
      await _getMap(
        ApiEndpoints.bankAdviceTemplateOptions,
        'Could not load the advice layouts',
        queryParams: {'company_id': companyId},
      ),
    );
  }

  /// The bank accounts salary may be paid from (ERP, proxied).
  Future<List<BankAdviceAccount>> fetchErpBankAccounts(
    int companyId, {
    String? search,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.bankAdviceErpBankAccounts,
      queryParams: _query({'company_id': companyId, 'search': search}),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    _throwUnlessOk(response, decoded, 'Could not load the bank accounts');
    return BankAdviceAccount.listOf(decoded);
  }

  /// `POST generate/` — the selection is the set of employee codes, never
  /// location ids (a location filter resolves salary-location-first on the
  /// server and can cover somebody the picker never showed).
  Future<BankAdviceGenerated> generate(Map<String, dynamic> data) async {
    final response = await _apiService.post(
      ApiEndpoints.bankAdviceGenerate,
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    return BankAdviceGenerated.fromJson(
      _expectMap(response, 'Could not raise the advice'),
    );
  }

  // ── Templates ─────────────────────────────────────────────────────────────

  Future<List<BankAdviceTemplateModel>> fetchTemplates({
    required int companyId,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.bankAdviceTemplates,
      queryParams: {'company_id': companyId},
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    _throwUnlessOk(response, decoded, 'Failed to load the templates');
    return [
      if (decoded is List)
        for (final entry in decoded)
          if (entry is Map)
            BankAdviceTemplateModel.fromJson(entry.cast<String, dynamic>()),
    ];
  }

  /// The placeholder / block / column catalogue. Not company-specific.
  Future<TemplateCatalogue> fetchCatalogue() async {
    final json = await _getMap(
      ApiEndpoints.bankAdviceTemplatePlaceholders,
      'Failed to load the template catalogue',
    );
    return TemplateCatalogue.fromJson(json);
  }

  Future<BankAdviceTemplateModel> createTemplate(
    Map<String, dynamic> payload,
  ) async {
    final response = await _apiService.post(
      ApiEndpoints.bankAdviceTemplates,
      data: payload,
      requiresAuth: true,
      backend: backend,
    );
    return BankAdviceTemplateModel.fromJson(
      _expectMap(response, 'Failed to create the template'),
    );
  }

  Future<BankAdviceTemplateModel> updateTemplate(
    int id,
    Map<String, dynamic> payload,
  ) async {
    final response = await _apiService.patch(
      ApiEndpoints.bankAdviceTemplateDetail(id),
      data: payload,
      requiresAuth: true,
      backend: backend,
    );
    return BankAdviceTemplateModel.fromJson(
      _expectMap(response, 'Failed to update the template'),
    );
  }

  Future<String?> deleteTemplate(int id) => _delete(
    ApiEndpoints.bankAdviceTemplateDetail(id),
    'Failed to delete the template',
  );

  Future<BankAdviceTemplateModel> setDefault(int id) async {
    final response = await _apiService.post(
      ApiEndpoints.bankAdviceTemplateSetDefault(id),
      data: const {},
      requiresAuth: true,
      backend: backend,
    );
    return BankAdviceTemplateModel.fromJson(
      _expectMap(response, 'Failed to make the template the default'),
    );
  }

  Future<BankAdviceTemplateModel> duplicate(int id) async {
    final response = await _apiService.post(
      ApiEndpoints.bankAdviceTemplateDuplicate(id),
      data: const {},
      requiresAuth: true,
      backend: backend,
    );
    return BankAdviceTemplateModel.fromJson(
      _expectMap(response, 'Failed to duplicate the template'),
    );
  }

  /// Renders blocks the editor has not saved yet, against sample employees.
  /// Validated by the same block rules as a save, so a draft that previews will
  /// also save — and one that does not throws the backend's own message.
  Future<TemplatePreviewModel> previewDraft(
    Map<String, dynamic> payload,
  ) async {
    final response = await _apiService.post(
      ApiEndpoints.bankAdviceTemplatePreviewDraft,
      data: payload,
      requiresAuth: true,
      backend: backend,
    );
    return TemplatePreviewModel.fromJson(
      _expectMap(response, 'Could not render the preview'),
    );
  }

  /// Opens the saved template rendered with sample data as a PDF.
  Future<void> openSamplePdf(int id, {required String fileName}) =>
      _openPdf(ApiEndpoints.bankAdviceTemplatePreviewPdf(id), fileName);

  // ── plumbing ──────────────────────────────────────────────────────────────

  Map<String, dynamic> _query(Map<String, dynamic> params) => {
    for (final e in params.entries)
      if (e.value != null && e.value.toString().isNotEmpty) e.key: e.value,
  };

  Future<void> _openPdf(String endpoint, String fileName) async {
    final url = _apiService.absoluteUrl(backend: backend, endpoint: endpoint);
    try {
      await _downloadManager.openRemoteFile(url: url, fileName: fileName);
    } on DioException catch (error) {
      final decoded = _apiService.safeDecode(error.response?.data);
      throw ApiException(
        statusCode: error.response?.statusCode,
        message:
            _apiService.extractMessage(decoded) ?? 'Could not open the PDF',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<String?> _delete(String endpoint, String failure) async {
    final response = await _apiService.delete(
      endpoint,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    _throwUnlessOk(response, decoded, failure);
    return decoded is Map<String, dynamic>
        ? decoded['success']?.toString()
        : null;
  }

  Future<Map<String, dynamic>> _getMap(
    String endpoint,
    String failure, {
    Map<String, dynamic>? queryParams,
  }) async {
    final response = await _apiService.get(
      endpoint,
      queryParams: queryParams,
      requiresAuth: true,
      backend: backend,
    );
    return _expectMap(response, failure);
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
