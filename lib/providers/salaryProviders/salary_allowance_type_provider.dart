import 'package:dio/dio.dart' show CancelToken;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../models/salary/salary_allowance_type_models.dart';
import '../../models/salary/salary_type_common_models.dart';
import '../../repositories/salaryRepositories/salary_allowance_type_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../../routes/navigation_restorable.dart';
import '../common/paged_list.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The list screen's state. Edit and delete live on the details page, so this
/// only checks what the list itself offers: view, create and the two audit
/// trails.
class SalaryAllowanceTypeProvider extends SafeChangeNotifier
    implements NavigationRestorable {
  final SalaryAllowanceTypeRepository _repository;

  SalaryAllowanceTypeProvider({
    required SalaryAllowanceTypeRepository repository,
  }) : _repository = repository;

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  // ── Permissions ───────────────────────────────────────────────────────────

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;
  bool _hasAuditViewPermission = false;
  bool _hasAuditViewModelPermission = false;

  /// `loading` until the (forced) permission check has answered, so the screen
  /// shows a spinner instead of flashing the no-permission view.
  DataUiStatus get permissionStatus => _permissionStatus;
  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;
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
          PermissionAction.auditView,
          PermissionAction.auditViewModel,
        ])
          PermissionCheckRequest(PermissionFeature.salaryAllowanceType, action),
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

  // ── Filters ───────────────────────────────────────────────────────────────

  List<SalaryTypeCompanyModel> _companies = const [];
  List<SalaryTypeChoice> _calculationTypes = defaultAllowanceCalculationTypes;
  int? _selectedCompanyId;
  String? _selectedCalculationType;
  bool? _selectedTaxable;
  bool? _selectedMandatory;
  bool? _selectedStatus;
  String? _searchQuery;

  List<SalaryTypeCompanyModel> get filterCompanies => _companies;
  List<SalaryTypeChoice> get calculationTypes => _calculationTypes;
  int? get selectedCompanyId => _selectedCompanyId;
  String? get selectedCalculationType => _selectedCalculationType;
  bool? get selectedTaxable => _selectedTaxable;
  bool? get selectedMandatory => _selectedMandatory;
  bool? get selectedStatus => _selectedStatus;

  SalaryTypeCompanyModel? get selectedCompany {
    final id = _selectedCompanyId;
    if (id == null) return null;
    for (final c in _companies) {
      if (c.id == id) return c;
    }
    return null;
  }

  List<SalaryTypeFlagOption> get taxableOptions => const [
    SalaryTypeFlagOption(true, 'Taxable'),
    SalaryTypeFlagOption(false, 'Non-Taxable'),
  ];

  List<SalaryTypeFlagOption> get mandatoryOptions => const [
    SalaryTypeFlagOption(true, 'Mandatory'),
    SalaryTypeFlagOption(false, 'Optional'),
  ];

  List<SalaryTypeFlagOption> get statusOptions => const [
    SalaryTypeFlagOption(true, 'Active'),
    SalaryTypeFlagOption(false, 'Inactive'),
  ];

  /// Whether the list is narrowed by anything but the company.
  bool get hasActiveFilters =>
      _selectedCalculationType != null ||
      _selectedTaxable != null ||
      _selectedMandatory != null ||
      _selectedStatus != null ||
      _searchQuery != null;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedCalculationType != null ? 1 : 0) +
      (_selectedTaxable != null ? 1 : 0) +
      (_selectedMandatory != null ? 1 : 0) +
      (_selectedStatus != null ? 1 : 0);

  // ── List data ─────────────────────────────────────────────────────────────

  late final list = PagedList<SalaryAllowanceTypeModel>(
    fetch: _fetchPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load salary allowance types',
  );

  List<SalaryAllowanceTypeModel> get allowanceTypes => list.items;

  // ── History ───────────────────────────────────────────────────────────────

  AuditHistoryByIdResponse<SalaryTypeHistoryByIdData>? _historyById;
  int? _lastHistoryByIdId;

  AuditHistoryByIdResponse<SalaryTypeHistoryByIdData>? get historyById =>
      _historyById;

  // ── Utils / company selection ─────────────────────────────────────────────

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
      if (utils.calculationTypes.isNotEmpty) {
        _calculationTypes = utils.calculationTypes;
      }

      if (_companies.isNotEmpty &&
          !_companies.any((c) => c.id == _selectedCompanyId)) {
        _selectedCompanyId = _companies.first.id;
      }

      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();

      if (_selectedCompanyId != null) {
        await fetchAllowanceTypes();
      }
    } on ApiException catch (e) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load filters';
      notifyListeners();
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = _networkError;
      notifyListeners();
    }
  }

  Future<void> selectCompany(int? id) async {
    if (id == _selectedCompanyId) return;

    _selectedCompanyId = id;
    clearHistoryById();
    notifyListeners();

    if (id != null) {
      await fetchAllowanceTypes();
    } else {
      list.reset();
      notifyListeners();
    }
  }

  Future<void> selectCalculationType(String? value) async {
    if (value == _selectedCalculationType) return;
    _selectedCalculationType = value;
    notifyListeners();
    await fetchAllowanceTypes();
  }

  Future<void> selectTaxable(bool? value) async {
    if (value == _selectedTaxable) return;
    _selectedTaxable = value;
    notifyListeners();
    await fetchAllowanceTypes();
  }

  Future<void> selectMandatory(bool? value) async {
    if (value == _selectedMandatory) return;
    _selectedMandatory = value;
    notifyListeners();
    await fetchAllowanceTypes();
  }

  Future<void> selectStatus(bool? value) async {
    if (value == _selectedStatus) return;
    _selectedStatus = value;
    notifyListeners();
    await fetchAllowanceTypes();
  }

  /// Clears every filter and the search, back to the first company.
  Future<void> resetFilters() async {
    _selectedCalculationType = null;
    _selectedTaxable = null;
    _selectedMandatory = null;
    _selectedStatus = null;
    _searchQuery = null;
    _selectedCompanyId = _companies.firstOrNull?.id;
    clearHistoryById();
    notifyListeners();

    if (_selectedCompanyId != null) {
      await fetchAllowanceTypes();
    }
  }

  // ── Search ────────────────────────────────────────────────────────────────

  Future<void> handleSearch(String query) async {
    final next = query.isEmpty ? null : query;
    if (next == _searchQuery) return;
    _searchQuery = next;
    await fetchAllowanceTypes();
  }

  Future<void> clearSearch() => handleSearch('');

  // ── List ──────────────────────────────────────────────────────────────────

  /// Reads the list from the start, with the filters in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetchAllowanceTypes({bool silent = false}) async {
    if (_selectedCompanyId == null) return;
    await list.refresh(silent: silent);
  }

  Future<PageResult<SalaryAllowanceTypeModel>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final response = await _repository.fetchAllowanceTypes(
      companyId: _selectedCompanyId!,
      calculationType: _selectedCalculationType,
      isTaxable: _selectedTaxable,
      isMandatory: _selectedMandatory,
      isActive: _selectedStatus,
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
    return fetchAllowanceTypes(silent: true);
  }

  // ── Create ────────────────────────────────────────────────────────────────

  /// The new record is the newest, so the list goes back to its first page to
  /// show it.
  Future<bool> createAllowanceType(Map<String, dynamic> data) async {
    bool success = false;
    try {
      await _repository.createAllowanceType(data);
      CustomToast.showToast(
        'Salary allowance type created successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to create salary allowance type',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    if (success) await fetchAllowanceTypes();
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
      'calculationType': _selectedCalculationType,
      'taxable': _selectedTaxable,
      'mandatory': _selectedMandatory,
      'status': _selectedStatus,
      'search': _searchQuery,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as int?;
    _selectedCalculationType = state['calculationType'] as String?;
    _selectedTaxable = state['taxable'] as bool?;
    _selectedMandatory = state['mandatory'] as bool?;
    _selectedStatus = state['status'] as bool?;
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
    _calculationTypes = defaultAllowanceCalculationTypes;
    _selectedCompanyId = null;
    _selectedCalculationType = null;
    _selectedTaxable = null;
    _selectedMandatory = null;
    _selectedStatus = null;
    _searchQuery = null;

    list.reset();

    _historyById = null;
    _lastHistoryByIdId = null;

    _hasViewPermission = false;
    _hasCreatePermission = false;
    _hasAuditViewPermission = false;
    _hasAuditViewModelPermission = false;

    notifyListeners();
  }
}
