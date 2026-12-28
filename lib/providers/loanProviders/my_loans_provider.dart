
import '../../models/loan/loan_details_models.dart';
import '../../models/loan/my_loan_models.dart';
import '../../repositories/loanRepositories/my_loan_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/general/show_toast_message.dart';
import 'my_loan_actions_mixin.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// State for the My Loans screen: the employee's whole portfolio (one call —
/// lifetime totals, next deduction and their loans split into active / awaiting
/// approval / history) and creating, submitting and deleting requests from it.
/// Editing is the form modal's and the details provider's business.
class MyLoansProvider extends SafeChangeNotifier with MyLoanActionsMixin {
  final MyLoanRepository _repository;

  MyLoansProvider({required MyLoanRepository repository})
    : _repository = repository;

  @override
  MyLoanRepository get myLoanRepository => _repository;

  // ── Portfolio ─────────────────────────────────────────────────────────────

  DataUiStatus _portfolioStatus = DataUiStatus.initial;
  String? _portfolioError;
  MyLoanPortfolio? _portfolio;

  DataUiStatus get portfolioStatus => _portfolioStatus;
  String? get portfolioError => _portfolioError;
  MyLoanPortfolio? get portfolio => _portfolio;

  /// The employee's company; scopes the loan types the form offers.
  int? get companyId => _portfolio?.companyId;

  /// [silent] keeps what is on screen while refetching (after an action),
  /// instead of flipping the whole page back to a skeleton.
  Future<void> fetchPortfolio({bool silent = false}) async {
    if (_portfolioStatus == DataUiStatus.loading && !silent) return;
    if (!silent) {
      _portfolioStatus = DataUiStatus.loading;
      _portfolioError = null;
      notifyListeners();
    }

    try {
      _portfolio = await _repository.fetchPortfolio();
      _portfolioStatus = DataUiStatus.loaded;
      _portfolioError = null;
    } on ApiException catch (e) {
      if (!silent) _portfolio = null;
      _portfolioStatus = DataUiStatus.error;
      _portfolioError = e.message ?? 'Failed to load your loans';
    } catch (_) {
      if (!silent) _portfolio = null;
      _portfolioStatus = DataUiStatus.error;
      _portfolioError =
          'Network error. Please check your connection and try again.';
    } finally {
      notifyListeners();
    }
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  /// Creates a Draft and returns its id, or null on failure. Refetches the
  /// portfolio on success.
  Future<int?> createLoan(Map<String, dynamic> payload) async {
    int? id;
    final ok = await runMyLoanMutation(
      () async => id = (await _repository.createLoan(payload)).id,
      successMessage:
          'Loan request created. Submit it when you are ready for approval.',
      failureMessage: 'Failed to create the loan request',
    );
    if (!ok) return null;
    await fetchPortfolio(silent: true);
    return id;
  }

  @override
  Future<bool> updateLoan(int id, Map<String, dynamic> payload) async {
    final ok = await super.updateLoan(id, payload);
    if (ok) await fetchPortfolio(silent: true);
    return ok;
  }

  @override
  Future<bool> submitLoan(int id) async {
    final ok = await super.submitLoan(id);
    if (ok) await fetchPortfolio(silent: true);
    return ok;
  }

  @override
  Future<bool> deleteLoan(int id) async {
    final ok = await super.deleteLoan(id);
    if (ok) await fetchPortfolio(silent: true);
    return ok;
  }

  /// The portfolio rows are a summary shape (no reason, purpose or remarks), so
  /// the full record is fetched before the edit form opens. Null (and a toast)
  /// if that fails.
  Future<LoanDetailModel?> fetchForEdit(int id) async {
    try {
      return await _repository.fetchDetails(id);
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to open the loan request',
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

  void resetState() {
    resetPermissions();
    _portfolioStatus = DataUiStatus.initial;
    _portfolioError = null;
    _portfolio = null;
    notifyListeners();
  }
}
