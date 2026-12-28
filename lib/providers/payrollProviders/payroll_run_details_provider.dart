import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../models/audit_history_models.dart';
import '../../models/payroll/payroll_disbursement_models.dart';
import '../../models/payroll/payroll_run_models.dart';
import '../../repositories/payrollRepositories/payroll_run_repository.dart';
import '../../repositories/payrollRepositories/tax_summary_repository.dart'
    show TaxExportFormat;
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/general/show_toast_message.dart';
import 'payroll_run_provider.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

const String _networkError =
    'Network error. Please check your connection and try again.';

/// The Vouchers tile of a run's Overview: the whole ledger position in one
/// figure, worst news first.
typedef PayrollRunVoucherSummary = ({
  String value,
  String detail,

  /// `danger`, `warning`, `success` or `muted`.
  String tone,
});

/// State of one Payroll Run page.
///
/// **Route-scoped, not app-wide:** `PayrollRunDetailsScreen` creates it, so a
/// run opened from the disbursement page, a pay period or a bank advice has
/// its own state and nothing of another run is on screen while it loads.
///
/// The page reads several independent endpoints. Only the run itself can fail
/// the page; the vouchers, advices, ERP readiness, cost-centre coverage and the
/// three warning banners each fall back to "nothing to show", because the run
/// must still render when the ledger (or a permission) is out of reach.
class PayrollRunDetailsProvider extends SafeChangeNotifier {
  final PayrollRunRepository _repository;
  final int runId;

  PayrollRunDetailsProvider({
    required PayrollRunRepository repository,
    required this.runId,
    PayrollRunPermissions? permissions,
    Duration pollInterval = const Duration(seconds: 3),
  }) : _repository = repository,
       _pollInterval = pollInterval,
       permissions = permissions ?? PayrollRunPermissions();

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _pollTimer?.cancel();
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  // ── Permissions ───────────────────────────────────────────────────────────

  final PayrollRunPermissions permissions;
  DataUiStatus _permissionStatus = DataUiStatus.initial;

  /// `loading` until the (forced) check has answered, so the screen shows a
  /// spinner instead of flashing the no-permission view.
  DataUiStatus get permissionStatus => _permissionStatus;
  bool get hasViewPermission => permissions.view;

  Future<void> checkPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    _notify();
    await permissions.check(context, forceRefresh: forceRefresh);
    _permissionStatus = DataUiStatus.loaded;
    _notify();
  }

  // ── The run ───────────────────────────────────────────────────────────────

  DataUiStatus _detailsStatus = DataUiStatus.initial;
  String? _detailsError;
  PayrollRunDetail? _details;
  int _detailsToken = 0;

  DataUiStatus get detailsStatus => _detailsStatus;
  String? get detailsError => _detailsError;
  PayrollRunDetail? get details => _details;

  /// Loads the run. [silent] keeps what is on screen while it reloads.
  Future<void> fetchDetails({bool silent = false}) async {
    final token = ++_detailsToken;
    if (!silent || _details == null) {
      _detailsStatus = DataUiStatus.loading;
      _detailsError = null;
      _notify();
    }

    try {
      final result = await _repository.fetchDetails(runId);
      if (token != _detailsToken || _disposed) return;
      _details = result;
      _detailsStatus = DataUiStatus.loaded;
      _detailsError = null;
    } on ApiException catch (e) {
      if (token != _detailsToken) return;
      // A failed refresh keeps the last good page and reports on top of it.
      if (_details == null) _detailsStatus = DataUiStatus.error;
      _detailsError = e.message ?? 'Failed to load the payroll run';
    } catch (_) {
      if (token != _detailsToken) return;
      if (_details == null) _detailsStatus = DataUiStatus.error;
      _detailsError = _networkError;
    }
    _syncPolling();
    _notify();
  }

  // ── Polling while the calculation runs ────────────────────────────────────

  final Duration _pollInterval;
  Timer? _pollTimer;

  /// A PROCESSING run is re-read every few seconds until it settles.
  void _syncPolling() {
    final processing = _details?.isCalculating ?? false;
    if (processing && _pollTimer == null && !_disposed) {
      _pollTimer = Timer.periodic(_pollInterval, (_) async {
        final wasProcessing = _details?.isCalculating ?? false;
        await fetchDetails(silent: true);
        if (wasProcessing && !(_details?.isCalculating ?? false)) {
          await fetchSecondary();
        }
      });
    } else if (!processing) {
      _pollTimer?.cancel();
      _pollTimer = null;
    }
  }

  // ── Vouchers / advices / readiness / coverage ─────────────────────────────

  DataUiStatus _vouchersStatus = DataUiStatus.initial;
  PayrollRunVouchers? _vouchers;
  bool _retryingVouchers = false;

  DataUiStatus _advicesStatus = DataUiStatus.initial;
  List<PayrollBankAdvice> _advices = const [];

  PayrollErpReadiness? _readiness;
  PayrollRunCoverage? _coverage;
  bool _coverageLoading = false;

  DataUiStatus get vouchersStatus => _vouchersStatus;

  /// `null` when the ledger could not be read.
  PayrollRunVouchers? get vouchers => _vouchers;
  bool get isRetryingVouchers => _retryingVouchers;
  DataUiStatus get advicesStatus => _advicesStatus;
  List<PayrollBankAdvice> get advices => _advices;

  /// ERP's answer to "can this company pay anyone". `null` until read, and
  /// `null` again if the read fails — deliberately different from "not ready".
  PayrollErpReadiness? get readiness => _readiness;
  PayrollRunCoverage? get coverage => _coverage;
  bool get isCoverageLoading => _coverageLoading;

  List<PayrollCoverageEmployee> get unassignedEmployees =>
      _coverage?.unassigned ?? const [];

  /// ERP has said, in so many words, that this company cannot be paid. The
  /// gate fails **open**: an older ERP or an unreachable one is not evidence
  /// of a misconfiguration, and the server still refuses an unpayable run.
  bool get cannotDisburse => _readiness?.blocksPayment ?? false;
  List<String> get disbursementBlockers => _readiness?.blockers ?? const [];

  Future<void> fetchVouchers() async {
    _vouchersStatus = DataUiStatus.loading;
    _notify();
    try {
      _vouchers = await _repository.fetchVouchers(runId);
    } catch (_) {
      _vouchers = null;
    }
    _vouchersStatus = DataUiStatus.loaded;
    _notify();
  }

  Future<void> fetchAdvices() async {
    _advicesStatus = DataUiStatus.loading;
    _notify();
    try {
      _advices = await _repository.fetchAdvices(runId);
    } catch (_) {
      _advices = const [];
    }
    _advicesStatus = _advices.isEmpty
        ? DataUiStatus.empty
        : DataUiStatus.loaded;
    _notify();
  }

  Future<void> fetchReadiness() async {
    final companyId = _details?.companyId;
    if (companyId == null) return;
    try {
      _readiness = await _repository.fetchErpReadiness(companyId);
    } catch (_) {
      _readiness = null;
    }
    _notify();
  }

  /// Only a calculated or finalized run is checked: that is when finalizing
  /// (or the accrual that follows approval) can be refused over it.
  Future<void> fetchCoverage() async {
    if (!(_details?.needsCoverage ?? false)) {
      _coverage = null;
      _notify();
      return;
    }
    _coverageLoading = true;
    _notify();
    try {
      _coverage = await _repository.fetchCoverage(runId);
    } catch (_) {
      _coverage = null;
    }
    _coverageLoading = false;
    _notify();
  }

  // ── Warnings ──────────────────────────────────────────────────────────────

  PayrollCalculationSkips? _skips;
  PayrollSyncIssues? _syncIssues;
  PayrollEmergencyRecords? _emergency;
  List<String> _calculationNotices = const [];

  /// Employees the last calculation skipped (stored server-side).
  PayrollCalculationSkips? get skips => _skips;

  /// Inputs that changed after the run was calculated.
  PayrollSyncIssues? get syncIssues => _syncIssues;
  PayrollEmergencyRecords? get emergency => _emergency;

  /// Run-level conditions from the last calculate answer. Kept apart from the
  /// skipped employees: these cost money without skipping anybody.
  List<String> get calculationNotices => _calculationNotices;

  void dismissCalculationNotices() {
    _calculationNotices = const [];
    _notify();
  }

  Future<void> fetchSkips() async {
    try {
      _skips = await _repository.fetchSkips(runId);
    } catch (_) {
      _skips = null;
    }
    _notify();
  }

  Future<void> fetchSyncIssues() async {
    if (!(_details?.needsCoverage ?? false)) {
      _syncIssues = null;
      _notify();
      return;
    }
    try {
      _syncIssues = await _repository.fetchSyncIssues(runId);
    } catch (_) {
      _syncIssues = null;
    }
    _notify();
  }

  Future<void> fetchEmergency() async {
    try {
      _emergency = await _repository.fetchEmergencyRecords(runId);
    } catch (_) {
      // No emergency permission, or nothing to say: the banner stays away.
      _emergency = null;
    }
    _notify();
  }

  /// Everything but the run itself. Call after the run is loaded: several of
  /// these read its company or status.
  Future<void> fetchSecondary() async {
    if (_details == null) return;
    await Future.wait([
      fetchVouchers(),
      fetchAdvices(),
      fetchReadiness(),
      fetchCoverage(),
      fetchSkips(),
      fetchSyncIssues(),
      fetchEmergency(),
    ]);
  }

  /// The first load of the page.
  Future<void> load() async {
    await fetchDetails();
    await fetchSecondary();
  }

  /// Pull-to-refresh and "something changed": the page stays on screen.
  Future<void> refresh() async {
    await fetchDetails(silent: true);
    await fetchSecondary();
  }

  // ── Derived ───────────────────────────────────────────────────────────────

  PayrollRunVoucherSummary voucherSummary(String Function(num) money) {
    final v = _vouchers;
    if (v != null && v.hasFailure) {
      return (
        value: 'Failed',
        detail: 'a posting was rejected by ERP',
        tone: 'danger',
      );
    }
    final raised = v?.raisedCount ?? 0;
    if (v == null || raised == 0) {
      return (
        value: 'None',
        detail: 'accrual posts on approval',
        tone: 'muted',
      );
    }
    if (v.awaitingPostingCount > 0) {
      return (
        value: '${v.awaitingPostingCount} pending',
        detail: '${money(v.totalAwaitingPosting)} not yet posted',
        tone: 'warning',
      );
    }
    return (
      value: '$raised posted',
      detail: money(v.totalPosted),
      tone: 'success',
    );
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  bool _busy = false;

  /// A workflow action (calculate, finalize, …) is in flight.
  bool get isBusy => _busy;

  /// Every action waits while the calculation runs or another action does.
  bool get actionsLocked => _busy || (_details?.isCalculating ?? false);

  Future<bool> _run(
    Future<void> Function() action, {
    required String failure,
    String? success,
  }) async {
    if (_busy) return false;
    _busy = true;
    _notify();
    bool ok = false;
    try {
      await action();
      ok = true;
      if (success != null) {
        CustomToast.showToast(success, type: ToastType.success);
      }
    } on ApiException catch (e) {
      CustomToast.showToast(e.message ?? failure, type: ToastType.error);
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    _busy = false;
    _notify();
    return ok;
  }

  /// Renames the run or changes its notes. The scope (company, locations, pay
  /// period) is re-sent as it is, as the web does.
  Future<bool> updateRun({
    required String runName,
    required String notes,
  }) async {
    final run = _details;
    if (run == null) return false;
    final ok = await _run(
      () => _repository.updateRun(runId, {
        'company': run.companyId,
        'location': [for (final l in run.locations) l.id],
        'pay_period': run.payPeriodId,
        'run_name': runName,
        'notes': notes,
      }),
      failure: 'Failed to update the payroll run',
      success: 'Payroll run updated successfully',
    );
    if (ok) await fetchDetails(silent: true);
    return ok;
  }

  Future<bool> deleteRun() => _run(
    () => _repository.deleteRun(runId),
    failure: 'Failed to delete the payroll run',
    success: 'Payroll run deleted successfully',
  );

  /// Calculates (or recalculates) the run. A calculation that skipped people
  /// or raised a run-level condition is still a success — it says so, and the
  /// page shows the detail.
  Future<bool> calculate(
    PayrollRunCalculationOptions options, {
    required bool isRecalculate,
  }) async {
    final word = isRecalculate ? 'Recalculation' : 'Calculation';
    PayrollRunCalculationResult? result;
    final ok = await _run(() async {
      result = await _repository.calculate(runId, options.toJson());
    }, failure: 'Failed to run the calculation');
    if (!ok || result == null) return false;

    _calculationNotices = result!.warnings;
    if (result!.isClean) {
      CustomToast.showToast(
        '$word completed successfully',
        type: ToastType.success,
      );
    } else {
      final parts = [
        if (result!.skipped.isNotEmpty)
          '${result!.skipped.length} employee(s) were skipped',
        if (result!.warnings.isNotEmpty)
          '${result!.warnings.length} thing(s) need a look',
      ];
      CustomToast.showToast(
        '$word completed, but ${parts.join(' and ')}.',
        type: ToastType.warning,
      );
    }
    await refresh();
    return true;
  }

  /// Finalizes the run. A refusal is usually the cost-centre check, so the
  /// coverage is re-read to show who it named.
  Future<bool> finalize() async {
    final ok = await _run(
      () => _repository.finalize(runId),
      failure: 'Failed to finalize the payroll run',
      success: 'Payroll run finalized successfully',
    );
    if (ok) {
      await refresh();
    } else {
      await fetchCoverage();
    }
    return ok;
  }

  /// Re-attempts a voucher ERP refused. Posting runs in the background, so a
  /// success means "queued": the vouchers are reloaded to show what ERP said.
  Future<void> retryVouchers() async {
    if (_retryingVouchers) return;
    _retryingVouchers = true;
    _notify();
    try {
      final result = await _repository.retryVouchers(runId);
      CustomToast.showToast(
        result.message.isEmpty ? 'Voucher posting queued.' : result.message,
        type: result.queuedCount > 0 ? ToastType.success : ToastType.warning,
      );
      await fetchVouchers();
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Could not retry the voucher posting',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    _retryingVouchers = false;
    _notify();
  }

  /// [snooze] hides the skip for 24 hours; otherwise until the next
  /// calculation.
  Future<bool> dismissSkip(int skipId, {required bool snooze}) async {
    final ok = await _run(
      () => _repository.dismissSkip(skipId, snooze ? 'snooze' : 'dismiss'),
      failure: 'Could not dismiss',
      success: snooze
          ? 'Snoozed for 24 hours.'
          : 'Dismissed until the next calculation.',
    );
    if (ok) await fetchSkips();
    return ok;
  }

  /// [snooze] hides the change for 24 hours; otherwise until it changes again.
  Future<bool> dismissSyncIssue(int issueId, {required bool snooze}) async {
    final ok = await _run(
      () =>
          _repository.dismissSyncIssue(issueId, snooze ? 'snooze' : 'dismiss'),
      failure: 'Could not dismiss',
      success: snooze
          ? 'Snoozed for 24 hours.'
          : 'Dismissed until it changes again.',
    );
    if (ok) await fetchSyncIssues();
    return ok;
  }

  /// Recalculates the employees whose inputs changed, from their current
  /// inputs. Manual edits on their records in this run are discarded.
  Future<bool> recalculateAffected() async {
    final ids = _syncIssues?.recalculableRecordIds ?? const <int>[];
    if (ids.isEmpty) return false;
    final ok = await _run(
      () => _repository.recalculateRecords(ids),
      failure: 'Recalculation failed',
      success: 'Recalculated ${ids.length} employee(s).',
    );
    if (ok) await refresh();
    return ok;
  }

  // ── Run exports ───────────────────────────────────────────────────────────

  bool _exporting = false;
  bool get isExporting => _exporting;

  /// Downloads one of the run's reports. Answers the saved file's name, or
  /// `null` with the refusal already toasted.
  Future<String?> exportRun({
    required PayrollRunExportType type,
    required TaxExportFormat format,
    required bool systemGenerated,
    List<int> locationIds = const [],
    List<String> employeeIds = const [],
    List<String> excludeEmployeeIds = const [],
    bool includeZeroTax = false,
    List<int> compareRunIds = const [],
    bool singleTable = false,
  }) async {
    final run = _details;
    if (run == null || run.companyId == null || _exporting) return null;
    _exporting = true;
    _notify();

    String? fileName;
    try {
      final result = await _repository.download(
        url: _repository.buildRunExportUrl(
          type: type,
          format: format,
          companyId: run.companyId!,
          runId: runId,
          systemGenerated: systemGenerated,
          locationIds: locationIds,
          employeeIds: employeeIds,
          excludeEmployeeIds: excludeEmployeeIds,
          includeZeroTax: includeZeroTax,
          compareRunIds: compareRunIds,
          singleTable: singleTable,
        ),
        name: '${type.name}_${run.runName.replaceAll(RegExp(r'\W+'), '_')}',
        format: format,
      );
      fileName = result.fileName;
      CustomToast.showToast(
        'Saved $fileName to Downloads',
        type: ToastType.success,
      );
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Export failed',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast('Export failed', type: ToastType.error);
    }
    _exporting = false;
    _notify();
    return fileName;
  }

  // ── History ───────────────────────────────────────────────────────────────

  DataUiStatus _historyStatus = DataUiStatus.initial;
  String? _historyError;
  AuditHistoryByIdResponse<PayrollRunHistoryByIdData>? _history;

  DataUiStatus get historyStatus => _historyStatus;
  String? get historyError => _historyError;
  AuditHistoryByIdResponse<PayrollRunHistoryByIdData>? get history => _history;

  Future<void> fetchHistory() async {
    _historyStatus = DataUiStatus.loading;
    _historyError = null;
    _notify();
    try {
      final result = await _repository.fetchHistoryById(runId);
      _history = result;
      _historyStatus = result.history.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (e) {
      _history = null;
      _historyStatus = DataUiStatus.error;
      _historyError = e.message ?? 'Failed to load history';
    } catch (_) {
      _history = null;
      _historyStatus = DataUiStatus.error;
      _historyError = _networkError;
    }
    _notify();
  }
}
