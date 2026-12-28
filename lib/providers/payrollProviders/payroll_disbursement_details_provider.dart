import 'package:dio/dio.dart' show CancelToken;
import 'package:material_ui/material_ui.dart';

import '../../models/payroll/payroll_disbursement_models.dart';
import '../../models/payroll/payroll_disbursement_settings_models.dart';
import '../../models/payroll/payroll_run_models.dart'
    show PayrollEmergencyRecords;
import '../../repositories/payrollRepositories/payroll_disbursement_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/general/show_toast_message.dart';
import '../salaryAdvanceProviders/salary_advance_erp_pickers_mixin.dart';
import '../selection_mode_mixin.dart';
import 'payroll_disbursement_provider.dart';
import '../common/paged_list.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// One payroll run from the disburser's side: who is still owed, who has been
/// paid, every payment made, the bank advices — and the writes that pay or
/// hold a salary.
///
/// The **To Pay** list is the working list (everyone owed something and not
/// held, narrowed to not-paid-yet / part-paid and by location). Its selection
/// mode ticks people **across pages and filters**; that is safe because the
/// server re-checks every one of them, so a salary paid or held since it was
/// ticked is refused rather than paid twice. The run's On Hold tab is a
/// separate [PayrollHoldsProvider] (the screen owns it).
class PayrollDisbursementDetailsProvider extends SafeChangeNotifier
    with SelectionModeMixin<String>, SalaryAdvanceErpPickersMixin {
  final PayrollDisbursementRepository _repository;

  PayrollDisbursementDetailsProvider({
    required PayrollDisbursementRepository repository,
    PayrollDisbursementPermissions? permissions,
  }) : _repository = repository,
       _permissions = permissions ?? PayrollDisbursementPermissions();

  @override
  ErpDisbursementLookups get erpRepository => _repository;

  /// Told after a hold was placed, so the screen can reload the On Hold tab.
  VoidCallback? onHoldsChanged;

  // ── Permissions ───────────────────────────────────────────────────────────

  final PayrollDisbursementPermissions _permissions;
  DataUiStatus _permissionStatus = DataUiStatus.initial;

  bool get hasViewPermission => _permissions.view;
  bool get hasMarkAsPayPermission => _permissions.markAsPay;
  bool get hasHoldPermission => _permissions.hold;
  bool get hasReleaseHoldPermission => _permissions.releaseHold;

  /// May raise a bank advice from the pay form.
  bool get canCreateAdvice => _permissions.adviceCreate;
  DataUiStatus get permissionStatus => _permissionStatus;

  Future<void> checkPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();
    await _permissions.check(context, forceRefresh: forceRefresh);
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  // ── The run ───────────────────────────────────────────────────────────────

  int? _runId;
  DataUiStatus _runStatus = DataUiStatus.initial;
  String? _runError;
  PayrollDisbursementRun? _run;

  int? get runId => _runId;
  DataUiStatus get runStatus => _runStatus;
  String? get runError => _runError;
  PayrollDisbursementRun? get run => _run;

  // ── Company extras: the defaults, ERP readiness ───────────────────────────

  PayrollDisbursementSettingsModel? _settings;
  PayrollErpReadiness? _erpReadiness;
  int? _extrasCompanyId;

  /// The company's disbursement defaults; `null` while unread or unreadable
  /// (the pay form then opens on its own defaults).
  PayrollDisbursementSettingsModel? get settings => _settings;
  PayrollErpReadiness? get erpReadiness => _erpReadiness;

  /// Paying is offered only on an approved run, to someone who may pay, for a
  /// company ERP can take a posting for.
  bool get canPay =>
      _run?.canDisburse == true &&
      hasMarkAsPayPermission &&
      _erpReadiness?.blocksPayment != true;

  bool get canHold => _run?.canDisburse == true && hasHoldPermission;

  // ── Bank advices ──────────────────────────────────────────────────────────

  DataUiStatus _advicesStatus = DataUiStatus.initial;
  String? _advicesError;
  List<PayrollBankAdvice> _advices = const [];

  DataUiStatus get advicesStatus => _advicesStatus;
  String? get advicesError => _advicesError;
  List<PayrollBankAdvice> get advices => _advices;
  List<PayrollBankAdvice> get issuedAdvices => [
    for (final a in _advices)
      if (a.isIssued) a,
  ];

  /// The letters a batch may be paid against: issued ones, and drafts (issued
  /// by the batch that pays them).
  List<PayrollBankAdvice> get attachableAdvices => [
    for (final a in _advices)
      if (a.isAttachable) a,
  ];

  // ── Hold reasons ──────────────────────────────────────────────────────────

  List<PayrollHoldCategory> _holdCategories = const [];
  List<PayrollHoldCategory> get holdCategories => _holdCategories;

  // ── Record lists ──────────────────────────────────────────────────────────

  late final toPay = PagedList<PayrollDisbursementRecord>(
    fetch: _toPayPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load who is left to pay',
  );
  late final paid = PagedList<PayrollDisbursementRecord>(
    fetch: _paidPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load who was paid',
  );
  late final payments = PagedList<PayrollDisbursementPayment>(
    fetch: _paymentsPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load the payments',
  );

  String _toPaySearch = '';
  String _paidSearch = '';
  String _paymentsSearch = '';

  String get toPaySearch => _toPaySearch;
  String get paidSearch => _paidSearch;
  String get paymentsSearch => _paymentsSearch;

  /// Whole-run size per state, from whichever record list answered last.
  Map<String, int> _counts = const {};
  Map<String, int> get counts => _counts;

  // Payroll groups of the run's company, for the group filter on both lists.
  // A screen filter only: the counts stay the whole run's.
  int? _groupsCompanyId;
  List<PayrollGroupOption> _payrollGroups = const [];
  List<PayrollGroupOption> get payrollGroups => _payrollGroups;

  /// Emergency requests open for this run's people and period; null when there
  /// is nothing to say (none, or no emergency permission).
  PayrollEmergencyRecords? _emergency;
  Set<String> _emergencyEmployeeIds = const {};
  PayrollEmergencyRecords? get emergency => _emergency;

  /// Whether paying this person's salary would settle an emergency request.
  bool hasEmergencyRequest(String employeeId) =>
      _emergencyEmployeeIds.contains(employeeId);

  // To Pay filters.
  String _toPayState = PayrollRecordState.payable;
  int? _toPayLocationId;
  int? _toPayGroupId;

  // Paid filters (`YYYY-MM-DD`, inclusive).
  String _paidStart = '';
  String _paidEnd = '';
  int? _paidLocationId;
  int? _paidGroupId;

  String get toPayState => _toPayState;
  int? get toPayLocationId => _toPayLocationId;
  int? get toPayGroupId => _toPayGroupId;
  int get toPayFilterCount =>
      (_toPayState != PayrollRecordState.payable ? 1 : 0) +
      (_toPayLocationId != null ? 1 : 0) +
      (_toPayGroupId != null ? 1 : 0);

  String get paidStart => _paidStart;
  String get paidEnd => _paidEnd;
  int? get paidLocationId => _paidLocationId;
  int? get paidGroupId => _paidGroupId;
  int get paidFilterCount =>
      (_paidStart.isNotEmpty ? 1 : 0) +
      (_paidEnd.isNotEmpty ? 1 : 0) +
      (_paidLocationId != null ? 1 : 0) +
      (_paidGroupId != null ? 1 : 0);

  void resetDataAndState() {
    _permissions
      ..view = false
      ..markAsPay = false
      ..hold = false
      ..releaseHold = false
      ..adviceCreate = false;
    _permissionStatus = DataUiStatus.initial;
    _runId = null;
    _runStatus = DataUiStatus.initial;
    _runError = null;
    _run = null;
    _settings = null;
    _erpReadiness = null;
    _extrasCompanyId = null;
    _groupsCompanyId = null;
    _payrollGroups = const [];
    _emergency = null;
    _emergencyEmployeeIds = const {};
    _toPayGroupId = null;
    _paidGroupId = null;
    _advicesStatus = DataUiStatus.initial;
    _advicesError = null;
    _advices = const [];
    _holdCategories = const [];
    toPay.reset();
    paid.reset();
    payments.reset();
    _toPaySearch = '';
    _paidSearch = '';
    _paymentsSearch = '';
    _counts = const {};
    _toPayState = PayrollRecordState.payable;
    _toPayLocationId = null;
    _paidStart = '';
    _paidEnd = '';
    _paidLocationId = null;
    _selectedRows.clear();
    _selectedAll = null;
    resetSelectionMode();
    resetErpPickers();
    _disbursing = false;
    _holding = false;
    _rosterLoading = false;
    _selectingAll = false;
    notifyListeners();
  }

  // ── Loading the run ───────────────────────────────────────────────────────

  /// Points the provider at a run before anything loads, so the tabs a screen
  /// builds while permissions are still being checked already know which run
  /// they belong to.
  void startRun(int runId) {
    _runId = runId;
  }

  Future<void> fetchRun(int runId, {bool silent = false}) async {
    _runId = runId;
    if (!silent || _run == null) {
      _runStatus = DataUiStatus.loading;
      notifyListeners();
    }
    _runError = null;

    try {
      _run = await _repository.fetchRun(runId);
      _runStatus = DataUiStatus.loaded;
      notifyListeners();
      await Future.wait([
        _loadCompanyExtras(_run!.company),
        _loadPayrollGroups(_run!.company),
        // Re-read each time: paying a salary resolves its request.
        _loadEmergency(runId),
      ]);
      return;
    } on ApiException catch (e) {
      _runStatus = DataUiStatus.error;
      _runError = e.message ?? 'Failed to load the payroll run';
    } catch (_) {
      _runStatus = DataUiStatus.error;
      _runError = 'Network error. Please check your connection and try again.';
    }
    notifyListeners();
  }

  Future<void> _loadEmergency(int runId) async {
    PayrollEmergencyRecords? records;
    try {
      records = await _repository.fetchEmergencyRecords(runId);
    } catch (_) {
      records = null;
    }
    if (runId != _runId) return;
    _emergency = records == null || records.isEmpty ? null : records;
    _emergencyEmployeeIds = {
      for (final group in _emergency?.groups ?? const [])
        for (final row in group.employees) row.employeeId,
    };
    notifyListeners();
  }

  /// The company's payroll groups, once per visit. Nothing depends on them: a
  /// failure (no permission to read them, say) just leaves the filter out.
  Future<void> _loadPayrollGroups(int companyId) async {
    if (_groupsCompanyId == companyId) return;
    _groupsCompanyId = companyId;
    try {
      _payrollGroups = await _repository.fetchPayrollGroups(companyId);
    } catch (_) {
      _payrollGroups = const [];
    }
    notifyListeners();
  }

  /// The defaults and ERP readiness are per company and change rarely, so
  /// they load once per visit. A failure leaves them unknown: the pay form
  /// opens on its own defaults and the server still refuses an unpayable batch.
  Future<void> _loadCompanyExtras(int companyId) async {
    if (_extrasCompanyId == companyId || !_permissions.markAsPay) return;
    _extrasCompanyId = companyId;
    final results = await Future.wait([
      _repository
          .fetchSettings(companyId: companyId)
          .then<Object?>((value) => value, onError: (_) => null),
      _repository
          .fetchErpReadiness(companyId)
          .then<Object?>((value) => value, onError: (_) => null),
    ]);
    _settings = results[0] as PayrollDisbursementSettingsModel?;
    _erpReadiness = results[1] as PayrollErpReadiness?;
    notifyListeners();
  }

  Future<void> fetchAdvices({bool silent = false}) async {
    final runId = _runId;
    if (runId == null) return;
    if (!silent || _advicesStatus == DataUiStatus.initial) {
      _advicesStatus = DataUiStatus.loading;
      notifyListeners();
    }
    _advicesError = null;
    try {
      // Latest raised first; the id breaks ties (and covers rows that carry no
      // `created_at`).
      _advices = [...await _repository.fetchBankAdvices(runId)]
        ..sort((a, b) {
          final byDate = (b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0))
              .compareTo(a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0));
          return byDate != 0 ? byDate : b.id.compareTo(a.id);
        });
      _advicesStatus = _advices.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (e) {
      _advicesStatus = DataUiStatus.error;
      _advicesError = e.message ?? 'Failed to load the bank advices';
    } catch (_) {
      _advicesStatus = DataUiStatus.error;
      _advicesError =
          'Network error. Please check your connection and try again.';
    }
    notifyListeners();
  }

  /// Everything on screen, after an action changed what the server holds.
  Future<void> refreshAfterChange() async {
    final runId = _runId;
    if (runId == null) return;
    await Future.wait([
      fetchRun(runId, silent: true),
      fetchAdvices(silent: true),
      if (toPay.status != DataUiStatus.initial) fetchToPay(silent: true),
      if (paid.status != DataUiStatus.initial) fetchPaid(silent: true),
      if (payments.status != DataUiStatus.initial) fetchPayments(silent: true),
    ]);
  }

  // ── To Pay ────────────────────────────────────────────────────────────────

  Future<PageResult<PayrollDisbursementRecord>> _toPayPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final result = await _repository.fetchRecords(
      _runId!,
      state: _toPayState,
      locationId: _toPayLocationId,
      payrollGroupId: _toPayGroupId,
      search: _toPaySearch,
      page: page,
      pageSize: pageSize,
      cancelToken: cancel,
    );
    if (result.counts.isNotEmpty) _counts = result.counts;
    return (
      items: result.records,
      count: result.page.count,
      totalPages: result.page.totalPages,
    );
  }

  Future<void> fetchToPay({bool silent = false}) async {
    if (_runId == null) return;
    await toPay.refresh(silent: silent);
  }

  Future<void> setToPayState(String state) async {
    if (state == _toPayState) return;
    _toPayState = state;
    await fetchToPay();
  }

  Future<void> setToPayLocation(int? id) async {
    _toPayLocationId = id;
    await fetchToPay();
  }

  Future<void> setToPayGroup(int? id) async {
    _toPayGroupId = id;
    await fetchToPay();
  }

  Future<void> resetToPayFilters() async {
    _toPayState = PayrollRecordState.payable;
    _toPayLocationId = null;
    _toPayGroupId = null;
    _toPaySearch = '';
    await fetchToPay();
  }

  Future<void> searchToPay(String query) {
    _toPaySearch = query.trim();
    return fetchToPay();
  }

  // ── Paid ──────────────────────────────────────────────────────────────────

  Future<PageResult<PayrollDisbursementRecord>> _paidPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final result = await _repository.fetchRecords(
      _runId!,
      state: PayrollRecordState.paid,
      locationId: _paidLocationId,
      payrollGroupId: _paidGroupId,
      startDate: _paidStart,
      endDate: _paidEnd,
      search: _paidSearch,
      page: page,
      pageSize: pageSize,
      cancelToken: cancel,
    );
    if (result.counts.isNotEmpty) _counts = result.counts;
    return (
      items: result.records,
      count: result.page.count,
      totalPages: result.page.totalPages,
    );
  }

  Future<void> fetchPaid({bool silent = false}) async {
    if (_runId == null) return;
    await paid.refresh(silent: silent);
  }

  Future<void> setPaidFilters({
    String? start,
    String? end,
    int? locationId,
    bool clearLocation = false,
  }) async {
    if (start != null) _paidStart = start;
    if (end != null) _paidEnd = end;
    if (clearLocation) {
      _paidLocationId = null;
    } else if (locationId != null) {
      _paidLocationId = locationId;
    }
    await fetchPaid();
  }

  Future<void> setPaidGroup(int? id) async {
    _paidGroupId = id;
    await fetchPaid();
  }

  Future<void> resetPaidFilters() async {
    _paidStart = '';
    _paidEnd = '';
    _paidLocationId = null;
    _paidGroupId = null;
    _paidSearch = '';
    await fetchPaid();
  }

  Future<void> searchPaid(String query) {
    _paidSearch = query.trim();
    return fetchPaid();
  }

  // ── Payments ──────────────────────────────────────────────────────────────

  Future<PageResult<PayrollDisbursementPayment>> _paymentsPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final result = await _repository.fetchPayments(
      _runId!,
      search: _paymentsSearch,
      page: page,
      pageSize: pageSize,
      cancelToken: cancel,
    );
    return (
      items: result.payments,
      count: result.page.count,
      totalPages: result.page.totalPages,
    );
  }

  Future<void> fetchPayments({bool silent = false}) async {
    if (_runId == null) return;
    await payments.refresh(silent: silent);
  }

  Future<void> searchPayments(String query) {
    _paymentsSearch = query.trim();
    return fetchPayments();
  }

  // ── Selection (To Pay) ────────────────────────────────────────────────────

  final Map<String, PayrollDisbursementRecord> _selectedRows = {};
  bool _selectingAll = false;

  /// What the last "Select all" covered: its filters, how many people matched
  /// them and who was ticked.
  ({Object filters, int total, Set<String> ids})? _selectedAll;

  /// Everyone ticked, across pages and filters.
  List<PayrollDisbursementRecord> get selectedRows =>
      _selectedRows.values.toList(growable: false);
  bool get selectingAll => _selectingAll;

  /// What the ticked people are still owed.
  double get selectedOutstanding =>
      _selectedRows.values.fold(0, (sum, r) => sum + r.outstanding);

  /// Every person the current filter matches is ticked. The ticks are kept
  /// across filters, so as many ticks as matches does not prove it: either the
  /// whole list is loaded, or a "Select all" under this filter covered it.
  bool get allMatchingSelected {
    if (toPay.status != DataUiStatus.loaded) return false;
    if (!toPay.items.every((r) => !r.isPayable || isSelected(r.employeeId))) {
      return false;
    }
    if (toPay.items.length >= toPay.count) return hasSelection;
    final all = _selectedAll;
    return all != null &&
        all.filters == _toPayFilters &&
        all.total >= toPay.count &&
        selectedIds.containsAll(all.ids);
  }

  bool get canSelect => canPay || canHold;

  void beginSelection([PayrollDisbursementRecord? record]) {
    if (!canSelect) return;
    enterSelectionMode(record?.employeeId);
    if (record != null) _selectedRows[record.employeeId] = record;
    notifyListeners();
  }

  void toggleRow(PayrollDisbursementRecord record) {
    if (!record.isPayable) return;
    toggleSelection(record.employeeId);
    if (isSelected(record.employeeId)) {
      _selectedRows[record.employeeId] = record;
    } else {
      _selectedRows.remove(record.employeeId);
    }
    notifyListeners();
  }

  void endSelection() {
    _selectedRows.clear();
    _selectedAll = null;
    exitSelectionMode();
  }

  void clearSelection() {
    _selectedRows.clear();
    _selectedAll = null;
    deselectAll();
  }

  /// Arriving from the run's record sheet with people already ticked there:
  /// ticks them here, whatever page they are on. Anyone no longer payable
  /// (paid, or on hold) is left out.
  Future<void> preselect(Set<String> employeeIds) async {
    final runId = _runId;
    if (runId == null || employeeIds.isEmpty || !canSelect) return;
    try {
      final everyone = await _repository.fetchRecords(
        runId,
        state: PayrollRecordState.payable,
      );
      final chosen = everyone.records.where(
        (r) => r.isPayable && employeeIds.contains(r.employeeId),
      );
      _selectedRows
        ..clear()
        ..addEntries(chosen.map((r) => MapEntry(r.employeeId, r)));
      if (_selectedRows.isEmpty) return;
      enterSelectionMode();
      selectAll(_selectedRows.keys);
    } catch (_) {
      // A selection that cannot be read just means nothing arrives ticked.
    }
  }

  /// Everything that narrows the To Pay list, to tell whether it changed.
  (int?, String, int?, int?, String) get _toPayFilters =>
      (_runId, _toPayState, _toPayLocationId, _toPayGroupId, _toPaySearch);

  /// Ticks everyone the current filter and search match, whatever page they
  /// are on, beside those ticked under other filters. When they are all ticked
  /// already, clears every tick.
  Future<void> toggleSelectAllMatching() async {
    if (allMatchingSelected) {
      clearSelection();
      return;
    }
    final runId = _runId;
    if (runId == null || _selectingAll) return;
    _selectingAll = true;
    notifyListeners();
    final asked = _toPayFilters;
    try {
      final everyone = await _repository.fetchRecords(
        runId,
        state: _toPayState,
        locationId: _toPayLocationId,
        payrollGroupId: _toPayGroupId,
        search: _toPaySearch,
      );
      // The filter moved on while this was loading: these are no longer the
      // people on screen, so ticking them would pay the wrong ones.
      if (asked != _toPayFilters) {
        _selectingAll = false;
        notifyListeners();
        return;
      }
      final matching = {
        for (final r in everyone.records)
          if (r.isPayable) r.employeeId: r,
      };
      _selectedRows.addAll(matching);
      _selectedAll = (
        filters: asked,
        total: everyone.records.length,
        ids: matching.keys.toSet(),
      );
      selectAll(_selectedRows.keys.toList());
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Could not select everyone',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    _selectingAll = false;
    notifyListeners();
  }

  // ── Paying ────────────────────────────────────────────────────────────────

  bool _disbursing = false;
  bool _rosterLoading = false;
  bool get disbursing => _disbursing;
  bool get rosterLoading => _rosterLoading;

  /// The whole run, for the pay form: it builds the batch from everybody, not
  /// from the page on screen. `null` after a failure (already toasted).
  Future<List<PayrollDisbursementRecord>?> loadRoster() async {
    final runId = _runId;
    if (runId == null || _rosterLoading) return null;
    _rosterLoading = true;
    notifyListeners();
    try {
      final all = await _repository.fetchRecords(runId);
      return all.records;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Could not load the run to disburse',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    } finally {
      _rosterLoading = false;
      notifyListeners();
    }
    return null;
  }

  /// The people a letter tells the bank to pay; `null` after a failure.
  Future<List<PayrollBankAdviceLine>?> loadAdviceLines(int adviceId) async {
    try {
      return await _repository.fetchBankAdviceLines(adviceId);
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Could not load the bank advice',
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

  /// The free pages of one cheque book, in page order. Throws the server's
  /// message on a failure: the page picker shows it beside its own field
  /// rather than as a toast over the pay form.
  Future<List<PayrollChequeLeaf>> loadChequeLeaves({
    required int companyId,
    required String chequeBookId,
  }) => _repository.fetchErpChequeLeaves(
    companyId: companyId,
    chequeBookId: chequeBookId,
  );

  /// Pays a batch. Returns the outcome, or `null` when it was refused — the
  /// pay form then stays open (ERP's message names the account to set or the
  /// employee missing a cost centre, and nothing was changed).
  Future<PayrollDisburseResult?> disburse(Map<String, dynamic> payload) async {
    final runId = _runId;
    if (runId == null || _disbursing) return null;
    _disbursing = true;
    notifyListeners();
    try {
      final result = await _repository.disburse(runId, payload);
      CustomToast.showToast(
        result.message.isEmpty ? 'Disbursed.' : result.message,
        type: ToastType.success,
      );
      endSelection();
      _disbursing = false;
      await refreshAfterChange();
      if (result.runIsPaid) {
        CustomToast.showToast(
          'Every salary in this run is now paid in full.',
          type: ToastType.success,
        );
      }
      return result;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Disbursement failed',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    _disbursing = false;
    notifyListeners();
    return null;
  }

  // ── Holding ───────────────────────────────────────────────────────────────

  bool _holding = false;
  bool get holding => _holding;

  Future<void> ensureHoldCategories() async {
    if (_holdCategories.isNotEmpty) return;
    try {
      _holdCategories = await _repository.fetchHoldCategories();
      notifyListeners();
    } catch (_) {
      // The form falls back to a single "Other" reason; the server still
      // validates the category it is sent.
    }
  }

  /// Holds the ticked salaries. Returns whether it worked.
  Future<bool> holdSelected({
    required String category,
    required String reason,
  }) async {
    final runId = _runId;
    if (runId == null || _holding || _selectedRows.isEmpty) return false;
    _holding = true;
    notifyListeners();
    try {
      final message = await _repository.holdSalaries(runId, {
        'employee_ids': _selectedRows.keys.toList(),
        'category': category,
        'reason': reason.trim(),
      });
      CustomToast.showToast(message, type: ToastType.success);
      endSelection();
      _holding = false;
      onHoldsChanged?.call();
      await refreshAfterChange();
      return true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Could not hold the salary',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    _holding = false;
    notifyListeners();
    return false;
  }
}
