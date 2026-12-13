import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/payroll/attendance_pay_rule_models.dart';
import '../../models/payroll/payroll_settings_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/payrollRepositories/attendance_pay_rule_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import '../permissions_provider.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The Attendance Pay Rules list: what a day of each attendance status is
/// worth. Gated on the same `payroll-settings` feature as the settings page.
///
/// The endpoint returns a company's whole rule set in one response (a narrower
/// rule only reads correctly next to the one it overrides), so there is no
/// pagination; search is still the server's.
class AttendancePayRuleProvider extends SafeChangeNotifier {
  final AttendancePayRuleRepository _repository;

  AttendancePayRuleProvider({required AttendancePayRuleRepository repository})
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

  // ── Statuses / errors ─────────────────────────────────────────────────────

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  DataUiStatus _listStatus = DataUiStatus.initial;
  DataUiStatus _historyByIdStatus = DataUiStatus.initial;

  String? _utilsError;
  String? _listError;
  String? _historyByIdError;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get listStatus => _listStatus;
  DataUiStatus get historyByIdStatus => _historyByIdStatus;

  String? get utilsError => _utilsError;
  String? get listError => _listError;
  String? get historyByIdError => _historyByIdError;

  // ── Filters ───────────────────────────────────────────────────────────────

  AttendancePayRuleUtils _utils = const AttendancePayRuleUtils();
  int? _selectedCompanyId;
  String? _selectedStatus;
  int? _selectedLocationId;
  int? _selectedDepartmentId;
  bool? _selectedActive;
  String? _searchQuery;

  List<PayrollSettingsCompanyModel> get filterCompanies => _utils.companies;
  Map<String, String> get statusChoices => _utils.statusChoices;
  Map<String, String> get modeChoices => _utils.modeChoices;

  int? get selectedCompanyId => _selectedCompanyId;
  String? get selectedStatus => _selectedStatus;
  int? get selectedLocationId => _selectedLocationId;
  int? get selectedDepartmentId => _selectedDepartmentId;
  bool? get selectedActive => _selectedActive;

  PayrollSettingsCompanyModel? get selectedCompany {
    final id = _selectedCompanyId;
    if (id == null) return null;
    for (final c in _utils.companies) {
      if (c.id == id) return c;
    }
    return null;
  }

  List<AttendancePayRuleActiveOption> get activeOptions => const [
    AttendancePayRuleActiveOption(true, 'Active'),
    AttendancePayRuleActiveOption(false, 'Inactive'),
  ];

  /// Whether the list is narrowed by anything but the company.
  bool get hasActiveFilters =>
      _selectedStatus != null ||
      _selectedLocationId != null ||
      _selectedDepartmentId != null ||
      _selectedActive != null ||
      _searchQuery != null;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedStatus != null ? 1 : 0) +
      (_selectedLocationId != null ? 1 : 0) +
      (_selectedDepartmentId != null ? 1 : 0) +
      (_selectedActive != null ? 1 : 0);

  // ── Scope pickers ─────────────────────────────────────────────────────────
  //
  // Locations and departments are searched on the server (20 a page — a
  // company can have hundreds of departments), by the filter drawer and by the
  // form alike. The two filters are independent: a department list is not
  // narrowed by the chosen location.

  final PagedOptionList<AttendancePayRuleScopeOption> locationOptions =
      PagedOptionList<AttendancePayRuleScopeOption>();
  final PagedOptionList<AttendancePayRuleScopeOption> departmentOptions =
      PagedOptionList<AttendancePayRuleScopeOption>();

  /// Loads page one of both pickers for the selected company in a single
  /// utils call, dropping whatever search they held.
  Future<void> loadScopeOptions() async {
    final companyId = _selectedCompanyId;
    locationOptions.reset();
    departmentOptions.reset();
    if (companyId == null) {
      notifyListeners();
      return;
    }
    notifyListeners();

    try {
      final result = await _repository.fetchScopeOptions(
        companyId: companyId,
        locations: true,
        departments: true,
      );
      if (companyId != _selectedCompanyId) return;
      locationOptions.setPage(result.locations);
      departmentOptions.setPage(result.departments);
    } catch (_) {
      // The pickers stay empty; searching them retries.
    }
    notifyListeners();
  }

  Future<void> searchLocations(String query) {
    final companyId = _selectedCompanyId;
    if (companyId == null) return Future.value();
    return locationOptions.search(
      query,
      (search, pageParams) => _repository.fetchLocationOptions(
        companyId: companyId,
        search: search,
        pageParams: pageParams,
      ),
      notifyListeners,
    );
  }

  Future<void> loadMoreLocations() {
    final companyId = _selectedCompanyId;
    if (companyId == null) return Future.value();
    return locationOptions.loadMore(
      (search, pageParams) => _repository.fetchLocationOptions(
        companyId: companyId,
        search: search,
        pageParams: pageParams,
      ),
      notifyListeners,
    );
  }

  Future<void> searchDepartments(String query) {
    final companyId = _selectedCompanyId;
    if (companyId == null) return Future.value();
    return departmentOptions.search(
      query,
      (search, pageParams) => _repository.fetchDepartmentOptions(
        companyId: companyId,
        search: search,
        pageParams: pageParams,
      ),
      notifyListeners,
    );
  }

  Future<void> loadMoreDepartments() {
    final companyId = _selectedCompanyId;
    if (companyId == null) return Future.value();
    return departmentOptions.loadMore(
      (search, pageParams) => _repository.fetchDepartmentOptions(
        companyId: companyId,
        search: search,
        pageParams: pageParams,
      ),
      notifyListeners,
    );
  }

  // ── List data ─────────────────────────────────────────────────────────────

  List<AttendancePayRuleModel> _rules = const [];

  /// Bumped per list request (and on reset): only the latest one may land, so
  /// a slow answer to an earlier filter can never overwrite a newer one.
  int _listToken = 0;

  List<AttendancePayRuleModel> get rules => _rules;

  // ── History ───────────────────────────────────────────────────────────────

  AuditHistoryByIdResponse<AttendancePayRuleHistoryByIdData>? _historyById;
  int? _lastHistoryByIdId;

  AuditHistoryByIdResponse<AttendancePayRuleHistoryByIdData>? get historyById =>
      _historyById;

  void resetDataAndState() {
    _listToken++;
    _permissionStatus = DataUiStatus.initial;
    _utilsStatus = DataUiStatus.initial;
    _listStatus = DataUiStatus.initial;
    _historyByIdStatus = DataUiStatus.initial;
    _utilsError = null;
    _listError = null;
    _historyByIdError = null;
    _utils = const AttendancePayRuleUtils();
    _selectedCompanyId = null;
    _selectedStatus = null;
    _selectedLocationId = null;
    _selectedDepartmentId = null;
    _selectedActive = null;
    _searchQuery = null;
    locationOptions.reset();
    departmentOptions.reset();
    _rules = const [];
    _historyById = null;
    _lastHistoryByIdId = null;
    _hasViewPermission = false;
    _hasCreatePermission = false;
    _hasUpdatePermission = false;
    _hasDeletePermission = false;
    _hasAuditViewPermission = false;
    _hasAuditViewModelPermission = false;
    notifyListeners();
  }

  // ── Utils / company ───────────────────────────────────────────────────────

  /// [preferredCompanyId] is the company the Payroll Settings screen was on
  /// (the web carries it in `?company=`); used when the user can see it.
  Future<void> fetchUtils({bool force = false, int? preferredCompanyId}) async {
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
        final preferred = _utils.companies.where(
          (c) => c.id == preferredCompanyId,
        );
        _selectedCompanyId = preferred.isNotEmpty
            ? preferred.first.id
            : _utils.companies.first.id;
      }

      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();

      if (_selectedCompanyId != null) {
        await Future.wait([fetchRules(), loadScopeOptions()]);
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

  /// A new company empties the location and department filters (they belong
  /// to the old company); status, active and search carry over.
  Future<void> selectCompany(int? id) async {
    if (id == _selectedCompanyId) return;

    _selectedCompanyId = id;
    _selectedLocationId = null;
    _selectedDepartmentId = null;
    clearHistoryById();
    notifyListeners();

    if (id != null) {
      await Future.wait([fetchRules(), loadScopeOptions()]);
    } else {
      _listToken++;
      _rules = const [];
      _listStatus = DataUiStatus.initial;
      notifyListeners();
    }
  }

  Future<void> selectStatus(String? value) async {
    final next = (value == null || value.isEmpty) ? null : value;
    if (next == _selectedStatus) return;
    _selectedStatus = next;
    notifyListeners();
    await fetchRules();
  }

  Future<void> selectLocation(int? id) async {
    if (id == _selectedLocationId) return;
    _selectedLocationId = id;
    notifyListeners();
    await fetchRules();
  }

  Future<void> selectDepartment(int? id) async {
    if (id == _selectedDepartmentId) return;
    _selectedDepartmentId = id;
    notifyListeners();
    await fetchRules();
  }

  Future<void> selectActive(bool? value) async {
    if (value == _selectedActive) return;
    _selectedActive = value;
    notifyListeners();
    await fetchRules();
  }

  /// Clears every filter and the search, back to the first company.
  Future<void> resetFilters() async {
    _selectedStatus = null;
    _selectedLocationId = null;
    _selectedDepartmentId = null;
    _selectedActive = null;
    _searchQuery = null;
    _selectedCompanyId = _utils.companies.firstOrNull?.id;
    clearHistoryById();
    notifyListeners();

    if (_selectedCompanyId != null) {
      await Future.wait([fetchRules(), loadScopeOptions()]);
    }
  }

  Future<void> handleSearch(String query) async {
    final trimmed = query.trim();
    final next = trimmed.isEmpty ? null : trimmed;
    if (next == _searchQuery) return;
    _searchQuery = next;
    await fetchRules();
  }

  Future<void> clearSearch() => handleSearch('');

  // ── Rules ─────────────────────────────────────────────────────────────────

  Future<void> fetchRules() async {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;

    final token = ++_listToken;
    _listStatus = DataUiStatus.loading;
    _listError = null;
    notifyListeners();

    try {
      final rules = await _repository.fetchRules(
        companyId: companyId,
        status: _selectedStatus,
        locationId: _selectedLocationId,
        departmentId: _selectedDepartmentId,
        isActive: _selectedActive,
        search: _searchQuery,
      );
      if (token != _listToken) return;
      _rules = rules;
      _listStatus = rules.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (token != _listToken) return;
      _rules = const [];
      _listStatus = DataUiStatus.error;
      _listError = e.message ?? 'Failed to load attendance pay rules';
    } catch (_) {
      if (token != _listToken) return;
      _rules = const [];
      _listStatus = DataUiStatus.error;
      _listError = _networkError;
    }
    notifyListeners();
  }

  /// [body] carries `company`; the list follows the company the rule was made
  /// for. Toasts either way; re-fetches so the list shows what the server holds.
  Future<bool> createRule(Map<String, dynamic> body) async {
    var success = false;
    try {
      await _repository.createRule(body);
      CustomToast.showToast(
        'Attendance pay rule created successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to create the attendance pay rule',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }

    if (success) await fetchRules();
    return success;
  }

  Future<bool> updateRule(int id, Map<String, dynamic> body) async {
    var success = false;
    try {
      await _repository.updateRule(id.toString(), body);
      CustomToast.showToast(
        'Attendance pay rule updated successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to update the attendance pay rule',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }

    if (success) await fetchRules();
    return success;
  }

  Future<bool> deleteRule(int id) async {
    var success = false;
    try {
      final message = await _repository.deleteRule(id.toString());
      CustomToast.showToast(
        message ?? 'Attendance pay rule deleted successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to delete the attendance pay rule',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }

    if (success) await fetchRules();
    return success;
  }

  // ── History ───────────────────────────────────────────────────────────────

  Future<void> fetchHistoryById({required int id, bool force = false}) async {
    if (!force &&
        (_historyByIdStatus == DataUiStatus.loading ||
            (_historyByIdStatus == DataUiStatus.loaded &&
                _lastHistoryByIdId == id))) {
      return;
    }

    _lastHistoryByIdId = id;
    _historyByIdStatus = DataUiStatus.loading;
    _historyByIdError = null;
    notifyListeners();

    try {
      final result = await _repository.fetchHistoryById(id.toString());
      if (_lastHistoryByIdId != id) return;
      _historyById = result;
      _historyByIdStatus = result.history.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (_lastHistoryByIdId != id) return;
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError = e.message ?? 'Failed to load history';
    } catch (_) {
      if (_lastHistoryByIdId != id) return;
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
    _lastHistoryByIdId = null;
  }
}
