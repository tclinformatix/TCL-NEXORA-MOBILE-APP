import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/businessCompany/employee_id_settings_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/businessCompanyRepositories/employee_id_settings_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// One company's ID settings page: record, update, delete, history, and the two
/// housekeeping checks (validate the rules, sync the sequences). Separate from
/// the list provider so opening a page never changes what the list is filtered
/// to.
class EmployeeIdSettingsDetailsProvider extends SafeChangeNotifier {
  final EmployeeIdSettingsRepository _repository;

  EmployeeIdSettingsDetailsProvider({
    required EmployeeIdSettingsRepository repository,
  }) : _repository = repository;

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  // ── Permissions ───────────────────────────────────────────────────────────

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  bool _hasViewPermission = false;
  bool _hasUpdatePermission = false;
  bool _hasDeletePermission = false;
  bool _hasGeneratePermission = false;
  bool _hasAuditViewPermission = false;

  /// `loading` until the (forced) permission check has answered, so the screen
  /// shows a spinner instead of flashing the no-permission view.
  DataUiStatus get permissionStatus => _permissionStatus;
  bool get hasViewPermission => _hasViewPermission;
  bool get hasUpdatePermission => _hasUpdatePermission;
  bool get hasDeletePermission => _hasDeletePermission;
  bool get hasGeneratePermission => _hasGeneratePermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;

  Future<void> checkPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();

    final permissions = context.read<PermissionsProvider>();
    final results = await permissions.bulkCheckPermissions(
      requests: [
        for (final action in [
          PermissionAction.view,
          PermissionAction.update,
          PermissionAction.delete,
          PermissionAction.generate,
          PermissionAction.auditView,
        ])
          PermissionCheckRequest(PermissionFeature.employeeIdSettings, action),
      ],
      userId:
          permissions.loadedUserId ??
          context.read<AuthProvider>().currentUser!.username,
      forceRefresh: forceRefresh,
    );

    for (final result in results) {
      switch (result.action) {
        case PermissionAction.view:
          _hasViewPermission = result.allowed;
          break;
        case PermissionAction.update:
          _hasUpdatePermission = result.allowed;
          break;
        case PermissionAction.delete:
          _hasDeletePermission = result.allowed;
          break;
        case PermissionAction.generate:
          _hasGeneratePermission = result.allowed;
          break;
        case PermissionAction.auditView:
          _hasAuditViewPermission = result.allowed;
          break;
      }
    }
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  // ── Form options ──────────────────────────────────────────────────────────

  List<EmployeeIdChoice> _idFormats = const [];
  List<EmployeeIdChoice> _paddingTypes = const [];
  List<EmployeeIdChoice> _caseFormats = const [];

  List<EmployeeIdChoice> get idFormats => _idFormats;
  List<EmployeeIdChoice> get paddingTypes => _paddingTypes;
  List<EmployeeIdChoice> get caseFormats => _caseFormats;

  /// The edit form's choice lists. Best effort: the form still opens without
  /// them (it keeps the record's own format, padding and case), so a failure
  /// here costs only the choice of another one.
  Future<void> fetchOptions() async {
    try {
      final utils = await _repository.fetchUtils();
      _idFormats = utils.idFormats;
      _paddingTypes = utils.paddingTypes;
      _caseFormats = utils.caseFormats;
      notifyListeners();
    } catch (_) {
      // Keep whatever was loaded before.
    }
  }

  // ── Details ───────────────────────────────────────────────────────────────

  DataUiStatus _detailsStatus = DataUiStatus.initial;
  String? _detailsError;
  EmployeeIdSettingsDetailModel? _details;

  DataUiStatus get detailsStatus => _detailsStatus;
  String? get detailsError => _detailsError;
  EmployeeIdSettingsDetailModel? get details => _details;

  Future<void> fetchDetails(int id, {bool force = false}) async {
    if (!force && _detailsStatus == DataUiStatus.loading) return;

    _detailsStatus = DataUiStatus.loading;
    _detailsError = null;
    notifyListeners();

    try {
      _details = await _repository.fetchDetails(id);
      _detailsStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _detailsStatus = DataUiStatus.error;
      _detailsError = e.message ?? 'Failed to load employee ID settings';
    } catch (_) {
      _detailsStatus = DataUiStatus.error;
      _detailsError = _networkError;
    } finally {
      notifyListeners();
    }
  }

  /// Re-reads the record without blanking the page, so a check that ran under
  /// it (sync) can show the sequences it found.
  Future<void> _refreshDetails(int id) async {
    try {
      _details = await _repository.fetchDetails(id);
      _detailsStatus = DataUiStatus.loaded;
      notifyListeners();
    } catch (_) {
      // The page keeps the record it has.
    }
  }

  // ── Update / delete ───────────────────────────────────────────────────────

  Future<bool> updateSettings(int id, EmployeeIdSettingsFormData data) async {
    bool success = false;
    try {
      await _repository.updateSettings(id, data);
      CustomToast.showToast(
        'Employee ID settings updated successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to update employee ID settings',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    if (success) {
      // An edit can change what every earlier check said.
      _validation = null;
      _validationStatus = DataUiStatus.initial;
      await fetchDetails(id, force: true);
    }
    return success;
  }

  Future<bool> deleteSettings(int id) async {
    try {
      await _repository.deleteSettings(id);
      CustomToast.showToast(
        'Employee ID settings deleted successfully',
        type: ToastType.success,
      );
      return true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to delete employee ID settings',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    return false;
  }

  // ── Validate / sync ───────────────────────────────────────────────────────

  DataUiStatus _validationStatus = DataUiStatus.initial;
  EmployeeIdValidationResult? _validation;
  DataUiStatus _syncStatus = DataUiStatus.initial;

  /// `loading` while the rules check runs; `loaded` once [validation] is in.
  DataUiStatus get validationStatus => _validationStatus;
  EmployeeIdValidationResult? get validation => _validation;
  DataUiStatus get syncStatus => _syncStatus;

  /// Checks the rules against the company's first locations. A failure is
  /// toasted (the server says what is wrong with the configuration).
  Future<void> validateSettings(int id) async {
    if (_validationStatus == DataUiStatus.loading) return;
    _validationStatus = DataUiStatus.loading;
    notifyListeners();

    try {
      _validation = await _repository.validate(id);
      _validationStatus = DataUiStatus.loaded;
      CustomToast.showToast(
        'Settings validated against the company locations',
        type: ToastType.success,
      );
    } on ApiException catch (e) {
      _validationStatus = DataUiStatus.error;
      CustomToast.showToast(
        e.message ?? 'Validation failed',
        type: ToastType.error,
      );
    } catch (_) {
      _validationStatus = DataUiStatus.error;
      CustomToast.showToast(_networkError, type: ToastType.error);
    } finally {
      notifyListeners();
    }
  }

  /// Re-reads the sequences from the employees that exist, then reloads the
  /// record so its sample IDs show the numbers found.
  Future<void> syncWithData(int id) async {
    if (_syncStatus == DataUiStatus.loading) return;
    _syncStatus = DataUiStatus.loading;
    notifyListeners();

    var synced = false;
    try {
      final result = await _repository.sync(id);
      _syncStatus = DataUiStatus.loaded;
      CustomToast.showToast(
        result.message.isEmpty
            ? 'Settings synchronized with the existing employees'
            : result.message,
        type: ToastType.success,
      );
      synced = true;
    } on ApiException catch (e) {
      _syncStatus = DataUiStatus.error;
      CustomToast.showToast(
        e.message ?? 'Failed to synchronize the settings',
        type: ToastType.error,
      );
    } catch (_) {
      _syncStatus = DataUiStatus.error;
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    notifyListeners();
    if (synced) await _refreshDetails(id);
  }

  // ── History ───────────────────────────────────────────────────────────────

  DataUiStatus _historyStatus = DataUiStatus.initial;
  String? _historyError;
  AuditHistoryByIdResponse<EmployeeIdSettingsHistoryByIdData>? _historyById;

  DataUiStatus get historyStatus => _historyStatus;
  String? get historyError => _historyError;
  AuditHistoryByIdResponse<EmployeeIdSettingsHistoryByIdData>?
  get historyById => _historyById;

  Future<void> fetchHistoryById(int id, {bool force = false}) async {
    if (!force && _historyStatus == DataUiStatus.loading) return;

    _historyStatus = DataUiStatus.loading;
    _historyError = null;
    notifyListeners();

    try {
      final result = await _repository.fetchHistoryById(id);
      _historyById = result;
      _historyStatus = result.history.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (e) {
      _historyById = null;
      _historyStatus = DataUiStatus.error;
      _historyError = e.message ?? 'Failed to load history';
    } catch (_) {
      _historyById = null;
      _historyStatus = DataUiStatus.error;
      _historyError = _networkError;
    } finally {
      notifyListeners();
    }
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  /// Called when the page opens, so a previous record never shows while the new
  /// one loads.
  void resetState() {
    _permissionStatus = DataUiStatus.initial;
    _detailsStatus = DataUiStatus.initial;
    _historyStatus = DataUiStatus.initial;
    _validationStatus = DataUiStatus.initial;
    _syncStatus = DataUiStatus.initial;
    _detailsError = null;
    _historyError = null;
    _details = null;
    _historyById = null;
    _validation = null;
    _hasViewPermission = false;
    _hasUpdatePermission = false;
    _hasDeletePermission = false;
    _hasGeneratePermission = false;
    _hasAuditViewPermission = false;
    notifyListeners();
  }
}
