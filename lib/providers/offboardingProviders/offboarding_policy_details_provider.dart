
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
import 'package:nexora/providers/safe_change_notifier.dart';

/// State of a notice-policy details page — Resignation Policy and Termination
/// Policy are the same feature under two names. Its own permission check, the
/// record, update / delete and the per-record audit history.
///
/// A subclass names the repository, the permission feature and what it calls a
/// policy in messages ([policyName]).
abstract class OffboardingPolicyDetailsProviderBase extends SafeChangeNotifier
    with OffboardingPermissionsMixin, OffboardingHistoryMixin {
  final OffboardingPolicyRepositoryBase _repository;
  @override
  final String permissionFeature;

  /// "Resignation policy" / "Termination policy", for the toasts.
  final String policyName;

  OffboardingPolicyDetailsProviderBase({
    required OffboardingPolicyRepositoryBase repository,
    required this.permissionFeature,
    required this.policyName,
  }) : _repository = repository;

  // ── Permissions ───────────────────────────────────────────────────────────

  @override
  List<String> get permissionActions => const [
    PermissionAction.view,
    PermissionAction.update,
    PermissionAction.delete,
    PermissionAction.auditView,
  ];

  bool get hasViewPermission => hasPermission(PermissionAction.view);
  bool get hasUpdatePermission => hasPermission(PermissionAction.update);
  bool get hasDeletePermission => hasPermission(PermissionAction.delete);
  bool get hasAuditViewPermission => hasPermission(PermissionAction.auditView);

  // ── Details ───────────────────────────────────────────────────────────────

  DataUiStatus _detailsStatus = DataUiStatus.initial;
  String? _detailsError;
  OffboardingPolicyModel? _details;

  DataUiStatus get detailsStatus => _detailsStatus;
  String? get detailsError => _detailsError;
  OffboardingPolicyModel? get details => _details;

  /// Loads the policy. A [quiet] refetch (after an edit) keeps the page as it is
  /// while it runs and leaves the old record in place if it fails.
  Future<void> fetchDetails(
    int id, {
    bool force = false,
    bool quiet = false,
  }) async {
    if (!force && _detailsStatus == DataUiStatus.loading) return;

    if (!quiet) {
      _detailsStatus = DataUiStatus.loading;
      _detailsError = null;
      notifyListeners();
    }

    try {
      _details = await _repository.fetchDetail(id);
      _detailsStatus = DataUiStatus.loaded;
      _detailsError = null;
    } on ApiException catch (e) {
      if (!quiet) {
        _detailsStatus = DataUiStatus.error;
        _detailsError = e.message ?? 'Failed to load $policyName details';
      }
    } catch (_) {
      if (!quiet) {
        _detailsStatus = DataUiStatus.error;
        _detailsError = offboardingNetworkError;
      }
    } finally {
      notifyListeners();
    }
  }

  // ── Update / delete ───────────────────────────────────────────────────────

  /// Updates the policy's name, days and description (never its company), then
  /// re-reads it.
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
    if (ok) await fetchDetails(id, force: true, quiet: true);
    return ok;
  }

  /// Deletes the policy. The backend refuses while resignations / terminations
  /// use it, and its message is toasted.
  Future<bool> deletePolicy(int id) {
    return _run(
      () => _repository.deletePolicy(id),
      success: '$policyName deleted successfully',
      failure: 'Failed to delete ${policyName.toLowerCase()}',
    );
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

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetState() {
    resetPermissions();
    resetHistory();

    _detailsStatus = DataUiStatus.initial;
    _detailsError = null;
    _details = null;

    notifyListeners();
  }
}

/// State of the Resignation Policy details page.
class ResignationPolicyDetailsProvider
    extends OffboardingPolicyDetailsProviderBase {
  ResignationPolicyDetailsProvider({
    required ResignationPolicyRepository repository,
  }) : super(
         repository: repository,
         permissionFeature: PermissionFeature.resignationPolicy,
         policyName: 'Resignation policy',
       );
}

/// State of the Termination Policy details page.
class TerminationPolicyDetailsProvider
    extends OffboardingPolicyDetailsProviderBase {
  TerminationPolicyDetailsProvider({
    required TerminationPolicyRepository repository,
  }) : super(
         repository: repository,
         permissionFeature: PermissionFeature.terminationPolicy,
         policyName: 'Termination policy',
       );
}
