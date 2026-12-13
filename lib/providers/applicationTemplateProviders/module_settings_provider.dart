import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/applicationTemplates/application_template_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/applicationTemplateRepositories/application_template_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

const String _networkError =
    'Network error. Please check your connection and try again.';

/// State of one module's settings screen (Loan, Salary Advance or Early
/// Payout): the company in scope, that company's General settings, its
/// application templates and the editor catalogue.
///
/// Page-scoped — the screen creates one per visit, bound to its module — so
/// the three settings screens share this class and nothing else.
class ModuleSettingsProvider extends SafeChangeNotifier {
  final ApplicationTemplateRepository _repository;
  final ApplicationTemplateModuleConfig module;

  ModuleSettingsProvider({
    required ApplicationTemplateRepository repository,
    required this.module,
  }) : _repository = repository;

  // ── permissions ───────────────────────────────────────────────────────────
  DataUiStatus _permissionStatus = DataUiStatus.initial;
  String? _permissionError;
  bool _hasView = false;
  bool _hasCreate = false;
  bool _hasUpdate = false;
  bool _hasDelete = false;
  bool _hasAuditViewModel = false;

  DataUiStatus get permissionStatus => _permissionStatus;
  String? get permissionError => _permissionError;
  bool get hasViewPermission => _hasView;
  bool get hasCreatePermission => _hasCreate;
  bool get hasUpdatePermission => _hasUpdate;
  bool get hasDeletePermission => _hasDelete;
  bool get hasAuditViewModelPermission => _hasAuditViewModel;

  /// The General tab saves through create (no row yet) or update (a row), so
  /// either permission lets it be edited.
  bool get canEditSettings => _hasUpdate || _hasCreate;

  // ── companies ─────────────────────────────────────────────────────────────
  DataUiStatus _utilsStatus = DataUiStatus.initial;
  String? _utilsError;
  List<ModuleSettingsCompany> _companies = const [];
  int? _selectedCompanyId;

  DataUiStatus get utilsStatus => _utilsStatus;
  String? get utilsError => _utilsError;
  List<ModuleSettingsCompany> get companies => _companies;
  int? get selectedCompanyId => _selectedCompanyId;
  ModuleSettingsCompany? get selectedCompany {
    for (final company in _companies) {
      if (company.id == _selectedCompanyId) return company;
    }
    return null;
  }

  // ── General settings ──────────────────────────────────────────────────────
  DataUiStatus _settingsStatus = DataUiStatus.initial;
  String? _settingsError;
  ModuleSettingsModel? _settings;
  Map<String, bool> _form = const {};
  bool _savingSettings = false;

  DataUiStatus get settingsStatus => _settingsStatus;
  String? get settingsError => _settingsError;
  ModuleSettingsModel? get settings => _settings;
  bool get savingSettings => _savingSettings;
  bool formFlag(String key) => _form[key] ?? false;

  /// Whether a switch differs from what is saved.
  bool get isSettingsDirty {
    final saved = _settings;
    if (saved == null) return false;
    return module.toggles.any(
      (toggle) => saved.flag(toggle.key) != formFlag(toggle.key),
    );
  }

  // ── templates ─────────────────────────────────────────────────────────────
  DataUiStatus _templatesStatus = DataUiStatus.initial;
  String? _templatesError;
  List<ApplicationTemplateModel> _templates = const [];
  int? _busyTemplateId;

  DataUiStatus get templatesStatus => _templatesStatus;
  String? get templatesError => _templatesError;
  List<ApplicationTemplateModel> get templates => _templates;
  int? get busyTemplateId => _busyTemplateId;

  // ── editor catalogue ──────────────────────────────────────────────────────
  DataUiStatus _catalogueStatus = DataUiStatus.initial;
  TemplateCatalogue? _catalogue;

  DataUiStatus get catalogueStatus => _catalogueStatus;
  TemplateCatalogue? get catalogue => _catalogue;

  /// Bumped whenever the company changes or the provider resets, so a response
  /// for the company the user has already left is dropped.
  int _scopeToken = 0;

  void resetDataAndState() {
    _scopeToken++;
    _permissionStatus = DataUiStatus.initial;
    _permissionError = null;
    _hasView = false;
    _hasCreate = false;
    _hasUpdate = false;
    _hasDelete = false;
    _hasAuditViewModel = false;
    _utilsStatus = DataUiStatus.initial;
    _utilsError = null;
    _companies = const [];
    _selectedCompanyId = null;
    _clearCompanyData();
    _catalogueStatus = DataUiStatus.initial;
    _catalogue = null;
    notifyListeners();
  }

  void _clearCompanyData() {
    _settingsStatus = DataUiStatus.initial;
    _settingsError = null;
    _settings = null;
    _form = const {};
    _templatesStatus = DataUiStatus.initial;
    _templatesError = null;
    _templates = const [];
    _busyTemplateId = null;
  }

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    _permissionError = null;
    notifyListeners();

    try {
      final permissions = context.read<PermissionsProvider>();
      final feature = module.permissionFeature;
      final results = await permissions.bulkCheckPermissions(
        requests: [
          PermissionCheckRequest(feature, PermissionAction.view),
          PermissionCheckRequest(feature, PermissionAction.create),
          PermissionCheckRequest(feature, PermissionAction.update),
          PermissionCheckRequest(feature, PermissionAction.delete),
          PermissionCheckRequest(feature, PermissionAction.auditViewModel),
        ],
        userId:
            permissions.loadedUserId ??
            context.read<AuthProvider>().currentUser!.username,
        forceRefresh: forceRefresh,
      );

      for (final result in results) {
        switch (result.action) {
          case PermissionAction.view:
            _hasView = result.allowed;
          case PermissionAction.create:
            _hasCreate = result.allowed;
          case PermissionAction.update:
            _hasUpdate = result.allowed;
          case PermissionAction.delete:
            _hasDelete = result.allowed;
          case PermissionAction.auditViewModel:
            _hasAuditViewModel = result.allowed;
        }
      }
      _permissionStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _permissionStatus = DataUiStatus.error;
      _permissionError = e.message ?? 'Failed to verify access';
    } catch (_) {
      _permissionStatus = DataUiStatus.error;
      _permissionError = _networkError;
    }
    notifyListeners();
  }

  /// Loads the companies, selects the first, then everything scoped to it.
  Future<void> fetchUtils({bool force = false}) async {
    if (!force &&
        (_utilsStatus == DataUiStatus.loading ||
            _utilsStatus == DataUiStatus.loaded)) {
      return;
    }
    _utilsStatus = DataUiStatus.loading;
    _utilsError = null;
    notifyListeners();

    try {
      _companies = await _repository.fetchCompanies(module);
      final stillThere = _companies.any((c) => c.id == _selectedCompanyId);
      if (!stillThere) {
        _selectedCompanyId = _companies.isEmpty ? null : _companies.first.id;
      }
      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load companies';
      notifyListeners();
      return;
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = _networkError;
      notifyListeners();
      return;
    }

    await Future.wait([loadCompanyData(), fetchCatalogue()]);
  }

  Future<void> selectCompany(int? companyId) async {
    if (companyId == null || companyId == _selectedCompanyId) return;
    _scopeToken++;
    _selectedCompanyId = companyId;
    _clearCompanyData();
    notifyListeners();
    await loadCompanyData();
  }

  /// Settings and templates for the selected company, fetched together.
  Future<void> loadCompanyData({bool silent = false}) async {
    if (_selectedCompanyId == null) return;
    await Future.wait([
      fetchSettings(silent: silent),
      fetchTemplates(silent: silent),
    ]);
  }

  Future<void> fetchSettings({bool silent = false}) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    final token = _scopeToken;
    if (!silent) {
      _settingsStatus = DataUiStatus.loading;
      _settingsError = null;
      notifyListeners();
    }
    try {
      final settings = await _repository.fetchSettings(
        module,
        companyId: companyId,
      );
      if (token != _scopeToken) return;
      _settings = settings;
      _form = {
        for (final toggle in module.toggles)
          toggle.key: settings.flag(toggle.key),
      };
      _settingsStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (token != _scopeToken) return;
      _settingsStatus = DataUiStatus.error;
      _settingsError = e.message ?? 'Failed to load settings';
    } catch (_) {
      if (token != _scopeToken) return;
      _settingsStatus = DataUiStatus.error;
      _settingsError = _networkError;
    }
    notifyListeners();
  }

  Future<void> fetchTemplates({bool silent = false}) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    final token = _scopeToken;
    if (!silent) {
      _templatesStatus = DataUiStatus.loading;
      _templatesError = null;
      notifyListeners();
    }
    try {
      final templates = await _repository.fetchTemplates(
        module,
        companyId: companyId,
      );
      if (token != _scopeToken) return;
      _templates = templates;
      _templatesStatus = templates.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (token != _scopeToken) return;
      _templatesStatus = DataUiStatus.error;
      _templatesError = e.message ?? 'Failed to load the templates';
    } catch (_) {
      if (token != _scopeToken) return;
      _templatesStatus = DataUiStatus.error;
      _templatesError = _networkError;
    }
    notifyListeners();
  }

  Future<void> fetchCatalogue({bool force = false}) async {
    if (!force &&
        (_catalogueStatus == DataUiStatus.loading ||
            _catalogueStatus == DataUiStatus.loaded)) {
      return;
    }
    _catalogueStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      _catalogue = await _repository.fetchCatalogue(module);
      _catalogueStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _catalogueStatus = DataUiStatus.error;
      CustomToast.showToast(
        e.message ?? 'Failed to load the template catalogue',
        type: ToastType.error,
      );
    } catch (_) {
      _catalogueStatus = DataUiStatus.error;
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    notifyListeners();
  }

  /// The catalogue the editor needs, fetching it now if the first attempt
  /// failed. Null (after a toast) when it still cannot be had.
  Future<TemplateCatalogue?> ensureCatalogue() async {
    if (_catalogueStatus != DataUiStatus.loaded) {
      await fetchCatalogue(force: true);
    }
    return _catalogueStatus == DataUiStatus.loaded ? _catalogue : null;
  }

  // ── General settings ──────────────────────────────────────────────────────

  void setFlag(String key, bool value) {
    if (!canEditSettings) return;
    _form = {..._form, key: value};
    notifyListeners();
  }

  /// Creates the row on first save and updates it afterwards. Always re-reads
  /// the settings so the screen shows what the server holds.
  Future<bool> saveSettings() async {
    final saved = _settings;
    final companyId = _selectedCompanyId;
    if (saved == null || companyId == null || _savingSettings) return false;

    _savingSettings = true;
    notifyListeners();

    var success = false;
    try {
      final payload = {'company': companyId, ..._form};
      final id = saved.id;
      if (id == null) {
        await _repository.createSettings(module, payload);
      } else {
        await _repository.updateSettings(module, id, payload);
      }
      CustomToast.showToast(
        '${module.noun} settings saved.',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to save the settings',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }

    _savingSettings = false;
    await fetchSettings(silent: true);
    return success;
  }

  /// Deletes the company's row, which puts it back on the defaults.
  Future<bool> resetSettings() async {
    final id = _settings?.id;
    if (id == null) return false;

    var success = false;
    try {
      final message = await _repository.resetSettings(module, id);
      CustomToast.showToast(
        message ?? '${module.noun} settings reset to defaults.',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to reset the settings',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    await fetchSettings(silent: true);
    return success;
  }

  // ── template actions ──────────────────────────────────────────────────────

  Future<bool> setDefaultTemplate(ApplicationTemplateModel template) =>
      _templateAction(
        template,
        () => _repository.setDefault(template.id),
        success: '“${template.name}” is now the default.',
        failure: 'Failed to make the template the default',
      );

  Future<bool> duplicateTemplate(ApplicationTemplateModel template) =>
      _templateAction(
        template,
        () => _repository.duplicate(template.id),
        success: 'Template duplicated.',
        failure: 'Failed to duplicate the template',
      );

  Future<bool> deleteTemplate(ApplicationTemplateModel template) =>
      _templateAction(
        template,
        () => _repository.deleteTemplate(template.id),
        success: 'Template deleted.',
        failure: 'Failed to delete the template',
      );

  /// Runs [action], toasts the outcome, then re-reads the list so the screen
  /// never assumes what the server did.
  Future<bool> _templateAction(
    ApplicationTemplateModel template,
    Future<Object?> Function() action, {
    required String success,
    required String failure,
  }) async {
    if (_busyTemplateId != null) return false;
    _busyTemplateId = template.id;
    notifyListeners();

    var ok = false;
    try {
      await action();
      CustomToast.showToast(success, type: ToastType.success);
      ok = true;
    } on ApiException catch (e) {
      CustomToast.showToast(e.message ?? failure, type: ToastType.error);
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }

    _busyTemplateId = null;
    await fetchTemplates(silent: true);
    return ok;
  }

  /// Opens the sample PDF of a saved template.
  Future<void> openSamplePdf(ApplicationTemplateModel template) async {
    try {
      await _repository.openSamplePdf(
        template.id,
        fileName: '${module.noun} Application - ${template.name}.pdf',
      );
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Could not open the sample PDF',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Could not open the sample PDF',
        type: ToastType.error,
      );
    }
  }
}
