import 'package:material_ui/material_ui.dart';

import '../../models/audit_history_models.dart';
import '../../models/offboarding/offboarding_common_models.dart';
import '../../models/offboarding/offboarding_policy_models.dart';
import '../../repositories/offboardingRepositories/offboarding_policy_repository_base.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import 'offboarding_history_mixin.dart';
import 'offboarding_messages.dart';
import 'offboarding_pagination_mixin.dart';
import 'offboarding_permissions_mixin.dart';
import '../../routes/navigation_restorable.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// State of a notice-policy list screen — Resignation Policy and Termination
/// Policy are the same feature under two names. Permissions, the company filter
/// (the first company is selected for you), search, the paginated list, create /
/// update / delete and the audit history.
///
/// A subclass names the repository, the permission feature and what it calls a
/// policy in messages ([policyName]: "Resignation policy").
abstract class OffboardingPoliciesProviderBase extends SafeChangeNotifier
    with
        OffboardingPermissionsMixin,
        OffboardingPaginationMixin,
        OffboardingHistoryMixin
    implements NavigationRestorable {
  final OffboardingPolicyRepositoryBase _repository;
  @override
  final String permissionFeature;

  /// "Resignation policy" / "Termination policy", for the toasts.
  final String policyName;

  OffboardingPoliciesProviderBase({
    required OffboardingPolicyRepositoryBase repository,
    required this.permissionFeature,
    required this.policyName,
  }) : _repository = repository;

  // ── Permissions ───────────────────────────────────────────────────────────

  @override
  List<String> get permissionActions => const [
    PermissionAction.view,
    PermissionAction.create,
    PermissionAction.update,
    PermissionAction.delete,
    PermissionAction.auditView,
    PermissionAction.auditViewModel,
  ];

  bool get hasViewPermission => hasPermission(PermissionAction.view);
  bool get hasCreatePermission => hasPermission(PermissionAction.create);
  bool get hasUpdatePermission => hasPermission(PermissionAction.update);
  bool get hasDeletePermission => hasPermission(PermissionAction.delete);
  bool get hasAuditViewPermission => hasPermission(PermissionAction.auditView);
  bool get hasAuditViewModelPermission =>
      hasPermission(PermissionAction.auditViewModel);

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) => checkPermissions(context: context, forceRefresh: forceRefresh);

  // ── Status ────────────────────────────────────────────────────────────────

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  DataUiStatus _listStatus = DataUiStatus.initial;
  String? _utilsError;
  String? _listError;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get listStatus => _listStatus;
  String? get utilsError => _utilsError;
  String? get listError => _listError;

  // ── Utils + filters ───────────────────────────────────────────────────────

  List<OffboardingCompanyModel> _companies = const [];
  int? _selectedCompanyId;
  String _searchQuery = '';

  List<OffboardingCompanyModel> get companies => _companies;
  int? get selectedCompanyId => _selectedCompanyId;
  String get searchQuery => _searchQuery;

  OffboardingCompanyModel? get selectedCompany {
    for (final company in _companies) {
      if (company.id == _selectedCompanyId) return company;
    }
    return null;
  }

  /// Whether the search narrows the list (the company is always on).
  bool get hasActiveFilters => _searchQuery.isNotEmpty;

  // ── List ──────────────────────────────────────────────────────────────────

  List<OffboardingPolicyModel> _items = const [];
  int _listSerial = 0;

  List<OffboardingPolicyModel> get items => _items;

  /// Loads the companies, auto-selects the first and loads the first page.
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
      final utils = await _repository.fetchStaticUtils();
      _companies = utils.companies;
      if (_selectedCompanyId == null && _companies.isNotEmpty) {
        _selectedCompanyId = _companies.first.id;
      }
      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (error) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = error.message ?? 'Failed to load policy filters';
      notifyListeners();
      return;
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = offboardingNetworkError;
      notifyListeners();
      return;
    }
    await fetchPolicies(page: 1);
  }

  Future<void> selectCompany(int? id) async {
    if (id == _selectedCompanyId) return;
    _selectedCompanyId = id;
    notifyListeners();
    await fetchPolicies(page: 1);
  }

  Future<void> handleSearch(String query) async {
    final trimmed = query.trim();
    if (trimmed == _searchQuery) return;
    _searchQuery = trimmed;
    notifyListeners();
    await fetchPolicies(page: 1);
  }

  Future<void> clearSearch() => handleSearch('');

  /// Clears the search and returns to the first company.
  Future<void> resetFilters() async {
    _searchQuery = '';
    _selectedCompanyId = _companies.isEmpty ? null : _companies.first.id;
    notifyListeners();
    await fetchPolicies(page: 1);
  }

  @override
  Future<void> loadPage({int? page}) => fetchPolicies(page: page);

  Future<void> fetchPolicies({int? page}) async {
    final restoredPage = _takeRestoredPage();
    if (page == null && restoredPage != null && restoredPage != 1) {
      await fetchPolicies(page: restoredPage);
      // The data may have shrunk since the page was left.
      if (_listStatus == DataUiStatus.error) await fetchPolicies(page: 1);
      return;
    }
    final companyId = _selectedCompanyId;
    // The list is per company; an account with none has nothing to list.
    if (companyId == null) {
      _items = const [];
      _listStatus = DataUiStatus.empty;
      notifyListeners();
      return;
    }

    final serial = ++_listSerial;
    _listStatus = DataUiStatus.loading;
    _listError = null;
    notifyListeners();
    try {
      final result = await _repository.fetchPolicies(
        companyId: companyId,
        search: _searchQuery,
        page: page,
        pageSize: pageSize,
      );
      if (serial != _listSerial) return;
      _items = result.results;
      setPageInfo(
        currentPage: result.page.currentPage,
        totalPages: result.page.totalPages,
      );
      _listStatus = result.results.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (error) {
      if (serial != _listSerial) return;
      _listStatus = DataUiStatus.error;
      _listError = error.message ?? 'Failed to load notice period policies';
    } catch (_) {
      if (serial != _listSerial) return;
      _listStatus = DataUiStatus.error;
      _listError = offboardingNetworkError;
    }
    notifyListeners();
  }

  /// Re-syncs the current list page after the details screen changed or deleted a
  /// policy (the two providers share no state).
  Future<void> refreshAfterChange() => refreshCurrentPage();

  // ── Create / update / delete ──────────────────────────────────────────────

  /// Creates a policy under [companyId] and returns whether it worked. The list
  /// goes back to its first page, where the newest policy is.
  Future<bool> createPolicy({
    required int companyId,
    required String name,
    required int days,
    String? description,
  }) async {
    final ok = await _run(
      () => _repository.createPolicy({
        'company': companyId,
        'notice_period_name': name,
        'notice_period_days': days,
        'description': description,
      }),
      success: '$policyName created successfully',
      failure: 'Failed to create ${policyName.toLowerCase()}',
    );
    if (ok) await fetchPolicies(page: 1);
    return ok;
  }

  /// Updates a policy's name, days and description (never its company).
  Future<bool> updatePolicy(
    int id, {
    required String name,
    required int days,
    String? description,
  }) async {
    final ok = await _run(
      () => _repository.updatePolicy(id, {
        'notice_period_name': name,
        'notice_period_days': days,
        'description': description,
      }),
      success: '$policyName updated successfully',
      failure: 'Failed to update ${policyName.toLowerCase()}',
    );
    if (ok) await refreshAfterChange();
    return ok;
  }

  /// Deletes a policy. The backend refuses while resignations / terminations use
  /// it, and its message is toasted. Steps back a page when the last row of a
  /// later page goes.
  Future<bool> deletePolicy(int id) async {
    final ok = await _run(
      () => _repository.deletePolicy(id),
      success: '$policyName deleted successfully',
      failure: 'Failed to delete ${policyName.toLowerCase()}',
    );
    if (ok) {
      final page = _currentPageAfterDelete();
      await fetchPolicies(page: page);
    }
    return ok;
  }

  int? _currentPageAfterDelete() {
    final page = currentPage;
    if (page == null) return null;
    return _items.length == 1 && page > 1 ? page - 1 : page;
  }

  /// Runs [call], toasts the outcome and says whether it succeeded.
  Future<bool> _run(
    Future<Object?> Function() call, {
    required String success,
    required String failure,
  }) async {
    try {
      await call();
      CustomToast.showToast(success, type: ToastType.success);
      return true;
    } on ApiException catch (error) {
      CustomToast.showToast(error.message ?? failure, type: ToastType.error);
    } catch (_) {
      CustomToast.showToast(offboardingNetworkError, type: ToastType.error);
    }
    return false;
  }

  // ── Audit history by id ───────────────────────────────────────────────────

  @override
  Future<AuditHistoryByIdResponse<OffboardingHistoryByIdData>>
  requestHistoryById(int id) => _repository.fetchHistoryById(id);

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
      'page': currentPage ?? _restoredPage,
      'company': _selectedCompanyId,
      'search': _searchQuery,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as int?;
    _searchQuery = (state['search'] as String?) ?? '';
    _restoredPage = state['page'] as int?;
    notifyListeners();
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetDataAndState() {
    _restoredPage = null;
    resetPermissions();
    resetHistory();

    _utilsStatus = DataUiStatus.initial;
    _listStatus = DataUiStatus.initial;
    _utilsError = null;
    _listError = null;

    _companies = const [];
    _selectedCompanyId = null;
    _searchQuery = '';

    _items = const [];
    resetPagination();
    _listSerial = 0;
    notifyListeners();
  }
}

/// State of the Resignation Policy list screen.
class ResignationPoliciesProvider extends OffboardingPoliciesProviderBase {
  ResignationPoliciesProvider({required ResignationPolicyRepository repository})
    : super(
        repository: repository,
        permissionFeature: PermissionFeature.resignationPolicy,
        policyName: 'Resignation policy',
      );
}

/// State of the Termination Policy list screen.
class TerminationPoliciesProvider extends OffboardingPoliciesProviderBase {
  TerminationPoliciesProvider({required TerminationPolicyRepository repository})
    : super(
        repository: repository,
        permissionFeature: PermissionFeature.terminationPolicy,
        policyName: 'Termination policy',
      );
}
