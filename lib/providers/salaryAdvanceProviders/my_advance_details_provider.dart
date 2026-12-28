
import '../../models/salaryAdvance/my_advance_models.dart';
import '../../models/salaryAdvance/salary_advance_details_models.dart';
import '../../repositories/salaryAdvanceRepositories/my_advance_repository.dart';
import '../../services/download_manager.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/general/show_toast_message.dart';
import 'my_advance_actions_mixin.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// State for one of the employee's own advances. Scoped to its route (like the
/// management details provider) so the page owns its state and a record opened
/// from the list never changes what the list shows.
///
/// Two independent slices load together: the advance itself (`fetch_advance`,
/// which carries the approval chain) and the portfolio, which is the only place
/// an employee can read their recovery schedule from — `employee-statistics`
/// belongs to `salary-advance-management`, which they do not hold. A failure in
/// one leaves the other usable.
class MyAdvanceDetailsProvider extends SafeChangeNotifier
    with MyAdvanceActionsMixin {
  // A download can finish after the page has closed; by then the provider is
  // disposed and must not notify.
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

  final MyAdvanceRepository _repository;

  MyAdvanceDetailsProvider({required MyAdvanceRepository repository})
    : _repository = repository;

  @override
  MyAdvanceRepository get myAdvanceRepository => _repository;

  // ── Company (for the edit form's pay periods) ─────────────────────────────

  int? _argCompanyId;

  /// The employee's company: the one the page was opened with, else the one the
  /// portfolio reported.
  int? get companyId => _argCompanyId ?? _portfolio?.companyId;

  void setCompanyId(int? id) => _argCompanyId = id;

  // ── Details ───────────────────────────────────────────────────────────────

  DataUiStatus _detailsStatus = DataUiStatus.initial;
  String? _detailsError;
  SalaryAdvanceDetailModel? _details;

  DataUiStatus get detailsStatus => _detailsStatus;
  String? get detailsError => _detailsError;
  SalaryAdvanceDetailModel? get details => _details;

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
      _detailsError = e.message ?? 'Failed to load your salary advance';
    } catch (_) {
      _detailsStatus = DataUiStatus.error;
      _detailsError =
          'Network error. Please check your connection and try again.';
    } finally {
      notifyListeners();
    }
  }

  // ── Recovery schedule (from the portfolio) ────────────────────────────────

  DataUiStatus _portfolioStatus = DataUiStatus.initial;
  String? _portfolioError;
  MyAdvancePortfolio? _portfolio;

  DataUiStatus get portfolioStatus => _portfolioStatus;
  String? get portfolioError => _portfolioError;

  /// This advance's row of the portfolio. Only an active advance carries a
  /// schedule; null until the portfolio loads or if it failed.
  MyAdvanceEntry? portfolioEntry(int id) => _portfolio?.find(id);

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
      _portfolioError = e.message ?? 'Failed to load the recovery schedule';
    } catch (_) {
      _portfolio = null;
      _portfolioStatus = DataUiStatus.error;
      _portfolioError =
          'Network error. Please check your connection and try again.';
    } finally {
      notifyListeners();
    }
  }

  /// Both slices at once — they don't depend on each other.
  Future<void> loadAll(int id) {
    return Future.wait([
      fetchDetails(id, force: true),
      fetchPortfolio(force: true),
    ]);
  }

  // ── Mutations ─────────────────────────────────────────────────────────────

  /// The schedule is derived from amount, installments and start period, so an
  /// edit refetches both slices.
  @override
  Future<bool> updateAdvance(int id, Map<String, dynamic> payload) async {
    final ok = await super.updateAdvance(id, payload);
    if (ok) await loadAll(id);
    return ok;
  }

  /// Submitting moves the advance to Pending and out of the employee's hands.
  Future<bool> submit(int id) async {
    final ok = await submitAdvance(id);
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
        'Advance application downloaded successfully',
        type: ToastType.success,
      );
      notifyListeners();
      return result;
    } on ApiException catch (e) {
      _downloadStatus = DataUiStatus.error;
      CustomToast.showToast(
        e.message ?? 'Failed to download your advance application',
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
    _downloadStatus = DataUiStatus.initial;
    _templates = null;
    notifyListeners();
  }
}
