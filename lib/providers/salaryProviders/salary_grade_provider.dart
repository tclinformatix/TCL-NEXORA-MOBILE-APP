import 'package:dio/dio.dart' show CancelToken;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../models/salary/salary_grade_models.dart';
import '../../repositories/salaryRepositories/salary_grade_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../../routes/navigation_restorable.dart';
import '../common/paged_list.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

class SalaryGradeProvider extends SafeChangeNotifier
    implements NavigationRestorable {
  final SalaryGradeRepository _repository;

  SalaryGradeProvider({required SalaryGradeRepository repository})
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

  /// Also what Clone needs: the backend guards it with `create`.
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
        PermissionCheckRequest(
          PermissionFeature.salaryGrades,
          PermissionAction.view,
        ),
        PermissionCheckRequest(
          PermissionFeature.salaryGrades,
          PermissionAction.create,
        ),
        PermissionCheckRequest(
          PermissionFeature.salaryGrades,
          PermissionAction.update,
        ),
        PermissionCheckRequest(
          PermissionFeature.salaryGrades,
          PermissionAction.delete,
        ),
        PermissionCheckRequest(
          PermissionFeature.salaryGrades,
          PermissionAction.auditView,
        ),
        PermissionCheckRequest(
          PermissionFeature.salaryGrades,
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

  List<SalaryGradeCompanyModel> _companies = const [];
  int? _selectedCompanyId;
  bool? _selectedStatus;
  String _minSalary = '';
  String _maxSalary = '';
  String? _searchQuery;

  List<SalaryGradeCompanyModel> get filterCompanies => _companies;
  int? get selectedCompanyId => _selectedCompanyId;
  bool? get selectedStatus => _selectedStatus;
  String get minSalary => _minSalary;
  String get maxSalary => _maxSalary;

  SalaryGradeCompanyModel? get selectedCompany {
    final id = _selectedCompanyId;
    if (id == null) return null;
    for (final c in _companies) {
      if (c.id == id) return c;
    }
    return null;
  }

  List<SalaryGradeStatusOption> get statusOptions => const [
    SalaryGradeStatusOption(true, 'Active'),
    SalaryGradeStatusOption(false, 'Inactive'),
  ];

  /// Whether the list is narrowed by anything but the company.
  bool get hasActiveFilters =>
      _selectedStatus != null ||
      _minSalary.isNotEmpty ||
      _maxSalary.isNotEmpty ||
      _searchQuery != null;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedStatus != null ? 1 : 0) +
      (_minSalary.isNotEmpty ? 1 : 0) +
      (_maxSalary.isNotEmpty ? 1 : 0);

  // ── List data ─────────────────────────────────────────────────────────────

  late final list = PagedList<SalaryGradeModel>(
    fetch: _fetchPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load salary grades',
  );

  List<SalaryGradeModel> get salaryGrades => list.items;

  // ── History ───────────────────────────────────────────────────────────────

  AuditHistoryByIdResponse<SalaryGradeHistoryByIdData>? _historyById;
  int? _lastHistoryByIdId;

  AuditHistoryByIdResponse<SalaryGradeHistoryByIdData>? get historyById =>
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

      if (_companies.isNotEmpty &&
          !_companies.any((c) => c.id == _selectedCompanyId)) {
        _selectedCompanyId = _companies.first.id;
      }

      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();

      if (_selectedCompanyId != null) {
        await fetchSalaryGrades();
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

  Future<void> selectCompany(int? id) async {
    if (id == _selectedCompanyId) return;

    _selectedCompanyId = id;
    clearHistoryById();
    notifyListeners();

    if (id != null) {
      await fetchSalaryGrades();
    } else {
      list.reset();
      notifyListeners();
    }
  }

  Future<void> selectStatus(bool? value) async {
    if (value == _selectedStatus) return;
    _selectedStatus = value;
    notifyListeners();
    await fetchSalaryGrades();
  }

  /// Sets both bounds of the salary range filter at once (the drawer's two
  /// fields share one debounce). Blank clears a bound.
  Future<void> setSalaryRange({
    required String minSalary,
    required String maxSalary,
  }) async {
    final min = minSalary.trim();
    final max = maxSalary.trim();
    if (min == _minSalary && max == _maxSalary) return;
    _minSalary = min;
    _maxSalary = max;
    notifyListeners();
    await fetchSalaryGrades();
  }

  /// Clears every filter and the search, back to the first company.
  Future<void> resetFilters() async {
    _selectedStatus = null;
    _minSalary = '';
    _maxSalary = '';
    _searchQuery = null;
    _selectedCompanyId = _companies.firstOrNull?.id;
    clearHistoryById();
    notifyListeners();

    if (_selectedCompanyId != null) {
      await fetchSalaryGrades();
    }
  }

  // ── Search ────────────────────────────────────────────────────────────────

  Future<void> handleSearch(String query) async {
    final next = query.isEmpty ? null : query;
    if (next == _searchQuery) return;
    _searchQuery = next;
    await fetchSalaryGrades();
  }

  Future<void> clearSearch() => handleSearch('');

  // ── List ──────────────────────────────────────────────────────────────────

  /// Reads the list from the start, with the filters in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetchSalaryGrades({bool silent = false}) async {
    if (_selectedCompanyId == null) return;
    await list.refresh(silent: silent);
  }

  Future<PageResult<SalaryGradeModel>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final response = await _repository.fetchSalaryGrades(
      companyId: _selectedCompanyId!,
      isActive: _selectedStatus,
      minSalary: _minSalary,
      maxSalary: _maxSalary,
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

  // ── Create / update / clone / delete ──────────────────────────────────────

  Future<bool> createSalaryGrade(Map<String, dynamic> data) async {
    bool success = false;
    try {
      await _repository.createSalaryGrade(data);
      CustomToast.showToast(
        'Salary grade created successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to create salary grade',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    if (success) await fetchSalaryGrades();
    return success;
  }

  Future<bool> updateSalaryGrade(int id, Map<String, dynamic> data) async {
    bool success = false;
    try {
      await _repository.updateSalaryGrade(id, data);
      CustomToast.showToast(
        'Salary grade updated successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to update salary grade',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    if (success) await fetchSalaryGrades(silent: true);
    return success;
  }

  /// A straight copy in the same company; it is the newest record, so the list
  /// goes back to its first page to show it.
  Future<bool> cloneSalaryGrade(int id) async {
    bool success = false;
    try {
      await _repository.cloneSalaryGrade(id);
      CustomToast.showToast(
        'Salary grade cloned successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to clone salary grade',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    if (success) await fetchSalaryGrades(silent: true);
    return success;
  }

  Future<bool> deleteSalaryGrade(int id) async {
    bool success = false;
    try {
      await _repository.deleteSalaryGrade(id);
      CustomToast.showToast(
        'Salary grade deleted successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to delete salary grade',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    if (success) {
      await fetchSalaryGrades(silent: true);
    }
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
      'status': _selectedStatus,
      'minSalary': _minSalary,
      'maxSalary': _maxSalary,
      'search': _searchQuery,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as int?;
    _selectedStatus = state['status'] as bool?;
    _minSalary = (state['minSalary'] as String?) ?? '';
    _maxSalary = (state['maxSalary'] as String?) ?? '';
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
    _selectedCompanyId = null;
    _selectedStatus = null;
    _minSalary = '';
    _maxSalary = '';
    _searchQuery = null;

    list.reset();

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
}
