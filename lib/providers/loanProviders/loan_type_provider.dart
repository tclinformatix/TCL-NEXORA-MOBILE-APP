import 'package:dio/dio.dart' show CancelToken;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/loan/loan_type_models.dart';
import '../../models/permission_models.dart';
import '../../models/salary/salary_type_common_models.dart';
import '../../repositories/loanRepositories/loan_type_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../../routes/navigation_restorable.dart';
import '../common/paged_list.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// Loan Types' list. Edit and delete live on the details page, so this only
/// checks what the list itself offers: view, create and the two audit trails.
/// The filters are the company, repayment type, limit type, interest method,
/// whether several loans of the type are allowed, and whether it is active.
class LoanTypeProvider extends SafeChangeNotifier implements NavigationRestorable {
  final LoanTypeRepository _repository;

  LoanTypeProvider({required LoanTypeRepository repository})
    : _repository = repository;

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
          PermissionCheckRequest(PermissionFeature.loanTypes, action),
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
  List<SalaryTypeChoice> _repaymentTypes = defaultLoanRepaymentTypes;
  List<SalaryTypeChoice> _limitTypes = defaultLoanLimitTypes;
  List<SalaryTypeChoice> _interestMethods = defaultLoanInterestMethods;
  int? _selectedCompanyId;
  String? _selectedRepaymentType;
  String? _selectedLimitType;
  String? _selectedInterestMethod;
  bool? _selectedAllowMultiple;
  bool? _selectedStatus;
  String? _searchQuery;

  List<SalaryTypeCompanyModel> get filterCompanies => _companies;
  List<SalaryTypeChoice> get repaymentTypes => _repaymentTypes;
  List<SalaryTypeChoice> get limitTypes => _limitTypes;
  List<SalaryTypeChoice> get interestMethods => _interestMethods;
  int? get selectedCompanyId => _selectedCompanyId;
  String? get selectedRepaymentType => _selectedRepaymentType;
  String? get selectedLimitType => _selectedLimitType;
  String? get selectedInterestMethod => _selectedInterestMethod;
  bool? get selectedAllowMultiple => _selectedAllowMultiple;
  bool? get selectedStatus => _selectedStatus;

  SalaryTypeCompanyModel? get selectedCompany {
    final id = _selectedCompanyId;
    if (id == null) return null;
    for (final c in _companies) {
      if (c.id == id) return c;
    }
    return null;
  }

  List<SalaryTypeFlagOption> get multipleOptions => const [
    SalaryTypeFlagOption(true, 'Multiple Allowed'),
    SalaryTypeFlagOption(false, 'Single Only'),
  ];

  List<SalaryTypeFlagOption> get statusOptions => const [
    SalaryTypeFlagOption(true, 'Active'),
    SalaryTypeFlagOption(false, 'Inactive'),
  ];

  /// Whether the list is narrowed by anything but the company.
  bool get hasActiveFilters =>
      _selectedRepaymentType != null ||
      _selectedLimitType != null ||
      _selectedInterestMethod != null ||
      _selectedAllowMultiple != null ||
      _selectedStatus != null ||
      _searchQuery != null;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedRepaymentType != null ? 1 : 0) +
      (_selectedLimitType != null ? 1 : 0) +
      (_selectedInterestMethod != null ? 1 : 0) +
      (_selectedAllowMultiple != null ? 1 : 0) +
      (_selectedStatus != null ? 1 : 0);

  // ── List data ─────────────────────────────────────────────────────────────

  late final list = PagedList<LoanTypeModel>(
    fetch: _fetchPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load loan types',
  );

  List<LoanTypeModel> get loanTypes => list.items;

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
      if (utils.repaymentTypes.isNotEmpty) {
        _repaymentTypes = utils.repaymentTypes;
      }
      if (utils.limitTypes.isNotEmpty) _limitTypes = utils.limitTypes;
      if (utils.interestMethods.isNotEmpty) {
        _interestMethods = utils.interestMethods;
      }

      if (_companies.isNotEmpty &&
          !_companies.any((c) => c.id == _selectedCompanyId)) {
        _selectedCompanyId = _companies.first.id;
      }

      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();

      if (_selectedCompanyId != null) {
        await fetchLoanTypes();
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
      await fetchLoanTypes();
    } else {
      list.reset();
      notifyListeners();
    }
  }

  Future<void> selectRepaymentType(String? value) async {
    if (value == _selectedRepaymentType) return;
    _selectedRepaymentType = value;
    notifyListeners();
    await fetchLoanTypes();
  }

  Future<void> selectLimitType(String? value) async {
    if (value == _selectedLimitType) return;
    _selectedLimitType = value;
    notifyListeners();
    await fetchLoanTypes();
  }

  Future<void> selectInterestMethod(String? value) async {
    if (value == _selectedInterestMethod) return;
    _selectedInterestMethod = value;
    notifyListeners();
    await fetchLoanTypes();
  }

  Future<void> selectAllowMultiple(bool? value) async {
    if (value == _selectedAllowMultiple) return;
    _selectedAllowMultiple = value;
    notifyListeners();
    await fetchLoanTypes();
  }

  Future<void> selectStatus(bool? value) async {
    if (value == _selectedStatus) return;
    _selectedStatus = value;
    notifyListeners();
    await fetchLoanTypes();
  }

  /// Clears every filter and the search, back to the first company.
  Future<void> resetFilters() async {
    _selectedRepaymentType = null;
    _selectedLimitType = null;
    _selectedInterestMethod = null;
    _selectedAllowMultiple = null;
    _selectedStatus = null;
    _searchQuery = null;
    _selectedCompanyId = _companies.firstOrNull?.id;
    clearHistoryById();
    notifyListeners();

    if (_selectedCompanyId != null) {
      await fetchLoanTypes();
    }
  }

  // ── Search ────────────────────────────────────────────────────────────────

  Future<void> handleSearch(String query) async {
    final next = query.isEmpty ? null : query;
    if (next == _searchQuery) return;
    _searchQuery = next;
    await fetchLoanTypes();
  }

  Future<void> clearSearch() => handleSearch('');

  // ── Pagination ────────────────────────────────────────────────────────────

  // ── List ──────────────────────────────────────────────────────────────────

  /// Reads the list from the start, with the filters in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetchLoanTypes({bool silent = false}) async {
    if (_selectedCompanyId == null) return;
    await list.refresh(silent: silent);
  }

  Future<PageResult<LoanTypeModel>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final response = await _repository.fetchLoanTypes(
      companyId: _selectedCompanyId!,
      repaymentType: _selectedRepaymentType,
      limitType: _selectedLimitType,
      interestMethod: _selectedInterestMethod,
      allowMultiple: _selectedAllowMultiple,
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
    return fetchLoanTypes(silent: true);
  }

  // ── Create ────────────────────────────────────────────────────────────────

  /// The new record is the newest, so the list goes back to its first page to
  /// show it.
  Future<bool> createLoanType(Map<String, dynamic> data) async {
    bool success = false;
    try {
      await _repository.createLoanType(data);
      CustomToast.showToast(
        'Loan type created successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to create loan type',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    if (success) await fetchLoanTypes();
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
      'repaymentType': _selectedRepaymentType,
      'limitType': _selectedLimitType,
      'interestMethod': _selectedInterestMethod,
      'allowMultiple': _selectedAllowMultiple,
      'status': _selectedStatus,
      'search': _searchQuery,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as int?;
    _selectedRepaymentType = state['repaymentType'] as String?;
    _selectedLimitType = state['limitType'] as String?;
    _selectedInterestMethod = state['interestMethod'] as String?;
    _selectedAllowMultiple = state['allowMultiple'] as bool?;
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
    _repaymentTypes = defaultLoanRepaymentTypes;
    _limitTypes = defaultLoanLimitTypes;
    _interestMethods = defaultLoanInterestMethods;
    _selectedCompanyId = null;
    _selectedRepaymentType = null;
    _selectedLimitType = null;
    _selectedInterestMethod = null;
    _selectedAllowMultiple = null;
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
