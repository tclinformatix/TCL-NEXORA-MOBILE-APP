import 'package:material_ui/material_ui.dart';

import '../../models/loan/loan_details_models.dart';
import '../../models/loan/my_loan_models.dart';
import '../../models/salaryAdvance/salary_advance_details_models.dart';
import '../../repositories/loanRepositories/my_loan_repository.dart';
import '../../services/download_manager.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/general/show_toast_message.dart';
import 'my_loan_actions_mixin.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// State for one of the employee's own loans. Scoped to its route (like the
/// management details provider) so the page owns its state and a record opened
/// from the list never changes what the list shows.
///
/// Three independent slices load together: the loan itself (`details/`, which
/// carries the approval chain), the portfolio — the only place an employee can
/// read their repayment schedule from, since `employee-statistics` belongs to
/// `loan-management`, which they do not hold — and the amortization table.
/// A failure in one leaves the others usable.
class MyLoanDetailsProvider extends SafeChangeNotifier with MyLoanActionsMixin {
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

  final MyLoanRepository _repository;

  MyLoanDetailsProvider({required MyLoanRepository repository})
    : _repository = repository;

  @override
  MyLoanRepository get myLoanRepository => _repository;

  // ── Company (for the edit form's loan types) ──────────────────────────────

  int? _argCompanyId;

  /// The employee's company: the one the page was opened with, else the loan's
  /// own, else the one the portfolio reported.
  int? get companyId =>
      _argCompanyId ?? _details?.companyId ?? _portfolio?.companyId;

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
      _detailsError = e.message ?? 'Failed to load your loan';
    } catch (_) {
      _detailsStatus = DataUiStatus.error;
      _detailsError =
          'Network error. Please check your connection and try again.';
    } finally {
      notifyListeners();
    }
  }

  // ── Repayment schedule (from the portfolio) ───────────────────────────────

  DataUiStatus _portfolioStatus = DataUiStatus.initial;
  String? _portfolioError;
  MyLoanPortfolio? _portfolio;

  DataUiStatus get portfolioStatus => _portfolioStatus;
  String? get portfolioError => _portfolioError;

  /// This loan's row of the portfolio. Only an active loan carries a schedule;
  /// null until the portfolio loads or if it failed.
  MyLoanEntry? portfolioEntry(int id) => _portfolio?.find(id);

  Future<void> fetchPortfolio({bool force = false}) async {
    if (!force && _portfolioStatus == DataUiStatus.loading) return;
    _portfolioStatus = DataUiStatus.loading;
    _portfolioError = null;
    notifyListeners();

    try {
      _portfolio = await _repository.fetchPortfolio();
      _portfolioStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _portfolio = null;
      _portfolioStatus = DataUiStatus.error;
      _portfolioError = e.message ?? 'Failed to load the repayment schedule';
    } catch (_) {
      _portfolio = null;
      _portfolioStatus = DataUiStatus.error;
      _portfolioError =
          'Network error. Please check your connection and try again.';
    } finally {
      notifyListeners();
    }
  }

  // ── Amortization (only when the company charges interest) ─────────────────

  DataUiStatus _amortizationStatus = DataUiStatus.initial;
  LoanAmortization? _amortization;

  DataUiStatus get amortizationStatus => _amortizationStatus;

  /// Null until fetched, or when it failed — a loan with no schedule is the
  /// normal case, so the tab is offered only when `amortization?.hasSchedule`.
  LoanAmortization? get amortization => _amortization;

  Future<void> fetchAmortization(int id, {bool force = false}) async {
    if (!force && _amortizationStatus == DataUiStatus.loading) return;
    _amortizationStatus = DataUiStatus.loading;
    notifyListeners();

    try {
      _amortization = await _repository.fetchInstallmentSchedule(id);
      _amortizationStatus = DataUiStatus.loaded;
    } catch (_) {
      _amortization = null;
      _amortizationStatus = DataUiStatus.error;
    } finally {
      notifyListeners();
    }
  }

  /// All slices at once — they don't depend on each other.
  Future<void> loadAll(int id) {
    return Future.wait([
      fetchDetails(id, force: true),
      fetchPortfolio(force: true),
      fetchAmortization(id, force: true),
    ]);
  }

  // ── Mutations ─────────────────────────────────────────────────────────────

  /// The schedule is derived from amount, installments and start date, so an
  /// edit refetches every slice.
  @override
  Future<bool> updateLoan(int id, Map<String, dynamic> payload) async {
    final ok = await super.updateLoan(id, payload);
    if (ok) await loadAll(id);
    return ok;
  }

  /// Submitting moves the loan to Pending and out of the employee's hands.
  Future<bool> submit(int id) async {
    final ok = await submitLoan(id);
    if (ok) await loadAll(id);
    return ok;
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

  Future<DownloadResult?> downloadApplication(int id, {int? templateId}) async {
    if (_downloadStatus == DataUiStatus.loading) return null;
    _downloadStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      final result = await _repository.downloadApplicationPdf(
        id,
        templateId: templateId,
      );
      _downloadStatus = DataUiStatus.loaded;
      CustomToast.showToast(
        'Loan application downloaded successfully',
        type: ToastType.success,
      );
      notifyListeners();
      return result;
    } on ApiException catch (e) {
      _downloadStatus = DataUiStatus.error;
      CustomToast.showToast(
        e.message ?? 'Failed to download your loan application',
        type: ToastType.error,
      );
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

  void resetState() {
    resetPermissions();
    _detailsStatus = DataUiStatus.initial;
    _detailsError = null;
    _details = null;
    _portfolioStatus = DataUiStatus.initial;
    _portfolioError = null;
    _portfolio = null;
    _amortizationStatus = DataUiStatus.initial;
    _amortization = null;
    _downloadStatus = DataUiStatus.initial;
    _templates = null;
    notifyListeners();
  }
}
