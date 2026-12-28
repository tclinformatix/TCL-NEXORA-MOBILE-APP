import 'package:dio/dio.dart' show CancelToken;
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
import 'offboarding_permissions_mixin.dart';
import '../../routes/navigation_restorable.dart';
import '../common/paged_list.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// State of a notice-policy list screen — Resignation Policy and Termination
/// Policy are the same feature under two names. Permissions, the company filter
/// (the first company is selected for you), search, the paginated list, create /
/// update / delete and the audit history.
///
/// A subclass names the repository, the permission feature and what it calls a
/// policy in messages ([policyName]: "Resignation policy").
abstract class OffboardingPoliciesProviderBase extends SafeChangeNotifier
    with OffboardingPermissionsMixin, OffboardingHistoryMixin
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
  String? _utilsError;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get listStatus => list.status;
  String? get utilsError => _utilsError;
  String? get listError => list.error;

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

  late final list = PagedList<OffboardingPolicyModel>(
    fetch: _fetchPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load notice period policies',
  );
  List<OffboardingPolicyModel> get items => list.items;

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
    await fetchPolicies();
  }

  Future<void> selectCompany(int? id) async {
    if (id == _selectedCompanyId) return;
    _selectedCompanyId = id;
    notifyListeners();
    await fetchPolicies();
  }

  Future<void> handleSearch(String query) async {
    final trimmed = query.trim();
    if (trimmed == _searchQuery) return;
    _searchQuery = trimmed;
    notifyListeners();
    await fetchPolicies();
  }

  Future<void> clearSearch() => handleSearch('');

  /// Clears the search and returns to the first company.
  Future<void> resetFilters() async {
    _searchQuery = '';
    _selectedCompanyId = _companies.isEmpty ? null : _companies.first.id;
    notifyListeners();
    await fetchPolicies();
  }

  /// Reads the list from the start, with the filters in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetchPolicies({bool silent = false}) async {
    await list.refresh(silent: silent);
  }

  Future<PageResult<OffboardingPolicyModel>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    // The list is per company; an account with none has nothing to list.
    if (_selectedCompanyId == null) {
      return (items: const <OffboardingPolicyModel>[], count: 0, totalPages: 0);
    }
    final result = await _repository.fetchPolicies(
      companyId: _selectedCompanyId!,
      search: _searchQuery,
      page: page,
      pageSize: pageSize,
      cancelToken: cancel,
    );
    return (
      items: result.results,
      count: result.page.count,
      totalPages: result.page.totalPages,
    );
  }

  /// Reads the loaded rows again after the details screen changed or deleted a
  /// policy (the two providers share no state).
  Future<void> refreshAfterChange() => fetchPolicies(silent: true);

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
    if (ok) await fetchPolicies();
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
  /// it, and its message is toasted.
  Future<bool> deletePolicy(int id) async {
    final ok = await _run(
      () => _repository.deletePolicy(id),
      success: '$policyName deleted successfully',
      failure: 'Failed to delete ${policyName.toLowerCase()}',
    );
    if (ok) await fetchPolicies(silent: true);
    return ok;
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

  @override
  Map<String, Object?>? captureNavigationState() {
    return {'company': _selectedCompanyId, 'search': _searchQuery};
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as int?;
    _searchQuery = (state['search'] as String?) ?? '';
    notifyListeners();
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetDataAndState() {
    resetPermissions();
    resetHistory();

    _utilsStatus = DataUiStatus.initial;
    _utilsError = null;

    _companies = const [];
    _selectedCompanyId = null;
    _searchQuery = '';

    list.reset();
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
