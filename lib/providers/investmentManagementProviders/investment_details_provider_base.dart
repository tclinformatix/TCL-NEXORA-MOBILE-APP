import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/investmentManagement/investment_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/investmentManagementRepositories/investment_repository_base.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// State shared by the two investment details pages (My Investment Requests and
/// Employee Investment Management): its own permission check, the record and the
/// actions the docs reserve for the details page — update, cancel and submit
/// (each also gated on the response's `can_*` flag).
///
/// A subclass names the permission feature and may ask for extra permission
/// actions (read them with [hasPermission]) and add actions of its own, run
/// through [runMutation].
abstract class InvestmentDetailsProviderBase extends SafeChangeNotifier {
  final InvestmentRepositoryBase _repository;
  final String permissionFeature;
  final List<String> _permissionActions;

  InvestmentDetailsProviderBase({
    required InvestmentRepositoryBase repository,
    required this.permissionFeature,
    List<String> extraPermissionActions = const [],
  }) : _repository = repository,
       _permissionActions = [
         PermissionAction.view,
         PermissionAction.update,
         PermissionAction.cancel,
         PermissionAction.submit,
         ...extraPermissionActions,
       ];

  // ── Permissions ───────────────────────────────────────────────────────────

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  final Map<String, bool> _permissions = {};

  DataUiStatus get permissionStatus => _permissionStatus;

  bool hasPermission(String action) => _permissions[action] ?? false;
  bool get hasViewPermission => hasPermission(PermissionAction.view);
  bool get hasUpdatePermission => hasPermission(PermissionAction.update);
  bool get hasCancelPermission => hasPermission(PermissionAction.cancel);
  bool get hasSubmitPermission => hasPermission(PermissionAction.submit);

  Future<void> checkPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();

    final permissionsProvider = context.read<PermissionsProvider>();
    final results = await permissionsProvider.bulkCheckPermissions(
      requests: [
        for (final action in _permissionActions)
          PermissionCheckRequest(permissionFeature, action),
      ],
      userId:
          permissionsProvider.loadedUserId ??
          context.read<AuthProvider>().currentUser!.username,
      forceRefresh: forceRefresh,
    );

    for (final result in results) {
      _permissions[result.action] = result.allowed;
    }
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  // ── Details ───────────────────────────────────────────────────────────────

  DataUiStatus _detailsStatus = DataUiStatus.initial;
  String? _detailsError;
  InvestmentDetailModel? _details;

  DataUiStatus get detailsStatus => _detailsStatus;
  String? get detailsError => _detailsError;
  InvestmentDetailModel? get details => _details;

  Future<void> fetchDetails(int id, {bool force = false}) async {
    if (!force && _detailsStatus == DataUiStatus.loading) return;

    _detailsStatus = DataUiStatus.loading;
    _detailsError = null;
    notifyListeners();

    try {
      _details = await _repository.fetchDetail(id);
      _detailsStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _detailsStatus = DataUiStatus.error;
      _detailsError =
          e.message ?? 'Failed to load investment declaration details';
    } catch (_) {
      _detailsStatus = DataUiStatus.error;
      _detailsError =
          'Network error. Please check your connection and try again.';
    } finally {
      notifyListeners();
    }
  }

  // ── Investment types (for the edit form) ──────────────────────────────────

  Map<String, String>? _investmentTypes;

  /// The investment type choices the edit form offers. The details endpoint has
  /// no utils of its own, so they are fetched on first use and kept. Null (after
  /// a toast) when they can't be loaded.
  Future<Map<String, String>?> loadInvestmentTypes() async {
    final cached = _investmentTypes;
    if (cached != null) return cached;
    try {
      final utils = await _repository.fetchStaticUtils();
      return _investmentTypes = utils.investmentTypes;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to load investment types',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    return null;
  }

  // ── Mutations ─────────────────────────────────────────────────────────────

  Future<bool> updateInvestment(int id, InvestmentFormData data) {
    return runMutation(
      id,
      () => _repository.updateInvestment(id, data),
      successMessage: 'Investment declaration updated successfully',
      failureMessage: 'Failed to update investment declaration',
    );
  }

  Future<bool> submitInvestment(int id) {
    return runMutation(
      id,
      () => _repository.submitInvestment(id),
      successMessage: 'Investment declaration submitted for approval',
      failureMessage: 'Failed to submit investment declaration',
    );
  }

  Future<bool> cancelInvestment(int id) {
    return runMutation(
      id,
      () => _repository.cancelInvestment(id),
      successMessage: 'Investment declaration cancelled',
      failureMessage: 'Failed to cancel investment declaration',
    );
  }

  /// Runs [action], toasts the outcome and, on success, re-fetches the record so
  /// the page never assumes what the server did.
  @protected
  Future<bool> runMutation(
    int id,
    Future<void> Function() action, {
    required String successMessage,
    required String failureMessage,
  }) async {
    var success = false;
    try {
      await action();
      CustomToast.showToast(successMessage, type: ToastType.success);
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(e.message ?? failureMessage, type: ToastType.error);
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    if (success) await fetchDetails(id, force: true);
    return success;
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  /// Clears every field. A subclass resets its own state first, then calls this
  /// so listeners are notified once.
  void resetState() {
    _permissionStatus = DataUiStatus.initial;
    _permissions.clear();

    _detailsStatus = DataUiStatus.initial;
    _detailsError = null;
    _details = null;
    _investmentTypes = null;

    notifyListeners();
  }
}
