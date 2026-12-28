import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/attendance/attendance_settings_models.dart';
import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/attendanceRepositories/attendance_settings_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

class AttendanceSettingsProvider extends SafeChangeNotifier {
  final AttendanceSettingsRepository _repository;

  AttendanceSettingsProvider({required AttendanceSettingsRepository repository})
    : _repository = repository;

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  DataUiStatus _settingsStatus = DataUiStatus.initial;
  DataUiStatus _historyByIdStatus = DataUiStatus.initial;

  String? _utilsError;
  String? _settingsError;
  String? _historyByIdError;

  List<AttendanceSettingsCompanyModel> _companies = const [];
  Map<String, String> _trackingMethodChoices = const {};
  Map<String, String> _dayChoices = const {};

  int? _selectedCompanyId;
  AttendanceSettingsModel? _settings;

  AuditHistoryByIdResponse<AttendanceSettingsHistoryByIdData>? _historyById;
  String? _lastHistoryById;

  // Per-location punch window overrides of the selected company.
  DataUiStatus _locationsStatus = DataUiStatus.initial;
  String? _locationsError;
  List<LocationPunchWindowRow> _locationRows = const [];
  bool _locationSaving = false;

  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;
  bool _hasUpdatePermission = false;
  bool _hasDeletePermission = false;
  bool _hasAuditViewPermission = false;
  bool _hasAuditViewModelPermission = false;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get settingsStatus => _settingsStatus;
  DataUiStatus get historyByIdStatus => _historyByIdStatus;

  String? get utilsError => _utilsError;
  String? get settingsError => _settingsError;
  String? get historyByIdError => _historyByIdError;

  List<AttendanceSettingsCompanyModel> get filterCompanies => _companies;
  Map<String, String> get trackingMethodChoices => _trackingMethodChoices;
  Map<String, String> get dayChoices => _dayChoices;

  int? get selectedCompanyId => _selectedCompanyId;
  AttendanceSettingsCompanyModel? get selectedCompany {
    final id = _selectedCompanyId;
    if (id == null) return null;
    try {
      return _companies.firstWhere((c) => c.id == id);
    } catch (_) {
      return null;
    }
  }

  AttendanceSettingsModel? get settings => _settings;
  AuditHistoryByIdResponse<AttendanceSettingsHistoryByIdData>?
  get historyById => _historyById;

  DataUiStatus get locationsStatus => _locationsStatus;
  String? get locationsError => _locationsError;
  List<LocationPunchWindowRow> get locationRows => _locationRows;
  bool get locationSaving => _locationSaving;

  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;
  bool get hasUpdatePermission => _hasUpdatePermission;
  bool get hasDeletePermission => _hasDeletePermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;
  bool get hasAuditViewModelPermission => _hasAuditViewModelPermission;

  void resetDataAndState() {
    _utilsStatus = DataUiStatus.initial;
    _settingsStatus = DataUiStatus.initial;
    _historyByIdStatus = DataUiStatus.initial;
    _utilsError = null;
    _settingsError = null;
    _historyByIdError = null;
    _companies = const [];
    _trackingMethodChoices = const {};
    _dayChoices = const {};
    _selectedCompanyId = null;
    _settings = null;
    _historyById = null;
    _lastHistoryById = null;
    _clearLocations();
    _hasViewPermission = false;
    _hasCreatePermission = false;
    _hasUpdatePermission = false;
    _hasDeletePermission = false;
    _hasAuditViewPermission = false;
    _hasAuditViewModelPermission = false;
    notifyListeners();
  }

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    final permissionProvider = context.read<PermissionsProvider>();

    final results = await permissionProvider.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(
          PermissionFeature.attendanceSettings,
          PermissionAction.view,
        ),
        PermissionCheckRequest(
          PermissionFeature.attendanceSettings,
          PermissionAction.create,
        ),
        PermissionCheckRequest(
          PermissionFeature.attendanceSettings,
          PermissionAction.update,
        ),
        PermissionCheckRequest(
          PermissionFeature.attendanceSettings,
          PermissionAction.delete,
        ),
        PermissionCheckRequest(
          PermissionFeature.attendanceSettings,
          PermissionAction.auditView,
        ),
        PermissionCheckRequest(
          PermissionFeature.attendanceSettings,
          PermissionAction.auditViewModel,
        ),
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
    notifyListeners();
  }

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
      final utils = await _repository.fetchUtils();
      _companies = utils.companies;
      _trackingMethodChoices = utils.trackingMethods;
      _dayChoices = utils.dayChoices;

      if (_selectedCompanyId == null && _companies.isNotEmpty) {
        _selectedCompanyId = _companies.first.id;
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
      _utilsError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> selectCompany(int? companyId) async {
    if (companyId == _selectedCompanyId) return;

    _selectedCompanyId = companyId;
    _settings = null;
    _settingsStatus = DataUiStatus.initial;
    _settingsError = null;
    clearHistoryById();
    _clearLocations();
    notifyListeners();

    if (companyId != null) {
      await fetchSettings(force: true);
    }
  }

  void _clearLocations() {
    _locationsStatus = DataUiStatus.initial;
    _locationsError = null;
    _locationRows = const [];
    _locationSaving = false;
  }

  Future<void> fetchSettings({bool force = false}) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) {
      _settings = null;
      _settingsStatus = DataUiStatus.initial;
      notifyListeners();
      return;
    }

    if (!force && _settingsStatus == DataUiStatus.loading) return;

    _settingsStatus = DataUiStatus.loading;
    _settingsError = null;
    notifyListeners();

    try {
      final settings = await _repository.fetchSettings(companyId: companyId);
      _settings = settings;
      _settingsStatus = settings == null
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
      if (settings == null) _clearLocations();
      notifyListeners();
      // The per-location rows only make sense once the company has settings.
      if (settings != null) await fetchLocationPunchWindows();
    } on ApiException catch (e) {
      _settings = null;
      _settingsStatus = DataUiStatus.error;
      _settingsError = e.message ?? 'Failed to load attendance settings';
      notifyListeners();
    } catch (_) {
      _settings = null;
      _settingsStatus = DataUiStatus.error;
      _settingsError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  /// Regardless of outcome, re-fetches attendance settings afterwards so the
  /// UI always reflects the server's current state rather than an assumption.
  Future<bool> createSettings(AttendanceSettingsModel settings) async {
    _settingsStatus = DataUiStatus.loading;
    _settingsError = null;
    notifyListeners();

    bool success = false;
    try {
      await _repository.createSettings(settings);
      CustomToast.showToast(
        'Attendance settings created successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to create attendance settings',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }

    await fetchSettings(force: true);
    return success;
  }

  /// Regardless of outcome, re-fetches attendance settings afterwards so the
  /// UI always reflects the server's current state rather than an assumption.
  Future<bool> updateSettings(AttendanceSettingsModel updated) async {
    final existing = _settings;
    if (existing == null) {
      CustomToast.showToast(
        'No existing attendance settings to update',
        type: ToastType.warning,
      );
      return false;
    }

    final diff = _diffSettings(existing, updated);
    if (diff.isEmpty) {
      CustomToast.showToast('No changes to update', type: ToastType.info);
      return true;
    }

    _settingsStatus = DataUiStatus.loading;
    _settingsError = null;
    notifyListeners();

    bool success = false;
    try {
      // The backend validates the whole record even though the route is a
      // PATCH, so a diff alone fails on the fields it leaves out.
      await _repository.updateSettings(existing.id, updated.toJson());
      CustomToast.showToast(
        'Attendance settings updated successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to update attendance settings',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }

    await fetchSettings(force: true);
    return success;
  }

  /// Regardless of outcome, re-fetches attendance settings afterwards so the
  /// UI always reflects the server's current state rather than an assumption.
  Future<bool> deleteSettings() async {
    final existing = _settings;
    if (existing == null) return false;

    _settingsStatus = DataUiStatus.loading;
    _settingsError = null;
    clearHistoryById();
    notifyListeners();

    bool success = false;
    try {
      final message = await _repository.deleteSettings(existing.id);
      CustomToast.showToast(
        message ?? 'Attendance settings deleted successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to delete attendance settings',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }

    await fetchSettings(force: true);
    return success;
  }

  Future<void> fetchHistoryById({bool force = false}) async {
    final id = _settings?.id;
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
      notifyListeners();
    } on ApiException catch (e) {
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (_) {
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  void clearHistoryById() {
    _historyById = null;
    _historyByIdStatus = DataUiStatus.initial;
    _historyByIdError = null;
    _lastHistoryById = null;
  }

  Map<String, dynamic> _diffSettings(
    AttendanceSettingsModel oldSettings,
    AttendanceSettingsModel newSettings,
  ) {
    final diff = <String, dynamic>{};

    bool sameStringList(List<String> a, List<String> b) {
      if (a.length != b.length) return false;
      final setA = a.toSet();
      final setB = b.toSet();
      return setA.length == setB.length && setA.containsAll(setB);
    }

    if (!sameStringList(
      oldSettings.trackingMethods,
      newSettings.trackingMethods,
    )) {
      diff['tracking_methods'] = newSettings.trackingMethods;
    }
    if (!sameStringList(oldSettings.workingDays, newSettings.workingDays)) {
      diff['working_days'] = newSettings.workingDays;
    }
    if (oldSettings.standardWorkHours != newSettings.standardWorkHours) {
      diff['standard_work_hours'] = newSettings.standardWorkHours;
    }
    if (oldSettings.overtimeEnabled != newSettings.overtimeEnabled) {
      diff['overtime_enabled'] = newSettings.overtimeEnabled;
    }
    if (oldSettings.geolocationRequired != newSettings.geolocationRequired) {
      diff['geolocation_required'] = newSettings.geolocationRequired;
    }
    if (oldSettings.strictAttendance != newSettings.strictAttendance) {
      diff['strict_attendance'] = newSettings.strictAttendance;
    }
    if (oldSettings.autoLockEnabled != newSettings.autoLockEnabled) {
      diff['auto_lock_enabled'] = newSettings.autoLockEnabled;
    }
    if (oldSettings.lockDayOfMonth != newSettings.lockDayOfMonth) {
      diff['lock_day_of_month'] = newSettings.lockDayOfMonth;
    }
    if (oldSettings.weekStartDate != newSettings.weekStartDate) {
      diff['week_start_date'] = newSettings.weekStartDate;
    }
    if (oldSettings.punchBeforeShiftMinutes !=
        newSettings.punchBeforeShiftMinutes) {
      diff['punch_before_shift_minutes'] = newSettings.punchBeforeShiftMinutes;
    }
    if (oldSettings.punchAfterShiftMinutes !=
        newSettings.punchAfterShiftMinutes) {
      diff['punch_after_shift_minutes'] = newSettings.punchAfterShiftMinutes;
    }
    if (oldSettings.dayStartTime != newSettings.dayStartTime) {
      diff['day_start_time'] = newSettings.dayStartTime;
    }

    return diff;
  }

  // ── Per-location punch windows ──────────────────────────────────────────────

  Future<void> fetchLocationPunchWindows() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) {
      _clearLocations();
      notifyListeners();
      return;
    }

    _locationsStatus = DataUiStatus.loading;
    _locationsError = null;
    notifyListeners();

    try {
      final rows = await _repository.fetchLocationPunchWindows(
        companyId: companyId,
      );
      // The company may have been switched while this was in flight.
      if (companyId != _selectedCompanyId) return;
      _locationRows = rows;
      _locationsStatus = rows.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (companyId != _selectedCompanyId) return;
      _locationRows = const [];
      _locationsStatus = DataUiStatus.error;
      _locationsError = e.message ?? 'Failed to load location punch windows';
    } catch (_) {
      if (companyId != _selectedCompanyId) return;
      _locationRows = const [];
      _locationsStatus = DataUiStatus.error;
      _locationsError =
          'Network error. Please check your connection and try again.';
    }
    notifyListeners();
  }

  /// Creates the override for [row]'s location, or updates the one it has.
  Future<bool> saveLocationPunchWindow(
    LocationPunchWindowRow row, {
    required int? before,
    required int? after,
    required String dayStartTime,
  }) async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return false;

    final body = {
      'punch_before_shift_minutes': before,
      'punch_after_shift_minutes': after,
      'day_start_time': dayStartTime,
    };

    _locationSaving = true;
    notifyListeners();

    bool success = false;
    try {
      final existing = row.override;
      if (existing == null) {
        await _repository.createLocationPunchWindow({
          ...body,
          'company': companyId,
          'location': row.locationId,
        });
      } else {
        await _repository.updateLocationPunchWindow(existing.id, body);
      }
      CustomToast.showToast(
        'Location punch window saved. Attendance is being recalculated.',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to save the location punch window',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }

    _locationSaving = false;
    await fetchLocationPunchWindows();
    return success;
  }

  Future<bool> removeLocationPunchWindow(LocationPunchWindowRow row) async {
    final existing = row.override;
    if (existing == null) return false;

    _locationSaving = true;
    notifyListeners();

    bool success = false;
    try {
      await _repository.deleteLocationPunchWindow(existing.id);
      CustomToast.showToast(
        'Override removed. The location now uses the company punch window.',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to remove the override',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }

    _locationSaving = false;
    await fetchLocationPunchWindows();
    return success;
  }
}
