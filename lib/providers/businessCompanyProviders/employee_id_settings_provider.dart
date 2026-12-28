import 'package:dio/dio.dart' show CancelToken;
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
import '../../routes/navigation_restorable.dart';
import '../common/paged_list.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The employee ID settings list: scoped to one company (a company has at most
/// one record), with search, an ID format and a status filter, paging,
/// create and per-record history. Editing and deleting live on the details page
/// ([EmployeeIdSettingsDetailsProvider]).
class EmployeeIdSettingsProvider extends SafeChangeNotifier
    implements NavigationRestorable {
  final EmployeeIdSettingsRepository _repository;

  EmployeeIdSettingsProvider({required EmployeeIdSettingsRepository repository})
    : _repository = repository;

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  // ── Permissions ───────────────────────────────────────────────────────────

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;
  bool _hasGeneratePermission = false;
  bool _hasAuditViewPermission = false;
  bool _hasAuditViewModelPermission = false;

  /// `loading` until the (forced) permission check has answered, so the screen
  /// shows a spinner instead of flashing the no-permission view.
  DataUiStatus get permissionStatus => _permissionStatus;
  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;

  /// Generating an ID is gated by the web on `generate`; the API itself lets
  /// anyone with `view` do it. Previewing and analyzing need only `view`.
  bool get hasGeneratePermission => _hasGeneratePermission;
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
        for (final action in [
          PermissionAction.view,
          PermissionAction.create,
          PermissionAction.generate,
          PermissionAction.auditView,
          PermissionAction.auditViewModel,
        ])
          PermissionCheckRequest(PermissionFeature.employeeIdSettings, action),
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
        case PermissionAction.generate:
          _hasGeneratePermission = result.allowed;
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
  DataUiStatus _historyByIdStatus = DataUiStatus.initial;

  String? _utilsError;
  String? _historyByIdError;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get listStatus => list.status;
  DataUiStatus get historyByIdStatus => _historyByIdStatus;

  String? get utilsError => _utilsError;
  String? get listError => list.error;
  String? get historyByIdError => _historyByIdError;

  // ── Company scope and filters ─────────────────────────────────────────────

  List<EmployeeIdCompany> _companies = const [];
  List<EmployeeIdChoice> _idFormats = const [];
  List<EmployeeIdChoice> _paddingTypes = const [];
  List<EmployeeIdChoice> _caseFormats = const [];
  int? _selectedCompanyId;
  String? _selectedIdFormat;
  bool? _selectedIsActive;
  String? _searchQuery;

  List<EmployeeIdCompany> get companies => _companies;
  List<EmployeeIdChoice> get idFormats => _idFormats;
  List<EmployeeIdChoice> get paddingTypes => _paddingTypes;
  List<EmployeeIdChoice> get caseFormats => _caseFormats;
  int? get selectedCompanyId => _selectedCompanyId;

  /// The company the list is scoped to (shown as the app bar's subtitle).
  EmployeeIdCompany? get selectedCompany =>
      _companies.where((c) => c.id == _selectedCompanyId).firstOrNull;
  String? get selectedIdFormat => _selectedIdFormat;
  bool? get selectedIsActive => _selectedIsActive;

  /// What the list is narrowed by; the company is the scope, not a filter, so
  /// it is not counted.
  bool get hasActiveFilters =>
      _selectedIdFormat != null ||
      _selectedIsActive != null ||
      _searchQuery != null;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedIdFormat != null ? 1 : 0) + (_selectedIsActive != null ? 1 : 0);

  // ── Utils ─────────────────────────────────────────────────────────────────

  /// The companies and choice lists. The list needs a company, so the first one
  /// is selected when none is yet; the screen then fetches the list. A failure
  /// here leaves the list unscoped, which is its error state.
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
      _idFormats = utils.idFormats;
      _paddingTypes = utils.paddingTypes;
      _caseFormats = utils.caseFormats;
      if (_selectedCompanyId == null ||
          !_companies.any((c) => c.id == _selectedCompanyId)) {
        _selectedCompanyId = _companies.firstOrNull?.id;
      }
      if (_selectedIdFormat != null &&
          !_idFormats.any((f) => f.value == _selectedIdFormat)) {
        _selectedIdFormat = null;
      }
      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load employee ID settings filters';
      notifyListeners();
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = _networkError;
      notifyListeners();
    }
  }

  Future<void> selectCompany(int? id) async {
    if (id == null || id == _selectedCompanyId) return;
    _selectedCompanyId = id;
    clearHistoryById();
    notifyListeners();
    await fetchSettings();
  }

  Future<void> selectIdFormat(String? value) async {
    final next = (value == null || value.isEmpty) ? null : value;
    if (next == _selectedIdFormat) return;
    _selectedIdFormat = next;
    notifyListeners();
    await fetchSettings();
  }

  /// [value] is the filter's stored text: `'true'`, `'false'` or empty for all.
  Future<void> selectStatus(String? value) async {
    final next = switch (value) {
      'true' => true,
      'false' => false,
      _ => null,
    };
    if (next == _selectedIsActive) return;
    _selectedIsActive = next;
    notifyListeners();
    await fetchSettings();
  }

  /// Clears the filters and the search; the company stays.
  Future<void> resetFilters() async {
    _selectedIdFormat = null;
    _selectedIsActive = null;
    _searchQuery = null;
    clearHistoryById();
    notifyListeners();
    await fetchSettings();
  }

  // ── Search ────────────────────────────────────────────────────────────────

  Future<void> handleSearch(String query) async {
    final next = query.isEmpty ? null : query;
    if (next == _searchQuery) return;
    _searchQuery = next;
    await fetchSettings();
  }

  Future<void> clearSearch() => handleSearch('');

  // ── List data ─────────────────────────────────────────────────────────────

  late final list = PagedList<EmployeeIdSettingsListItem>(
    fetch: _fetchPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load employee ID settings',
  );

  List<EmployeeIdSettingsListItem> get settings => list.items;

  /// Reads the list from the start, with the filters in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetchSettings({bool silent = false}) async {
    if (_selectedCompanyId == null) return;
    await list.refresh(silent: silent);
  }

  Future<PageResult<EmployeeIdSettingsListItem>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final response = await _repository.fetchSettings(
      companyId: _selectedCompanyId!,
      idFormat: _selectedIdFormat,
      isActive: _selectedIsActive,
      search: _searchQuery,
      page: page,
      pageSize: pageSize,
      cancelToken: cancel,
    );
    return (
      items: response.results,
      count: response.count,
      totalPages: response.totalPages,
    );
  }

  /// Reads the loaded rows again and keeps the place on screen. The details
  /// provider shares no state with this one, so its screen calls this after a
  /// change there.
  Future<void> refreshList() {
    return fetchSettings(silent: true);
  }

  // ── Create ────────────────────────────────────────────────────────────────

  /// The list then shows the company the settings were made for (the form may
  /// pick another company than the list's), on its first page.
  Future<bool> createSettings(EmployeeIdSettingsFormData data) async {
    EmployeeIdSettingsDetailModel? created;
    try {
      created = await _repository.createSettings(data);
      CustomToast.showToast(
        'Employee ID settings created successfully',
        type: ToastType.success,
      );
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to create employee ID settings',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    if (created == null) return false;

    final companyId = created.companyId;
    if (_companies.any((c) => c.id == companyId)) {
      _selectedCompanyId = companyId;
    }
    await fetchSettings();
    return true;
  }

  // ── History ───────────────────────────────────────────────────────────────

  AuditHistoryByIdResponse<EmployeeIdSettingsHistoryByIdData>? _historyById;
  int? _lastHistoryByIdId;

  AuditHistoryByIdResponse<EmployeeIdSettingsHistoryByIdData>?
  get historyById => _historyById;

  Future<void> fetchHistoryById({required int id, bool force = false}) async {
    if (!force &&
        (_historyByIdStatus == DataUiStatus.loading ||
            ((_historyByIdStatus == DataUiStatus.loaded ||
                    _historyByIdStatus == DataUiStatus.empty) &&
                _lastHistoryByIdId == id))) {
      return;
    }

    _lastHistoryByIdId = id;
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
      _historyByIdError = _networkError;
      notifyListeners();
    }
  }

  void clearHistoryById() {
    _historyById = null;
    _historyByIdStatus = DataUiStatus.initial;
    _historyByIdError = null;
    _lastHistoryByIdId = null;
  }

  // ── Back navigation ───────────────────────────────────────────────────────

  @override
  Map<String, Object?>? captureNavigationState() {
    return {
      'company': _selectedCompanyId,
      'idFormat': _selectedIdFormat,
      'isActive': _selectedIsActive,
      'search': _searchQuery,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as int?;
    _selectedIdFormat = state['idFormat'] as String?;
    _selectedIsActive = state['isActive'] as bool?;
    _searchQuery = state['search'] as String?;
    notifyListeners();
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetDataAndState() {
    _permissionStatus = DataUiStatus.initial;
    _utilsStatus = DataUiStatus.initial;
    _historyByIdStatus = DataUiStatus.initial;
    _utilsError = null;
    _historyByIdError = null;

    _companies = const [];
    _idFormats = const [];
    _paddingTypes = const [];
    _caseFormats = const [];
    _selectedCompanyId = null;
    _selectedIdFormat = null;
    _selectedIsActive = null;
    _searchQuery = null;

    list.reset();

    _historyById = null;
    _lastHistoryByIdId = null;

    _hasViewPermission = false;
    _hasCreatePermission = false;
    _hasGeneratePermission = false;
    _hasAuditViewPermission = false;
    _hasAuditViewModelPermission = false;

    notifyListeners();
  }
}
