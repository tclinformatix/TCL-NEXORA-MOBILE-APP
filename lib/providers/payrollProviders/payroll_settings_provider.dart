import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/payroll/payroll_settings_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/payrollRepositories/payroll_settings_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../../routes/navigation_restorable.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The Payroll Settings screen: one record per company (`payroll-settings`).
///
/// The Attendance Pay Rules list and the Disbursement Defaults form hang off
/// the same screen but have providers of their own; this one owns the
/// company, the settings record and its history.
class PayrollSettingsProvider extends SafeChangeNotifier
    implements NavigationRestorable {
  final PayrollSettingsRepository _repository;

  PayrollSettingsProvider({required PayrollSettingsRepository repository})
    : _repository = repository;

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  // ── Permissions ───────────────────────────────────────────────────────────

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;
  bool _hasUpdatePermission = false;
  bool _hasDeletePermission = false;
  bool _hasAuditViewPermission = false;
  bool _hasAuditViewModelPermission = false;

  /// `loading` until the (forced) permission check has answered, so the screen
  /// shows a spinner instead of flashing the no-permission view.
  DataUiStatus get permissionStatus => _permissionStatus;
  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;
  bool get hasUpdatePermission => _hasUpdatePermission;
  bool get hasDeletePermission => _hasDeletePermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;
  bool get hasAuditViewModelPermission => _hasAuditViewModelPermission;

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();

    final permissionProvider = context.read<PermissionsProvider>();

    final results = await permissionProvider.bulkCheckPermissions(
      requests: [
        for (final action in const [
          PermissionAction.view,
          PermissionAction.create,
          PermissionAction.update,
          PermissionAction.delete,
          PermissionAction.auditView,
          PermissionAction.auditViewModel,
        ])
          PermissionCheckRequest(PermissionFeature.payrollSettings, action),
      ],
      userId:
          permissionProvider.loadedUserId ??
          context.read<AuthProvider>().currentUser!.username,
      forceRefresh: forceRefresh,
    );

    for (final result in results) {
      switch (result.action) {
        case PermissionAction.view:
          _hasViewPermission = result.allowed;
          break;
        case PermissionAction.create:
          _hasCreatePermission = result.allowed;
          break;
        case PermissionAction.update:
          _hasUpdatePermission = result.allowed;
          break;
        case PermissionAction.delete:
          _hasDeletePermission = result.allowed;
          break;
        case PermissionAction.auditView:
          _hasAuditViewPermission = result.allowed;
          break;
        case PermissionAction.auditViewModel:
          _hasAuditViewModelPermission = result.allowed;
          break;
      }
    }
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  // ── State ─────────────────────────────────────────────────────────────────

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  DataUiStatus _settingsStatus = DataUiStatus.initial;
  DataUiStatus _historyByIdStatus = DataUiStatus.initial;

  String? _utilsError;
  String? _settingsError;
  String? _historyByIdError;

  PayrollSettingsUtils _utils = const PayrollSettingsUtils();
  int? _selectedCompanyId;
  PayrollSettingsModel? _settings;

  AuditHistoryByIdResponse<PayrollSettingsHistoryByIdData>? _historyById;
  String? _lastHistoryById;

  /// Bumped per settings request (and on reset / company change): only the
  /// latest may land, so a slow answer for a company the user already left
  /// cannot show another company's settings.
  int _settingsToken = 0;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get settingsStatus => _settingsStatus;
  DataUiStatus get historyByIdStatus => _historyByIdStatus;

  String? get utilsError => _utilsError;
  String? get settingsError => _settingsError;
  String? get historyByIdError => _historyByIdError;

  List<PayrollSettingsCompanyModel> get filterCompanies => _utils.companies;
  Map<String, String> get frequencyChoices => _utils.frequencyChoices;
  Map<String, String> get currencyChoices => _utils.currencyChoices;
  Map<String, String> get exemptionChoices => _utils.exemptionChoices;

  int? get selectedCompanyId => _selectedCompanyId;
  PayrollSettingsCompanyModel? get selectedCompany {
    final id = _selectedCompanyId;
    if (id == null) return null;
    for (final c in _utils.companies) {
      if (c.id == id) return c;
    }
    return null;
  }

  PayrollSettingsModel? get settings => _settings;
  AuditHistoryByIdResponse<PayrollSettingsHistoryByIdData>? get historyById =>
      _historyById;
  // ── Back navigation ───────────────────────────────────────────────────────

  @override
  Map<String, Object?>? captureNavigationState() {
    return {'company': _selectedCompanyId};
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as int?;
    notifyListeners();
  }

  void resetDataAndState() {
    _settingsToken++;
    _utilsStatus = DataUiStatus.initial;
    _settingsStatus = DataUiStatus.initial;
    _historyByIdStatus = DataUiStatus.initial;
    _utilsError = null;
    _settingsError = null;
    _historyByIdError = null;
    _utils = const PayrollSettingsUtils();
    _selectedCompanyId = null;
    _settings = null;
    _historyById = null;
    _lastHistoryById = null;
    _permissionStatus = DataUiStatus.initial;
    _hasViewPermission = false;
    _hasCreatePermission = false;
    _hasUpdatePermission = false;
    _hasDeletePermission = false;
    _hasAuditViewPermission = false;
    _hasAuditViewModelPermission = false;
    notifyListeners();
  }

  // ── Utils / company ───────────────────────────────────────────────────────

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
      _utils = await _repository.fetchUtils();

      if (_utils.companies.isNotEmpty &&
          !_utils.companies.any((c) => c.id == _selectedCompanyId)) {
        _selectedCompanyId = _utils.companies.first.id;
      }

      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();

      if (_selectedCompanyId != null) {
        await fetchSettings(force: true);
      }
    } on ApiException catch (e) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load companies';
      notifyListeners();
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = _networkError;
      notifyListeners();
    }
  }

  Future<void> selectCompany(int? companyId) async {
    if (companyId == _selectedCompanyId) return;

    _settingsToken++;
    _selectedCompanyId = companyId;
    _settings = null;
    _settingsStatus = DataUiStatus.initial;
    _settingsError = null;
    clearHistoryById();
    notifyListeners();

    if (companyId != null) {
      await fetchSettings(force: true);
    }
  }

  // ── Settings ──────────────────────────────────────────────────────────────

  Future<void> fetchSettings({bool force = false}) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) {
      _settings = null;
      _settingsStatus = DataUiStatus.initial;
      notifyListeners();
      return;
    }

    if (!force && _settingsStatus == DataUiStatus.loading) return;

    final token = ++_settingsToken;
    _settingsStatus = DataUiStatus.loading;
    _settingsError = null;
    notifyListeners();

    try {
      final settings = await _repository.fetchSettings(companyId: companyId);
      if (token != _settingsToken) return;
      _settings = settings;
      _settingsStatus = settings == null
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (token != _settingsToken) return;
      _settings = null;
      _settingsStatus = DataUiStatus.error;
      _settingsError = e.message ?? 'Failed to load payroll settings';
    } catch (_) {
      if (token != _settingsToken) return;
      _settings = null;
      _settingsStatus = DataUiStatus.error;
      _settingsError = _networkError;
    }
    notifyListeners();
  }

  /// [body] is the whole record, company included. Regardless of the outcome
  /// the settings are re-fetched afterwards so the screen shows what the
  /// server holds rather than an assumption.
  Future<bool> createSettings(Map<String, dynamic> body) async {
    _settingsStatus = DataUiStatus.loading;
    _settingsError = null;
    notifyListeners();

    var success = false;
    try {
      await _repository.createSettings(body);
      CustomToast.showToast(
        'Payroll settings initialized successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to initialize payroll settings',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }

    await fetchSettings(force: true);
    return success;
  }

  /// [body] must be the whole record: the backend validates it as one even
  /// though the route is a PATCH.
  Future<bool> updateSettings(Map<String, dynamic> body) async {
    final existing = _settings;
    if (existing == null) {
      CustomToast.showToast(
        'No existing payroll settings to update',
        type: ToastType.warning,
      );
      return false;
    }

    _settingsStatus = DataUiStatus.loading;
    _settingsError = null;
    notifyListeners();

    var success = false;
    try {
      await _repository.updateSettings(existing.id.toString(), body);
      CustomToast.showToast(
        'Payroll settings updated successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to update payroll settings',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }

    await fetchSettings(force: true);
    return success;
  }

  /// Takes the company back to "not configured".
  Future<bool> deleteSettings() async {
    final existing = _settings;
    if (existing == null) return false;

    _settingsStatus = DataUiStatus.loading;
    _settingsError = null;
    clearHistoryById();
    notifyListeners();

    var success = false;
    try {
      final message = await _repository.deleteSettings(existing.id.toString());
      CustomToast.showToast(
        message ?? 'Payroll settings reset successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to reset payroll settings',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }

    await fetchSettings(force: true);
    return success;
  }

  // ── History ───────────────────────────────────────────────────────────────

  Future<void> fetchHistoryById({bool force = false}) async {
    final id = _settings?.id.toString();
    if (id == null) return;

    if (!force &&
        (_historyByIdStatus == DataUiStatus.loading ||
            (_historyByIdStatus == DataUiStatus.loaded &&
                _lastHistoryById == id))) {
      return;
    }

    _lastHistoryById = id;
    _historyByIdStatus = DataUiStatus.loading;
    _historyByIdError = null;
    notifyListeners();

    try {
      final result = await _repository.fetchHistoryById(id);
      _historyById = result;
      _historyByIdStatus = result.history.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (e) {
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError = e.message ?? 'Failed to load history';
    } catch (_) {
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError = _networkError;
    }
    notifyListeners();
  }

  void clearHistoryById() {
    _historyById = null;
    _historyByIdStatus = DataUiStatus.initial;
    _historyByIdError = null;
    _lastHistoryById = null;
  }
}
