import 'package:material_ui/material_ui.dart';

import '../../models/salaryAdvance/my_advance_models.dart';
import '../../models/salaryAdvance/salary_advance_details_models.dart';
import '../../repositories/salaryAdvanceRepositories/my_advance_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/general/show_toast_message.dart';
import 'my_advance_actions_mixin.dart';

/// State for the My Advances screen: the employee's whole portfolio (one call —
/// lifetime totals, next deduction and their advances split into active /
/// awaiting approval / history) and creating, submitting and deleting requests
/// from it. Editing is the form modal's and the details provider's business.
class MyAdvancesProvider extends ChangeNotifier with MyAdvanceActionsMixin {
  final MyAdvanceRepository _repository;

  MyAdvancesProvider({required MyAdvanceRepository repository})
    : _repository = repository;

  @override
  MyAdvanceRepository get myAdvanceRepository => _repository;

  // ── Portfolio ─────────────────────────────────────────────────────────────

  DataUiStatus _portfolioStatus = DataUiStatus.initial;
  String? _portfolioError;
  MyAdvancePortfolio? _portfolio;
  int? _selectedActiveId;

  DataUiStatus get portfolioStatus => _portfolioStatus;
  String? get portfolioError => _portfolioError;
  MyAdvancePortfolio? get portfolio => _portfolio;

  /// The employee's company; scopes the pay periods the form offers.
  int? get companyId => _portfolio?.companyId;

  /// The active advance whose schedule is on show: the one picked, else the
  /// first (a picked one that has since been recovered falls back too).
  MyAdvanceEntry? get selectedActive {
    final active = _portfolio?.active ?? const <MyAdvanceEntry>[];
    for (final entry in active) {
      if (entry.id == _selectedActiveId) return entry;
    }
    return active.isEmpty ? null : active.first;
  }

  void selectActive(int id) {
    if (_selectedActiveId == id) return;
    _selectedActiveId = id;
    notifyListeners();
  }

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
      _portfolioError = e.message ?? 'Failed to load your salary advances';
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
  Future<int?> createAdvance(Map<String, dynamic> payload) async {
    int? id;
    final ok = await runMyAdvanceMutation(
      () async => id = (await _repository.createAdvance(payload)).id,
      successMessage:
          'Advance request created. Submit it when you are ready for approval.',
      failureMessage: 'Failed to create the advance request',
    );
    if (!ok) return null;
    await fetchPortfolio(silent: true);
    return id;
  }

  @override
  Future<bool> updateAdvance(int id, Map<String, dynamic> payload) async {
    final ok = await super.updateAdvance(id, payload);
    if (ok) await fetchPortfolio(silent: true);
    return ok;
  }

  @override
  Future<bool> submitAdvance(int id) async {
    final ok = await super.submitAdvance(id);
    if (ok) await fetchPortfolio(silent: true);
    return ok;
  }

  @override
  Future<bool> deleteAdvance(int id) async {
    final ok = await super.deleteAdvance(id);
    if (ok) await fetchPortfolio(silent: true);
    return ok;
  }

  /// The portfolio rows are a summary shape, so the full record is fetched
  /// before the edit form opens. Null (and a toast) if that fails.
  Future<SalaryAdvanceDetailModel?> fetchForEdit(int id) async {
    try {
      return await _repository.fetchDetails(id);
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to open the advance request',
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
    _selectedActiveId = null;
    notifyListeners();
  }
}
