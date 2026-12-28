import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/loan/loan_details_models.dart';
import '../../models/permission_models.dart';
import '../../models/salaryAdvance/salary_advance_details_models.dart';
import '../../models/salaryAdvance/salary_advance_management_models.dart';
import '../../repositories/loanRepositories/loan_management_repository.dart';
import '../../services/download_manager.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../salaryAdvanceProviders/salary_advance_details_provider.dart'
    show SalaryAdvanceVoidAttempt, SalaryAdvanceVoidStatus;
import '../salaryAdvanceProviders/salary_advance_erp_pickers_mixin.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// State for one loan's details page. Separate from the list's
/// `LoanManagementProvider` so opening a record never changes what the list is
/// filtered to; it checks its own permissions and has four independent data
/// slices that load together: the loan itself (`detail/`), its repayment
/// schedule + the borrower's other loans (`employee-statistics`), what has been
/// paid out (`disbursements/`) and — only when the company charges interest —
/// the amortization table (`installment-schedule/`).
///
/// It is the Salary Advance details provider's twin, and shares its void-attempt
/// types: one disbursement contract, one way of confirming a batch void.
class LoanDetailsProvider extends SafeChangeNotifier
    with SalaryAdvanceErpPickersMixin {
  // Downloads and PDFs finish after the page may have closed; by then the
  // provider is disposed and must not notify.
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  final LoanManagementRepository _repository;

  LoanDetailsProvider({required LoanManagementRepository repository})
    : _repository = repository;

  @override
  LoanManagementRepository get erpRepository => _repository;

  // ── Permissions ───────────────────────────────────────────────────────────

  static const _permissionActions = [
    PermissionAction.view,
    PermissionAction.update,
    PermissionAction.delete,
    PermissionAction.auditView,
    PermissionAction.submit,
    PermissionAction.export,
    // Paying money out is its own permission on the backend — `update` is not
    // enough to disburse or void.
    PermissionAction.disburse,
  ];

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  final Map<String, bool> _permissions = {};

  DataUiStatus get permissionStatus => _permissionStatus;
  bool _can(String action) => _permissions[action] ?? false;
  bool get hasViewPermission => _can(PermissionAction.view);
  bool get hasUpdatePermission => _can(PermissionAction.update);
  bool get hasDeletePermission => _can(PermissionAction.delete);
  bool get hasAuditViewPermission => _can(PermissionAction.auditView);
  bool get hasSubmitPermission => _can(PermissionAction.submit);
  bool get hasExportPermission => _can(PermissionAction.export);
  bool get hasDisbursePermission => _can(PermissionAction.disburse);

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
          PermissionCheckRequest(PermissionFeature.loanManagement, action),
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

  // ── Company (for the ERP pickers and the edit form) ───────────────────────

  int? _argCompanyId;

  /// The company the loan belongs to: the one it was opened from, else the
  /// loan's own (`company_id` on the details response).
  int? get companyId =>
      _argCompanyId ?? _details?.companyId ?? _stats?.employee.companyId;

  void setCompanyId(int? id) => _argCompanyId = id;

  // ── Details ───────────────────────────────────────────────────────────────

  DataUiStatus _detailsStatus = DataUiStatus.initial;
  String? _detailsError;
  LoanDetailModel? _details;

  DataUiStatus get detailsStatus => _detailsStatus;
  String? get detailsError => _detailsError;
  LoanDetailModel? get details => _details;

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
      _detailsError = e.message ?? 'Failed to load loan details';
    } catch (_) {
      _detailsStatus = DataUiStatus.error;
      _detailsError =
          'Network error. Please check your connection and try again.';
    } finally {
      notifyListeners();
    }
  }

  // ── Repayment schedule + the borrower's other loans ───────────────────────

  DataUiStatus _statsStatus = DataUiStatus.initial;
  String? _statsError;
  LoanEmployeeStatistics? _stats;

  DataUiStatus get statsStatus => _statsStatus;
  String? get statsError => _statsError;
  LoanEmployeeStatistics? get stats => _stats;

  Future<void> fetchStats(int id, {bool force = false}) async {
    if (!force && _statsStatus == DataUiStatus.loading) return;
    _statsStatus = DataUiStatus.loading;
    _statsError = null;
    notifyListeners();

    try {
      _stats = await _repository.fetchEmployeeStatistics(id);
      _statsStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _stats = null;
      _statsStatus = DataUiStatus.error;
      _statsError = e.message ?? 'Failed to load the repayment schedule';
    } catch (_) {
      _stats = null;
      _statsStatus = DataUiStatus.error;
      _statsError =
          'Network error. Please check your connection and try again.';
    } finally {
      notifyListeners();
    }
  }

  // ── Amortization (only when the company charges interest) ─────────────────

  DataUiStatus _amortizationStatus = DataUiStatus.initial;
  LoanAmortization? _amortization;

  DataUiStatus get amortizationStatus => _amortizationStatus;

  /// Null until fetched, or when it failed. A loan with no schedule is the
  /// normal case and is not an error: the tab is offered only when
  /// `amortization?.hasSchedule`.
  LoanAmortization? get amortization => _amortization;

  Future<void> fetchAmortization(int id, {bool force = false}) async {
    if (!force && _amortizationStatus == DataUiStatus.loading) return;
    _amortizationStatus = DataUiStatus.loading;
    notifyListeners();

    try {
      _amortization = await _repository.fetchInstallmentSchedule(id);
      _amortizationStatus = DataUiStatus.loaded;
    } catch (_) {
      // Absent rather than broken — the tab simply isn't offered.
      _amortization = null;
      _amortizationStatus = DataUiStatus.error;
    } finally {
      notifyListeners();
    }
  }

  // ── Disbursements ─────────────────────────────────────────────────────────

  DataUiStatus _disbursementsStatus = DataUiStatus.initial;
  String? _disbursementsError;
  SalaryAdvanceDisbursementsModel? _disbursements;

  DataUiStatus get disbursementsStatus => _disbursementsStatus;
  String? get disbursementsError => _disbursementsError;
  SalaryAdvanceDisbursementsModel? get disbursements => _disbursements;

  /// Whether Disburse may be offered. Not while the disbursements are still
  /// loading or failed to load: the outstanding amount is unknown, and a button
  /// that silently vanishes on an error is how that bug hid on the web.
  bool get disbursementsReady =>
      _disbursementsStatus == DataUiStatus.loaded && _disbursements != null;

  /// Nothing left to pay out. Only meaningful once the disbursements loaded.
  bool get nothingLeftToDisburse =>
      disbursementsReady && _disbursements!.outstandingValue <= 0;

  Future<void> fetchDisbursements(int id, {bool force = false}) async {
    if (!force && _disbursementsStatus == DataUiStatus.loading) return;
    _disbursementsStatus = DataUiStatus.loading;
    _disbursementsError = null;
    notifyListeners();

    try {
      _disbursements = await _repository.fetchDisbursements(id);
      _disbursementsStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _disbursements = null;
      _disbursementsStatus = DataUiStatus.error;
      _disbursementsError =
          e.message ?? "Could not read this loan's disbursements";
    } catch (_) {
      _disbursements = null;
      _disbursementsStatus = DataUiStatus.error;
      _disbursementsError =
          'Network error. Please check your connection and try again.';
    } finally {
      notifyListeners();
    }
  }

  /// All slices at once — they don't depend on each other.
  Future<void> loadAll(int id) {
    return Future.wait([
      fetchDetails(id, force: true),
      fetchStats(id, force: true),
      fetchDisbursements(id, force: true),
      fetchAmortization(id, force: true),
    ]);
  }

  // ── Mutations ─────────────────────────────────────────────────────────────

  /// Runs [action], toasts the outcome and, on success, refetches whatever the
  /// action can have changed so the page never assumes what the server did.
  Future<bool> _runMutation(
    Future<void> Function() action, {
    required String successMessage,
    required String failureMessage,
    required Future<void> Function() refetch,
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
    if (success) await refetch();
    return success;
  }

  Future<bool> updateLoan(int id, Map<String, dynamic> payload) {
    return _runMutation(
      () => _repository.updateLoan(id, payload),
      successMessage: 'Loan request updated successfully',
      failureMessage: 'Failed to update the loan request',
      // The schedule is derived from amount, installments and start date.
      refetch: () => Future.wait([
        fetchDetails(id, force: true),
        fetchStats(id, force: true),
      ]),
    );
  }

  Future<bool> submitLoan(int id) {
    return _runMutation(
      () => _repository.submitLoan(id),
      successMessage: 'Loan request submitted for approval',
      failureMessage: 'Failed to submit the loan request',
      refetch: () => fetchDetails(id, force: true),
    );
  }

  /// Nothing is left to refetch, so the caller leaves the page on success.
  Future<bool> deleteLoan(int id) {
    return _runMutation(
      () => _repository.deleteLoan(id),
      successMessage: 'Loan request deleted successfully',
      failureMessage: 'Failed to delete the loan request',
      refetch: () async {},
    );
  }

  /// Posts the ERP voucher first and records the disbursement only if it
  /// succeeds; on a refusal nothing changes and ERP's message is toasted.
  Future<bool> disburseLoan(int id, Map<String, dynamic> payload) async {
    var success = false;
    try {
      final result = await _repository.disburseLoan(id, payload);
      CustomToast.showToast(
        result.voucherNo == null
            ? 'Loan disbursed successfully'
            : 'Loan disbursed. Voucher ${result.voucherNo} posted.',
        type: ToastType.success,
      );
      success = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to disburse the loan',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    if (success) await _refetchAfterMoneyMoved(id);
    return success;
  }

  /// Disbursement is when the amortization schedule is written, so that is
  /// refetched too, rather than left until the next visit.
  Future<void> _refetchAfterMoneyMoved(int id) => Future.wait([
    fetchDetails(id, force: true),
    fetchDisbursements(id, force: true),
    fetchStats(id, force: true),
    fetchAmortization(id, force: true),
  ]);

  bool _voiding = false;
  bool get isVoiding => _voiding;

  /// Voids [disbursementId] (the LoanDisbursement id, not the loan's).
  ///
  /// A disbursement paid in a bulk batch shares its voucher with the rest of
  /// that batch. Unless [voidSiblings] is set the backend refuses and changes
  /// nothing — reported here as [SalaryAdvanceVoidStatus.needsSiblingConfirmation]
  /// with the voucher number and the other disbursements on it, for the screen
  /// to confirm (see [SalaryAdvanceVoidAttempt.fromRefusal]).
  Future<SalaryAdvanceVoidAttempt> voidDisbursement(
    int loanId,
    int disbursementId, {
    String reason = '',
    bool voidSiblings = false,
  }) async {
    if (_voiding) return const SalaryAdvanceVoidAttempt.failed();
    _voiding = true;
    notifyListeners();

    SalaryAdvanceVoidAttempt attempt;
    try {
      final result = await _repository.voidDisbursement(
        disbursementId,
        reason: reason,
        voidSiblings: voidSiblings,
      );
      CustomToast.showToast(result.summary, type: ToastType.success);
      attempt = SalaryAdvanceVoidAttempt.success(result);
    } on ApiException catch (e) {
      final shared = voidSiblings ? null : SalaryAdvanceVoidAttempt.fromRefusal(e);
      if (shared != null) {
        attempt = shared;
      } else {
        CustomToast.showToast(
          e.message ?? 'Failed to void the disbursement',
          type: ToastType.error,
        );
        attempt = const SalaryAdvanceVoidAttempt.failed();
      }
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
      attempt = const SalaryAdvanceVoidAttempt.failed();
    }
    _voiding = false;
    notifyListeners();

    if (attempt.status == SalaryAdvanceVoidStatus.success) {
      await _refetchAfterMoneyMoved(loanId);
    }
    return attempt;
  }

  // ── Downloads ─────────────────────────────────────────────────────────────

  DataUiStatus _downloadStatus = DataUiStatus.initial;
  DataUiStatus get downloadStatus => _downloadStatus;

  SalaryAdvanceApplicationTemplates? _templates;

  /// Null until fetched, or when the call failed (the download then just goes
  /// straight to the default template).
  SalaryAdvanceApplicationTemplates? get applicationTemplates => _templates;

  Future<void> fetchApplicationTemplates(int id) async {
    _templates = await _repository.fetchApplicationTemplates(id);
    notifyListeners();
  }

  Future<DownloadResult?> downloadApplication(int id, {int? templateId}) {
    return _download(
      () => _repository.downloadApplicationPdf(id, templateId: templateId),
      successMessage: 'Loan application downloaded successfully',
      failureMessage: 'Failed to download the loan application',
    );
  }

  Future<DownloadResult?> downloadStatement(int id) {
    return _download(
      () => _repository.downloadStatementPdf(id),
      successMessage: 'Loan statement downloaded successfully',
      failureMessage: 'Failed to download the loan statement',
    );
  }

  Future<DownloadResult?> _download(
    Future<DownloadResult> Function() request, {
    required String successMessage,
    required String failureMessage,
  }) async {
    if (_downloadStatus == DataUiStatus.loading) return null;
    _downloadStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      final result = await request();
      _downloadStatus = DataUiStatus.loaded;
      CustomToast.showToast(successMessage, type: ToastType.success);
      notifyListeners();
      return result;
    } on ApiException catch (e) {
      _downloadStatus = DataUiStatus.error;
      CustomToast.showToast(e.message ?? failureMessage, type: ToastType.error);
    } catch (_) {
      _downloadStatus = DataUiStatus.error;
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    notifyListeners();
    return null;
  }

  // ── Audit history ─────────────────────────────────────────────────────────

  DataUiStatus _historyStatus = DataUiStatus.initial;
  String? _historyError;
  AuditHistoryByIdResponse<SalaryAdvanceHistoryByIdData>? _historyById;

  DataUiStatus get historyStatus => _historyStatus;
  String? get historyError => _historyError;
  AuditHistoryByIdResponse<SalaryAdvanceHistoryByIdData>? get historyById =>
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
      _historyError =
          'Network error. Please check your connection and try again.';
    }
    notifyListeners();
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetState() {
    _permissionStatus = DataUiStatus.initial;
    _permissions.clear();

    _detailsStatus = DataUiStatus.initial;
    _detailsError = null;
    _details = null;

    _statsStatus = DataUiStatus.initial;
    _statsError = null;
    _stats = null;

    _amortizationStatus = DataUiStatus.initial;
    _amortization = null;

    _disbursementsStatus = DataUiStatus.initial;
    _disbursementsError = null;
    _disbursements = null;

    _voiding = false;
    _downloadStatus = DataUiStatus.initial;
    _templates = null;

    _historyStatus = DataUiStatus.initial;
    _historyError = null;
    _historyById = null;

    resetErpPickers();
    notifyListeners();
  }
}
