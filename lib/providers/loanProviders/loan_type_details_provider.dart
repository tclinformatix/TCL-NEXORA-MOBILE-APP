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
import 'package:nexora/providers/safe_change_notifier.dart';

/// The details page's state, separate from the list's so opening a record
/// never disturbs what the list is filtered to.
class LoanTypeDetailsProvider extends SafeChangeNotifier {
  final LoanTypeRepository _repository;

  LoanTypeDetailsProvider({required LoanTypeRepository repository})
    : _repository = repository;

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  // ── Permissions ───────────────────────────────────────────────────────────

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  bool _hasViewPermission = false;
  bool _hasUpdatePermission = false;
  bool _hasDeletePermission = false;
  bool _hasAuditViewPermission = false;

  /// `loading` until the (forced) permission check has answered, so the screen
  /// shows a spinner instead of flashing the no-permission view.
  DataUiStatus get permissionStatus => _permissionStatus;
  bool get hasViewPermission => _hasViewPermission;
  bool get hasUpdatePermission => _hasUpdatePermission;
  bool get hasDeletePermission => _hasDeletePermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;

  Future<void> checkPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();

    final permissions = context.read<PermissionsProvider>();
    final results = await permissions.bulkCheckPermissions(
      requests: [
        for (final action in [
          PermissionAction.view,
          PermissionAction.update,
          PermissionAction.delete,
          PermissionAction.auditView,
        ])
          PermissionCheckRequest(PermissionFeature.loanTypes, action),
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
        case PermissionAction.update:
          _hasUpdatePermission = result.allowed;
          break;
        case PermissionAction.delete:
          _hasDeletePermission = result.allowed;
          break;
        case PermissionAction.auditView:
          _hasAuditViewPermission = result.allowed;
          break;
      }
    }
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  // ── Choice lists (for the edit form) ──────────────────────────────────────

  List<SalaryTypeChoice> _repaymentTypes = defaultLoanRepaymentTypes;
  List<SalaryTypeChoice> _limitTypes = defaultLoanLimitTypes;
  List<SalaryTypeChoice> _interestMethods = defaultLoanInterestMethods;

  List<SalaryTypeChoice> get repaymentTypes => _repaymentTypes;
  List<SalaryTypeChoice> get limitTypes => _limitTypes;
  List<SalaryTypeChoice> get interestMethods => _interestMethods;

  /// Best effort: the page is fully usable on the built-in lists, so a failed
  /// request is not an error worth showing.
  Future<void> fetchChoices() async {
    try {
      final utils = await _repository.fetchUtils();
      if (utils.repaymentTypes.isNotEmpty) {
        _repaymentTypes = utils.repaymentTypes;
      }
      if (utils.limitTypes.isNotEmpty) _limitTypes = utils.limitTypes;
      if (utils.interestMethods.isNotEmpty) {
        _interestMethods = utils.interestMethods;
      }
      notifyListeners();
    } catch (_) {
      // Keep the built-in lists.
    }
  }

  // ── Details ───────────────────────────────────────────────────────────────

  DataUiStatus _detailsStatus = DataUiStatus.initial;
  String? _detailsError;
  LoanTypeDetailModel? _details;

  DataUiStatus get detailsStatus => _detailsStatus;
  String? get detailsError => _detailsError;
  LoanTypeDetailModel? get details => _details;

  Future<void> fetchDetails(int id, {bool force = false}) async {
    if (!force && _detailsStatus == DataUiStatus.loading) return;

    _detailsStatus = DataUiStatus.loading;
    _detailsError = null;
    notifyListeners();

    try {
      _details = await _repository.fetchDetails(id);
      _detailsStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _detailsStatus = DataUiStatus.error;
      _detailsError = e.message ?? 'Failed to load loan type';
    } catch (_) {
      _detailsStatus = DataUiStatus.error;
      _detailsError = _networkError;
    } finally {
      notifyListeners();
    }
  }

  // ── Update / delete ───────────────────────────────────────────────────────

  Future<bool> updateLoanType(int id, Map<String, dynamic> data) async {
    bool success = false;
    try {
      await _repository.updateLoanType(id, data);
      CustomToast.showToast(
        'Loan type updated successfully',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to update loan type',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    if (success) await fetchDetails(id, force: true);
    return success;
  }

  /// A type that any loan was ever raised against is refused ("Deactivate it
  /// instead"); the backend's message is the toast.
  Future<bool> deleteLoanType(int id) async {
    try {
      await _repository.deleteLoanType(id);
      CustomToast.showToast(
        'Loan type deleted successfully',
        type: ToastType.success,
      );
      return true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to delete loan type',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    return false;
  }

  // ── History ───────────────────────────────────────────────────────────────

  DataUiStatus _historyStatus = DataUiStatus.initial;
  String? _historyError;
  AuditHistoryByIdResponse<SalaryTypeHistoryByIdData>? _historyById;

  DataUiStatus get historyStatus => _historyStatus;
  String? get historyError => _historyError;
  AuditHistoryByIdResponse<SalaryTypeHistoryByIdData>? get historyById =>
      _historyById;

  Future<void> fetchHistoryById(int id, {bool force = false}) async {
    if (!force && _historyStatus == DataUiStatus.loading) return;

    _historyStatus = DataUiStatus.loading;
    _historyError = null;
    notifyListeners();

    try {
      final result = await _repository.fetchHistoryById(id);
      _historyById = result;
      _historyStatus = result.history.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (e) {
      _historyById = null;
      _historyStatus = DataUiStatus.error;
      _historyError = e.message ?? 'Failed to load history';
    } catch (_) {
      _historyById = null;
      _historyStatus = DataUiStatus.error;
      _historyError = _networkError;
    } finally {
      notifyListeners();
    }
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetState() {
    _permissionStatus = DataUiStatus.initial;
    _hasViewPermission = false;
    _hasUpdatePermission = false;
    _hasDeletePermission = false;
    _hasAuditViewPermission = false;

    _repaymentTypes = defaultLoanRepaymentTypes;
    _limitTypes = defaultLoanLimitTypes;
    _interestMethods = defaultLoanInterestMethods;

    _detailsStatus = DataUiStatus.initial;
    _detailsError = null;
    _details = null;

    _historyStatus = DataUiStatus.initial;
    _historyError = null;
    _historyById = null;

    notifyListeners();
  }
}
