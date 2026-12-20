import 'package:dio/dio.dart' show CancelToken;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/leaveManagement/leave_policy_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/leaveManagementRepositories/leave_policy_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../../routes/navigation_restorable.dart';
import '../common/paged_list.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

class LeavePolicyProvider extends SafeChangeNotifier
    implements NavigationRestorable {
  final LeavePolicyRepository _repository;

  LeavePolicyProvider({required LeavePolicyRepository repository})
    : _repository = repository;

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;
  bool _hasDeletePermission = false;
  bool _hasAuditViewPermission = false;
  bool _hasAuditViewModelPermission = false;

  DataUiStatus get permissionStatus => _permissionStatus;
  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;
  bool get hasDeletePermission => _hasDeletePermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;
  bool get hasAuditViewModelPermission => _hasAuditViewModelPermission;

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();
    final permissions = context.read<PermissionsProvider>();
    final results = await permissions.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(
          PermissionFeature.leavePolicy,
          PermissionAction.view,
        ),
        PermissionCheckRequest(
          PermissionFeature.leavePolicy,
          PermissionAction.create,
        ),
        PermissionCheckRequest(
          PermissionFeature.leavePolicy,
          PermissionAction.delete,
        ),
        PermissionCheckRequest(
          PermissionFeature.leavePolicy,
          PermissionAction.auditView,
        ),
        PermissionCheckRequest(
          PermissionFeature.leavePolicy,
          PermissionAction.auditViewModel,
        ),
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
        case PermissionAction.create:
          _hasCreatePermission = result.allowed;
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

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  String? _utilsError;
  List<LeavePolicyCompanyModel> _companies = const [];
  int? _selectedCompanyId;
  bool? _selectedStatus;

  DataUiStatus get utilsStatus => _utilsStatus;
  String? get utilsError => _utilsError;
  List<LeavePolicyCompanyModel> get companies => _companies;
  int? get selectedCompanyId => _selectedCompanyId;
  bool? get selectedStatus => _selectedStatus;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount => (_selectedStatus != null ? 1 : 0);
  List<LeavePolicyStatusOption> get statusOptions => const [
    LeavePolicyStatusOption(true, 'Active'),
    LeavePolicyStatusOption(false, 'Inactive'),
  ];

  LeavePolicyCompanyModel? get selectedCompany {
    for (final company in _companies) {
      if (company.id == _selectedCompanyId) return company;
    }
    return null;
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
      final result = await _repository.fetchUtils();
      _companies = result.companies;
      if (_selectedCompanyId == null && _companies.isNotEmpty) {
        _selectedCompanyId = _companies.first.id;
      }
      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
      if (_selectedCompanyId != null) await fetchLeavePolicies();
    } on ApiException catch (error) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = error.message ?? 'Failed to load companies';
      notifyListeners();
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> selectCompany(int? id) async {
    if (id == _selectedCompanyId) return;
    _selectedCompanyId = id;
    clearHistoryById();
    notifyListeners();
    if (id == null) {
      list.reset();
      notifyListeners();
      return;
    }
    await fetchLeavePolicies();
  }

  Future<void> selectStatus(bool? value) async {
    if (value == _selectedStatus) return;
    _selectedStatus = value;
    notifyListeners();
    await fetchLeavePolicies();
  }

  Future<void> resetFilters() async {
    _selectedCompanyId = _companies.firstOrNull?.id;
    _selectedStatus = null;
    _searchQuery = null;
    notifyListeners();
    if (_selectedCompanyId != null) await fetchLeavePolicies();
  }

  late final list = PagedList<LeavePolicyListItemModel>(
    fetch: _fetchPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load leave policies',
  );
  String? _searchQuery;

  DataUiStatus get listStatus => list.status;
  String? get listError => list.error;
  List<LeavePolicyListItemModel> get policies => list.items;

  /// Reads the list from the start, with the filters in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetchLeavePolicies({bool silent = false}) async {
    if (_selectedCompanyId == null) return;
    await list.refresh(silent: silent);
  }

  Future<PageResult<LeavePolicyListItemModel>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final result = await _repository.fetchLeavePolicies(
      companyId: _selectedCompanyId!,
      isActive: _selectedStatus,
      search: _searchQuery,
      page: page,
      pageSize: pageSize,
      cancelToken: cancel,
    );
    return (
      items: result.results,
      count: result.count,
      totalPages: result.totalPages,
    );
  }

  Future<void> handleSearch(String value) async {
    _searchQuery = value.trim().isEmpty ? null : value.trim();
    await fetchLeavePolicies();
  }

  Future<void> clearSearch() async {
    _searchQuery = null;
    await fetchLeavePolicies();
  }

  Future<bool> createPolicy(Map<String, dynamic> data) async {
    try {
      await _repository.create(data);
      CustomToast.showToast(
        'Leave policy created successfully',
        type: ToastType.success,
      );
      await fetchLeavePolicies();
      return true;
    } on ApiException catch (error) {
      CustomToast.showToast(
        error.message ?? 'Failed to create leave policy',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    return false;
  }

  Future<bool> deletePolicy(int id) async {
    try {
      await _repository.delete(id);
      CustomToast.showToast(
        'Leave policy deleted successfully',
        type: ToastType.success,
      );
      await fetchLeavePolicies(silent: true);
      return true;
    } on ApiException catch (error) {
      CustomToast.showToast(
        error.message ?? 'Failed to delete leave policy',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    return false;
  }

  DataUiStatus _historyStatus = DataUiStatus.initial;
  String? _historyError;
  AuditHistoryByIdResponse<LeavePolicyHistoryByIdData>? _historyById;
  int? _historyPolicyId;

  DataUiStatus get historyStatus => _historyStatus;
  String? get historyError => _historyError;
  AuditHistoryByIdResponse<LeavePolicyHistoryByIdData>? get historyById =>
      _historyById;

  Future<void> fetchHistoryById(int id, {bool force = false}) async {
    if (!force &&
        (_historyStatus == DataUiStatus.loading ||
            (_historyStatus == DataUiStatus.loaded &&
                _historyPolicyId == id))) {
      return;
    }
    _historyPolicyId = id;
    _historyStatus = DataUiStatus.loading;
    _historyError = null;
    notifyListeners();
    try {
      _historyById = await _repository.fetchHistoryById(id);
      _historyStatus = _historyById!.history.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (error) {
      _historyById = null;
      _historyStatus = DataUiStatus.error;
      _historyError = error.message ?? 'Failed to load history';
    } catch (_) {
      _historyById = null;
      _historyStatus = DataUiStatus.error;
      _historyError =
          'Network error. Please check your connection and try again.';
    } finally {
      notifyListeners();
    }
  }

  void clearHistoryById() {
    _historyStatus = DataUiStatus.initial;
    _historyError = null;
    _historyById = null;
    _historyPolicyId = null;
  }
  // ── Back navigation ───────────────────────────────────────────────────────

  @override
  Map<String, Object?>? captureNavigationState() {
    return {
      'company': _selectedCompanyId,
      'status': _selectedStatus,
      'search': _searchQuery,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as int?;
    _selectedStatus = state['status'] as bool?;
    _searchQuery = state['search'] as String?;
    notifyListeners();
  }

  void resetDataAndState() {
    _permissionStatus = DataUiStatus.initial;
    _hasViewPermission = false;
    _hasCreatePermission = false;
    _hasDeletePermission = false;
    _hasAuditViewPermission = false;
    _hasAuditViewModelPermission = false;
    _utilsStatus = DataUiStatus.initial;
    _utilsError = null;
    _companies = const [];
    _selectedCompanyId = null;
    _selectedStatus = null;
    list.reset();
    _searchQuery = null;
    clearHistoryById();
    notifyListeners();
  }
}
