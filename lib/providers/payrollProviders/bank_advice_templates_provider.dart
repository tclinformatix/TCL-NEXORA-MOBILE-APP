import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/applicationTemplates/application_template_models.dart';
import '../../models/payroll/bank_advice_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/payrollRepositories/bank_advice_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

const String _networkError =
    'Network error. Please check your connection and try again.';

/// A company's bank advice layouts: the list, the editor's catalogue, and the
/// actions on a layout (make default, duplicate, delete, sample PDF).
///
/// Page-scoped — the Templates screen creates one per visit. Layouts are
/// gated on `payroll-settings`, not on the advice feature: they are configured
/// beside the payroll settings, and a feature no menu item declares is one
/// nothing could ever grant.
class BankAdviceTemplatesProvider extends SafeChangeNotifier {
  final BankAdviceRepository _repository;

  BankAdviceTemplatesProvider({required BankAdviceRepository repository})
    : _repository = repository;

  // ── permissions ───────────────────────────────────────────────────────────
  DataUiStatus _permissionStatus = DataUiStatus.initial;
  String? _permissionError;
  bool _hasView = false;
  bool _hasCreate = false;
  bool _hasUpdate = false;
  bool _hasDelete = false;

  DataUiStatus get permissionStatus => _permissionStatus;
  String? get permissionError => _permissionError;
  bool get hasViewPermission => _hasView;
  bool get hasCreatePermission => _hasCreate;
  bool get hasUpdatePermission => _hasUpdate;
  bool get hasDeletePermission => _hasDelete;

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

  // ── templates ─────────────────────────────────────────────────────────────
  DataUiStatus _templatesStatus = DataUiStatus.initial;
  String? _templatesError;
  List<BankAdviceTemplateModel> _templates = const [];
  int? _busyTemplateId;

  DataUiStatus get templatesStatus => _templatesStatus;
  String? get templatesError => _templatesError;
  List<BankAdviceTemplateModel> get templates => _templates;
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
      const feature = PermissionFeature.payrollSettings;
      final results = await permissions.bulkCheckPermissions(
        requests: [
          PermissionCheckRequest(feature, PermissionAction.view),
          PermissionCheckRequest(feature, PermissionAction.create),
          PermissionCheckRequest(feature, PermissionAction.update),
          PermissionCheckRequest(feature, PermissionAction.delete),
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
      _companies = await _repository.fetchCompanies();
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

    await Future.wait([fetchTemplates(), fetchCatalogue()]);
  }

  Future<void> selectCompany(int? companyId) async {
    if (companyId == null || companyId == _selectedCompanyId) return;
    _scopeToken++;
    _selectedCompanyId = companyId;
    _clearCompanyData();
    notifyListeners();
    await fetchTemplates();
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
      final templates = await _repository.fetchTemplates(companyId: companyId);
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
      _catalogue = await _repository.fetchCatalogue();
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

  // ── template actions ──────────────────────────────────────────────────────

  Future<bool> setDefaultTemplate(BankAdviceTemplateModel template) =>
      _templateAction(
        template,
        () => _repository.setDefault(template.id),
        success: '“${template.name}” is now the default.',
        failure: 'Failed to make the template the default',
      );

  Future<bool> duplicateTemplate(BankAdviceTemplateModel template) =>
      _templateAction(
        template,
        () => _repository.duplicate(template.id),
        success: 'Template duplicated.',
        failure: 'Failed to duplicate the template',
      );

  Future<bool> deleteTemplate(BankAdviceTemplateModel template) =>
      _templateAction(
        template,
        () => _repository.deleteTemplate(template.id),
        success: 'Template deleted.',
        failure: 'Failed to delete the template',
      );

  /// Runs [action], toasts the outcome, then re-reads the list so the screen
  /// never assumes what the server did. A layout that issued letters are
  /// rendered from cannot be deleted — the server says so and the message is
  /// shown as it is.
  Future<bool> _templateAction(
    BankAdviceTemplateModel template,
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
  Future<void> openSamplePdf(BankAdviceTemplateModel template) async {
    try {
      await _repository.openSamplePdf(
        template.id,
        fileName: 'Bank Advice - ${template.name}.pdf',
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
