import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../models/salary/salary_deduction_type_models.dart';
import '../../models/salary/salary_type_common_models.dart';
import '../../repositories/salaryRepositories/salary_deduction_type_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/pagination_utils.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../../routes/navigation_restorable.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The list screen's state. Edit and delete live on the details page, so this
/// only checks what the list itself offers: view, create and the two audit
/// trails.
class SalaryDeductionTypeProvider extends SafeChangeNotifier
    implements NavigationRestorable {
  final SalaryDeductionTypeRepository _repository;

  SalaryDeductionTypeProvider({
    required SalaryDeductionTypeRepository repository,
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
          PermissionCheckRequest(PermissionFeature.salaryDeductionType, action),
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

  List<SalaryTypeCompanyModel> _companies = const [];
  List<SalaryTypeChoice> _calculationTypes = defaultDeductionCalculationTypes;
  List<SalaryTypeChoice> _categories = defaultDeductionCategories;
  int? _selectedCompanyId;
  String? _selectedCategory;
  String? _selectedCalculationType;
  bool? _selectedMandatory;
  bool? _selectedStatus;
  String? _searchQuery;

  List<SalaryTypeCompanyModel> get filterCompanies => _companies;
  List<SalaryTypeChoice> get calculationTypes => _calculationTypes;
  List<SalaryTypeChoice> get categories => _categories;
  int? get selectedCompanyId => _selectedCompanyId;
  String? get selectedCategory => _selectedCategory;
  String? get selectedCalculationType => _selectedCalculationType;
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
      _selectedCategory != null ||
      _selectedCalculationType != null ||
      _selectedMandatory != null ||
      _selectedStatus != null ||
      _searchQuery != null;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedCategory != null ? 1 : 0) +
      (_selectedCalculationType != null ? 1 : 0) +
      (_selectedMandatory != null ? 1 : 0) +
      (_selectedStatus != null ? 1 : 0);

  // ── List data ─────────────────────────────────────────────────────────────

  List<SalaryDeductionTypeModel> _deductionTypes = const [];
  int? _currentPage;
  int? _totalPages;
  int _pageSize = PaginationUtils.defaultPageSize;

  /// Bumped per list request (and on reset): only the latest one may land, so
  /// a slow answer to an earlier filter can never overwrite a newer one.
  int _listToken = 0;

  List<SalaryDeductionTypeModel> get deductionTypes => _deductionTypes;
  int? get currentPage => _currentPage;
  int? get totalPages => _totalPages;
  int get pageSize => _pageSize;

  bool get canGoPrevious => _currentPage != null && _currentPage! > 1;
  bool get canGoNext =>
      _currentPage != null &&
      _totalPages != null &&
      _currentPage! < _totalPages!;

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
      if (utils.categories.isNotEmpty) {
        _categories = utils.categories;
      }

      if (_companies.isNotEmpty &&
          !_companies.any((c) => c.id == _selectedCompanyId)) {
        _selectedCompanyId = _companies.first.id;
      }

      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();

      if (_selectedCompanyId != null) {
        await fetchDeductionTypes();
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
      await fetchDeductionTypes();
    } else {
      _listToken++;
      _deductionTypes = const [];
      _listStatus = DataUiStatus.initial;
      notifyListeners();
    }
  }

  Future<void> selectCategory(String? value) async {
    if (value == _selectedCategory) return;
    _selectedCategory = value;
    notifyListeners();
    await fetchDeductionTypes();
  }

  Future<void> selectCalculationType(String? value) async {
    if (value == _selectedCalculationType) return;
    _selectedCalculationType = value;
    notifyListeners();
    await fetchDeductionTypes();
  }

  Future<void> selectMandatory(bool? value) async {
    if (value == _selectedMandatory) return;
    _selectedMandatory = value;
    notifyListeners();
    await fetchDeductionTypes();
  }

  Future<void> selectStatus(bool? value) async {
    if (value == _selectedStatus) return;
    _selectedStatus = value;
    notifyListeners();
    await fetchDeductionTypes();
  }

  /// Clears every filter and the search, back to the first company.
  Future<void> resetFilters() async {
    _selectedCategory = null;
    _selectedCalculationType = null;
    _selectedMandatory = null;
    _selectedStatus = null;
    _searchQuery = null;
    _selectedCompanyId = _companies.firstOrNull?.id;
    clearHistoryById();
    notifyListeners();

    if (_selectedCompanyId != null) {
      await fetchDeductionTypes();
    }
  }

  // ── Search ────────────────────────────────────────────────────────────────

  Future<void> handleSearch(String query) async {
    final next = query.isEmpty ? null : query;
    if (next == _searchQuery) return;
    _searchQuery = next;
    await fetchDeductionTypes();
  }

  Future<void> clearSearch() => handleSearch('');

  // ── Pagination ────────────────────────────────────────────────────────────

  Future<void> goToFirstPage() async {
    if (_currentPage == 1) return;
    await fetchDeductionTypes(page: 1);
  }

  Future<void> goToPreviousPage() async {
    if (!canGoPrevious) return;
    await fetchDeductionTypes(page: _currentPage! - 1);
  }

  Future<void> goToNextPage() async {
    if (!canGoNext) return;
    await fetchDeductionTypes(page: _currentPage! + 1);
  }

  Future<void> goToLastPage() async {
    if (_currentPage == _totalPages) return;
    await fetchDeductionTypes(page: _totalPages);
  }

  Future<void> jumpToPage(int page) async {
    if (_totalPages == null || page < 1 || page > (_totalPages ?? 1)) return;
    await fetchDeductionTypes(page: page);
  }

  Future<void> changePageSize(int pageSize) async {
    if (_pageSize == pageSize) return;
    _pageSize = pageSize;
    notifyListeners();
    await fetchDeductionTypes(page: 1);
  }

  // ── List ──────────────────────────────────────────────────────────────────

  Future<void> fetchDeductionTypes({int? page}) async {
    final restoredPage = _takeRestoredPage();
    if (page == null && restoredPage != null && restoredPage != 1) {
      await fetchDeductionTypes(page: restoredPage);
      // The data may have shrunk since the page was left.
      if (_listStatus == DataUiStatus.error) await fetchDeductionTypes(page: 1);
      return;
    }
    final companyId = _selectedCompanyId;
    if (companyId == null) return;

    final token = ++_listToken;
    _listStatus = DataUiStatus.loading;
    _listError = null;
    notifyListeners();

    try {
      final response = await _repository.fetchDeductionTypes(
        companyId: companyId,
        category: _selectedCategory,
        calculationType: _selectedCalculationType,
        isMandatory: _selectedMandatory,
        isActive: _selectedStatus,
        search: _searchQuery,
        page: page,
        pageSize: _pageSize,
      );
      if (token != _listToken) return;
      _deductionTypes = response.results;
      _currentPage = response.currentPage;
      _totalPages = response.totalPages;
      _listStatus = response.results.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      if (token != _listToken) return;
      _listStatus = DataUiStatus.error;
      _listError = e.message ?? 'Failed to load salary deduction types';
      notifyListeners();
    } catch (_) {
      if (token != _listToken) return;
      _listStatus = DataUiStatus.error;
      _listError = _networkError;
      notifyListeners();
    }
  }

  /// Reloads the page the list is on after the details page changed a record.
  /// After a delete, a page that held only that row steps back one page (the
  /// backend answers 404 for a page past the end).
  Future<void> refreshList({bool afterDelete = false}) {
    final page = _currentPage ?? 1;
    final emptiesPage = afterDelete && _deductionTypes.length == 1 && page > 1;
    return fetchDeductionTypes(page: emptiesPage ? page - 1 : page);
  }

  // ── Create ────────────────────────────────────────────────────────────────

  /// The new record is the newest, so the list goes back to its first page to
  /// show it.
  Future<bool> createDeductionType(Map<String, dynamic> data) async {
    bool success = false;
    try {
      await _repository.createDeductionType(data);
      CustomToast.showToast(
        'Salary deduction type created successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to create salary deduction type',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    if (success) await fetchDeductionTypes(page: 1);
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

  /// The page the list was on, used once by the first list fetch after a
  /// restore (a page that no longer exists falls back to the first).
  int? _restoredPage;

  int? _takeRestoredPage() {
    final page = _restoredPage;
    _restoredPage = null;
    return page;
  }

  @override
  Map<String, Object?>? captureNavigationState() {
    return {
      'page': _currentPage ?? _restoredPage,
      'company': _selectedCompanyId,
      'category': _selectedCategory,
      'calculationType': _selectedCalculationType,
      'mandatory': _selectedMandatory,
      'status': _selectedStatus,
      'search': _searchQuery,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as int?;
    _selectedCategory = state['category'] as String?;
    _selectedCalculationType = state['calculationType'] as String?;
    _selectedMandatory = state['mandatory'] as bool?;
    _selectedStatus = state['status'] as bool?;
    _searchQuery = state['search'] as String?;
    _restoredPage = state['page'] as int?;
    notifyListeners();
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetDataAndState() {
    _restoredPage = null;
    _listToken++;

    _permissionStatus = DataUiStatus.initial;
    _utilsStatus = DataUiStatus.initial;
    _listStatus = DataUiStatus.initial;
    _historyByIdStatus = DataUiStatus.initial;
    _utilsError = null;
    _listError = null;
    _historyByIdError = null;

    _companies = const [];
    _calculationTypes = defaultDeductionCalculationTypes;
    _categories = defaultDeductionCategories;
    _selectedCompanyId = null;
    _selectedCategory = null;
    _selectedCalculationType = null;
    _selectedMandatory = null;
    _selectedStatus = null;
    _searchQuery = null;

    _deductionTypes = const [];
    _currentPage = null;
    _totalPages = null;

    _historyById = null;
    _lastHistoryByIdId = null;

    _hasViewPermission = false;
    _hasCreatePermission = false;
    _hasAuditViewPermission = false;
    _hasAuditViewModelPermission = false;

    notifyListeners();
  }
}
