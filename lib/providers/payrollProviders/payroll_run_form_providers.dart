import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../models/payroll/payroll_disbursement_models.dart';
import '../../models/payroll/payroll_run_models.dart';
import '../../models/payroll/payroll_run_simulation_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/payrollRepositories/payroll_run_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/general/show_toast_message.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

const String _networkError =
    'Network error. Please check your connection and try again.';

/// Who a run (or a simulation of one) would cover: the eligible employees at
/// the selected locations for the pay period, less anyone taken out by hand,
/// plus anyone pulled in from the excluded list. Shared by Create Run and
/// Simulate so both pick employees by the same rules — [includedEmployeeIds]
/// is what either one submits.
///
/// The eligible list (`verify/`) arrives whole and is searched locally; the
/// excluded list (`verify/excluded/`) is paginated and searched server-side.
class PayrollRunEmployeeSelection extends SafeChangeNotifier {
  final PayrollRunRepository _repository;
  final int companyId;

  PayrollRunEmployeeSelection({
    required PayrollRunRepository repository,
    required this.companyId,
  }) : _repository = repository;

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  // ── Scope ─────────────────────────────────────────────────────────────────

  int? _payPeriodId;
  List<PayrollDisbursementLocation> _locations = const [];

  /// The locations picked for the run: the only ones either table can show.
  List<PayrollDisbursementLocation> get locations => _locations;
  bool get isReady => _payPeriodId != null && _locations.isNotEmpty;

  List<int> get _locationIds => [for (final l in _locations) l.id];

  /// Changes the pay period and / or locations. Every manual move is dropped:
  /// it was made against a different eligible list.
  void setScope({
    required int? payPeriodId,
    required List<PayrollDisbursementLocation> locations,
  }) {
    final sameLocations = listEquals([
      for (final l in locations) l.id,
    ], _locationIds);
    if (payPeriodId == _payPeriodId && sameLocations) return;
    _payPeriodId = payPeriodId;
    _locations = List.unmodifiable(locations);
    _defaultIncluded = const [];
    _manuallyIncluded = [];
    _manuallyExcludedIds = {};
    _excluded = [];
    _excludedTotal = 0;
    _excludedPage = 1;
    _hasMore = false;
    _includedSearch = '';
    _excludedSearch = '';
    _committedExcludedSearch = '';
    _includedLocationFilter = {};
    _excludedLocationFilter = {};
    _verifyToken++;
    _excludedToken++;
    _verifyLoading = false;
    _excludedLoading = false;
    _loadMoreLoading = false;
    _notify();
    if (isReady) {
      _verify();
      _fetchExcluded(page: 1);
    }
  }

  // ── Eligible (verify) ─────────────────────────────────────────────────────

  List<PayrollRunCandidate> _defaultIncluded = const [];
  bool _verifyLoading = false;
  int _verifyToken = 0;

  bool get verifyLoading => _verifyLoading;

  Future<void> _verify() async {
    final token = ++_verifyToken;
    _verifyLoading = true;
    _notify();
    List<PayrollRunCandidate> result = const [];
    try {
      result = await _repository.verify(
        companyId: companyId,
        payPeriodId: _payPeriodId!,
        locationIds: _locationIds,
      );
    } catch (_) {
      result = const [];
    }
    if (token != _verifyToken) return;
    _defaultIncluded = result;
    _verifyLoading = false;
    _notify();
  }

  // ── Excluded ──────────────────────────────────────────────────────────────

  List<PayrollRunCandidate> _excluded = [];
  int _excludedTotal = 0;
  int _excludedPage = 1;
  bool _hasMore = false;
  bool _excludedLoading = false;
  bool _loadMoreLoading = false;
  int _excludedToken = 0;

  bool get excludedLoading => _excludedLoading;
  bool get loadMoreLoading => _loadMoreLoading;
  bool get hasMore => _hasMore;

  Future<void> _fetchExcluded({required int page}) async {
    if (!isReady) return;
    final token = ++_excludedToken;
    final loadMore = page > 1;
    if (loadMore) {
      _loadMoreLoading = true;
    } else {
      _excludedLoading = true;
    }
    _notify();

    try {
      final result = await _repository.fetchExcluded(
        companyId: companyId,
        payPeriodId: _payPeriodId!,
        // Narrowed server-side so the count and "Load More" follow the filter.
        locationIds: _excludedLocationFilter.isNotEmpty
            ? _excludedLocationFilter.toList()
            : _locationIds,
        page: page,
        search: _committedExcludedSearch,
      );
      if (token != _excludedToken) return;
      if (loadMore) {
        final known = {for (final e in _excluded) e.employeeId};
        _excluded = [
          ..._excluded,
          for (final e in result.employees)
            if (!known.contains(e.employeeId)) e,
        ];
      } else {
        _excluded = result.employees.toList();
      }
      _excludedTotal = result.count;
      _hasMore = result.hasMore;
      _excludedPage = page;
    } catch (_) {
      if (token != _excludedToken) return;
      CustomToast.showToast(
        'Failed to load excluded employees.',
        type: ToastType.error,
      );
    }
    _excludedLoading = false;
    _loadMoreLoading = false;
    _notify();
  }

  Future<void> loadMoreExcluded() async {
    if (_loadMoreLoading || !_hasMore) return;
    await _fetchExcluded(page: _excludedPage + 1);
  }

  // ── Manual moves ──────────────────────────────────────────────────────────

  List<PayrollRunCandidate> _manuallyIncluded = [];
  Set<String> _manuallyExcludedIds = {};

  int get manuallyIncludedCount => _manuallyIncluded.length;

  Set<String> get _defaultIds => {
    for (final e in _defaultIncluded) e.employeeId,
  };

  /// Everyone the run would pay: the eligible list less those taken out, then
  /// those pulled in by hand.
  List<PayrollRunCandidate> get allIncluded {
    final defaults = [
      for (final e in _defaultIncluded)
        if (!_manuallyExcludedIds.contains(e.employeeId)) e,
    ];
    final defaultIds = {for (final e in defaults) e.employeeId};
    return [
      ...defaults,
      for (final e in _manuallyIncluded)
        if (!defaultIds.contains(e.employeeId))
          e.copyWith(manuallyIncluded: true),
    ];
  }

  List<String> get includedEmployeeIds => [
    for (final e in allIncluded) e.employeeId,
  ];

  void include(PayrollRunCandidate employee) => includeMany([employee]);

  void exclude(PayrollRunCandidate employee) => excludeMany([employee]);

  /// Bulk moves act on the rows a table is currently showing — a search or a
  /// location filter narrows what "all" means, as it does on screen.
  void excludeAllShown() => excludeMany(filteredIncluded);
  void includeAllShown() => includeMany(visibleExcluded);

  void excludeMany(List<PayrollRunCandidate> employees) {
    if (employees.isEmpty) return;
    final ids = {for (final e in employees) e.employeeId};
    final defaults = _defaultIds;
    _manuallyIncluded = [
      for (final e in _manuallyIncluded)
        if (!ids.contains(e.employeeId)) e,
    ];
    _manuallyExcludedIds = {
      ..._manuallyExcludedIds,
      ...ids.where(defaults.contains),
    };
    _notify();
  }

  void includeMany(List<PayrollRunCandidate> employees) {
    if (employees.isEmpty) return;
    final ids = {for (final e in employees) e.employeeId};
    final defaults = _defaultIds;
    final existing = {for (final e in _manuallyIncluded) e.employeeId};
    _manuallyExcludedIds = _manuallyExcludedIds.difference(ids);
    _manuallyIncluded = [
      ..._manuallyIncluded,
      for (final e in employees)
        if (!defaults.contains(e.employeeId) && existing.add(e.employeeId))
          e.copyWith(excludedReason: ''),
    ];
    _notify();
  }

  // ── Search and location filters ───────────────────────────────────────────

  String _includedSearch = '';
  String _excludedSearch = '';
  String _committedExcludedSearch = '';
  Set<int> _includedLocationFilter = {};
  Set<int> _excludedLocationFilter = {};

  String get includedSearch => _includedSearch;
  String get excludedSearch => _excludedSearch;
  Set<int> get includedLocationFilter => _includedLocationFilter;
  Set<int> get excludedLocationFilter => _excludedLocationFilter;

  void setIncludedSearch(String value) {
    _includedSearch = value;
    _notify();
  }

  /// Filters the loaded excluded rows at once; call [commitExcludedSearch]
  /// (debounced) to ask the server for the matches it has not sent yet.
  void setExcludedSearch(String value) {
    _excludedSearch = value;
    _notify();
  }

  Future<void> commitExcludedSearch() async {
    final value = _excludedSearch.trim();
    if (value == _committedExcludedSearch) return;
    _committedExcludedSearch = value;
    await _fetchExcluded(page: 1);
  }

  void toggleIncludedLocation(int id) {
    _includedLocationFilter = _toggled(_includedLocationFilter, id);
    _notify();
  }

  Future<void> toggleExcludedLocation(int id) async {
    _excludedLocationFilter = _toggled(_excludedLocationFilter, id);
    _notify();
    await _fetchExcluded(page: 1);
  }

  static Set<int> _toggled(Set<int> current, int id) =>
      current.contains(id) ? ({...current}..remove(id)) : {...current, id};

  Set<String> _namesOf(Set<int> ids) => {
    for (final l in _locations)
      if (ids.contains(l.id)) l.name,
  };

  List<PayrollRunCandidate> get filteredIncluded {
    final names = _namesOf(_includedLocationFilter);
    return [
      for (final e in allIncluded)
        if (e.matches(_includedSearch, names)) e,
    ];
  }

  /// The excluded rows on screen: what the server sent, plus those taken out
  /// by hand (who carry no server reason, so say so), less anyone included.
  List<PayrollRunCandidate> get visibleExcluded {
    final names = _namesOf(_excludedLocationFilter);
    final includedIds = {for (final e in allIncluded) e.employeeId};
    final seen = <String>{};
    return [
      for (final e in [
        ..._excluded,
        for (final d in _defaultIncluded)
          if (_manuallyExcludedIds.contains(d.employeeId))
            d.copyWith(excludedReason: 'Removed from this run by you'),
      ])
        if (!includedIds.contains(e.employeeId) &&
            seen.add(e.employeeId) &&
            e.matches(_excludedSearch, names))
          e,
    ];
  }

  /// The server's count already honours its search and location filter, so
  /// only the local moves that match the same filters adjust it.
  int get visibleExcludedCount {
    final names = _namesOf(_excludedLocationFilter);
    final defaults = _defaultIds;
    final takenOut = _defaultIncluded
        .where(
          (e) =>
              _manuallyExcludedIds.contains(e.employeeId) &&
              e.matches(_excludedSearch, names),
        )
        .length;
    final pulledIn = _manuallyIncluded
        .where(
          (e) =>
              !defaults.contains(e.employeeId) &&
              e.matches(_excludedSearch, names),
        )
        .length;
    final count = _excludedTotal + takenOut - pulledIn;
    return count < 0 ? 0 : count;
  }
}

/// The "what would this run cover" half of a form: the company's locations
/// and pay periods (paged, server-searched, loaded in one utils call), the
/// ones picked, and the employee selection that follows from them. Owned by
/// the sheet that shows it — Create Run and Simulate each make their own.
class PayrollRunScopeForm extends SafeChangeNotifier {
  final PayrollRunRepository _repository;
  final int companyId;
  final PayrollRunEmployeeSelection selection;

  PayrollRunScopeForm({
    required PayrollRunRepository repository,
    required this.companyId,
  }) : _repository = repository,
       selection = PayrollRunEmployeeSelection(
         repository: repository,
         companyId: companyId,
       ) {
    selection.addListener(_notify);
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    selection.removeListener(_notify);
    selection.dispose();
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  // ── Options ───────────────────────────────────────────────────────────────

  DataUiStatus _optionsStatus = DataUiStatus.initial;
  String? _optionsError;
  final PagedOptionList<PayrollDisbursementLocation> _locations =
      PagedOptionList();
  final PagedOptionList<PayrollDisbursementPayPeriod> _payPeriods =
      PagedOptionList();

  DataUiStatus get optionsStatus => _optionsStatus;
  String? get optionsError => _optionsError;
  List<PayrollDisbursementLocation> get locationOptions => _locations.items;
  bool get locationsHasMore => _locations.hasMore;
  bool get locationsLoadingMore => _locations.isLoadingMore;
  List<PayrollDisbursementPayPeriod> get payPeriodOptions => _payPeriods.items;
  bool get payPeriodsHasMore => _payPeriods.hasMore;
  bool get payPeriodsLoadingMore => _payPeriods.isLoadingMore;

  Future<void> loadOptions() async {
    _optionsStatus = DataUiStatus.loading;
    _optionsError = null;
    _notify();
    try {
      final scoped = await _repository.fetchScopedUtils(
        companyId: companyId,
        location: true,
        payPeriod: true,
      );
      if (_disposed) return;
      _locations.setPage(scoped.locations);
      _payPeriods.setPage(scoped.payPeriods);
      _optionsStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _optionsStatus = DataUiStatus.error;
      _optionsError = e.message ?? 'Failed to load locations and pay periods';
    } catch (_) {
      _optionsStatus = DataUiStatus.error;
      _optionsError = _networkError;
    }
    _notify();
  }

  Future<UtilsPaginatedList<PayrollDisbursementLocation>?> _fetchLocations(
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    try {
      final scoped = await _repository.fetchScopedUtils(
        companyId: companyId,
        location: true,
        locationSearch: search,
        pageParams: pageParams,
      );
      return scoped.locations;
    } catch (_) {
      return null;
    }
  }

  Future<UtilsPaginatedList<PayrollDisbursementPayPeriod>?> _fetchPayPeriods(
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    try {
      final scoped = await _repository.fetchScopedUtils(
        companyId: companyId,
        payPeriod: true,
        payPeriodSearch: search,
        pageParams: pageParams,
      );
      return scoped.payPeriods;
    } catch (_) {
      return null;
    }
  }

  Future<void> searchLocations(String query) =>
      _locations.search(query, _fetchLocations, _notify);
  Future<void> loadMoreLocations() =>
      _locations.loadMore(_fetchLocations, _notify);
  Future<void> searchPayPeriods(String query) =>
      _payPeriods.search(query, _fetchPayPeriods, _notify);
  Future<void> loadMorePayPeriods() =>
      _payPeriods.loadMore(_fetchPayPeriods, _notify);

  // ── Picks ─────────────────────────────────────────────────────────────────

  /// Kept as objects (in pick order), so a location stays selected and named
  /// when a search replaces the option list.
  final Map<int, PayrollDisbursementLocation> _selectedLocations = {};
  PayrollDisbursementPayPeriod? _payPeriod;

  List<PayrollDisbursementLocation> get selectedLocations =>
      _selectedLocations.values.toList(growable: false);
  List<int> get selectedLocationIds =>
      _selectedLocations.keys.toList(growable: false);
  PayrollDisbursementPayPeriod? get payPeriod => _payPeriod;
  int? get payPeriodId => _payPeriod?.id;

  bool isLocationSelected(int id) => _selectedLocations.containsKey(id);

  void _syncSelection() {
    selection.setScope(
      payPeriodId: _payPeriod?.id,
      locations: selectedLocations,
    );
    _notify();
  }

  void toggleLocation(PayrollDisbursementLocation location) {
    if (_selectedLocations.remove(location.id) == null) {
      _selectedLocations[location.id] = location;
    }
    _syncSelection();
  }

  /// Ticks or clears every loaded location.
  void setAllLocations(bool selected) {
    if (selected) {
      for (final l in _locations.items) {
        _selectedLocations[l.id] = l;
      }
    } else {
      final shown = {for (final l in _locations.items) l.id};
      _selectedLocations.removeWhere((id, _) => shown.contains(id));
    }
    _syncSelection();
  }

  /// Makes [ids] the picked locations, resolved against the picked ones and the
  /// loaded options (the multi-select hands back the whole selection).
  void setSelectedLocationIds(Set<int> ids) {
    final known = {
      for (final l in _locations.items) l.id: l,
      ..._selectedLocations,
    };
    _selectedLocations
      ..clear()
      ..addEntries([
        for (final id in ids)
          if (known[id] != null) MapEntry(id, known[id]!),
      ]);
    _syncSelection();
  }

  void selectPayPeriod(int? id) {
    PayrollDisbursementPayPeriod? picked;
    for (final period in _payPeriods.items) {
      if (period.id == id) picked = period;
    }
    _payPeriod = id == null ? null : (picked ?? _payPeriod);
    _syncSelection();
  }

  /// Starts the form on [period] — a run created from a pay period's page.
  void presetPayPeriod(PayrollDisbursementPayPeriod period) {
    _payPeriod = period;
    _syncSelection();
  }

  /// The pay period covering today, if the loaded options hold one.
  PayrollDisbursementPayPeriod? get currentPayPeriod {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    for (final period in _payPeriods.items) {
      final start = period.startDate;
      final end = period.endDate;
      if (start == null || end == null) continue;
      if (!today.isBefore(DateTime(start.year, start.month, start.day)) &&
          !today.isAfter(DateTime(end.year, end.month, end.day))) {
        return period;
      }
    }
    return null;
  }
}

/// The Simulate Payroll sheet: pick a pay period, locations and employees the
/// way Create Run does, run the real calculation (rolled back — no run and no
/// record is created), optionally save the result under a name, and browse the
/// saved ones. Owned by the sheet.
class PayrollRunSimulationProvider extends SafeChangeNotifier {
  final PayrollRunRepository _repository;
  final int companyId;
  final PayrollRunScopeForm form;

  PayrollRunSimulationProvider({
    required PayrollRunRepository repository,
    required this.companyId,
  }) : _repository = repository,
       form = PayrollRunScopeForm(
         repository: repository,
         companyId: companyId,
       ) {
    form.addListener(_onFormChanged);
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    form.removeListener(_onFormChanged);
    form.dispose();
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void _onFormChanged() {
    // The rebate list can only name people the simulation would pay.
    final included = form.selection.includedEmployeeIds.toSet();
    options.rebateEmployeeIds.removeWhere((id) => !included.contains(id));
    _notify();
  }

  /// Loads the options and starts on the pay period covering today — once, so
  /// clearing it by hand sticks.
  Future<void> open() async {
    await form.loadOptions();
    if (_disposed || form.payPeriod != null) return;
    final current = form.currentPayPeriod;
    if (current != null) form.selectPayPeriod(current.id);
  }

  // ── Options ───────────────────────────────────────────────────────────────

  /// The Calculate dialog's defaults, so a simulation left untouched pays what
  /// a run calculated with the defaults would.
  final PayrollRunCalculationOptions options = PayrollRunCalculationOptions();

  void setOption(void Function(PayrollRunCalculationOptions o) change) {
    change(options);
    _notify();
  }

  void toggleRebateEmployee(String employeeId) {
    if (!options.rebateEmployeeIds.remove(employeeId)) {
      options.rebateEmployeeIds.add(employeeId);
    }
    _notify();
  }

  void setAllRebateEmployees(bool selected) {
    options.rebateEmployeeIds
      ..clear()
      ..addAll(selected ? form.selection.includedEmployeeIds : const []);
    _notify();
  }

  void setRebateEmployees(Set<String> employeeIds) {
    options.rebateEmployeeIds
      ..clear()
      ..addAll(employeeIds);
    _notify();
  }

  // ── Simulate ──────────────────────────────────────────────────────────────

  PayrollSimulationResult? _result;
  String? _resultKey;
  bool _simulating = false;
  String? _simulateError;
  String _savedName = '';
  bool _saving = false;

  PayrollSimulationResult? get result => _result;
  bool get isSimulating => _simulating;
  String? get simulateError => _simulateError;

  /// The name the result on screen was saved under, once it has been.
  String get savedName => _savedName;
  bool get isSaving => _saving;

  Map<String, dynamic> get payload => {
    'company': companyId,
    'pay_period': form.payPeriodId,
    'location': form.selectedLocationIds,
    'employees': form.selection.includedEmployeeIds,
    'include_overtime': options.includeOvertime,
    'include_bonuses': options.includeBonuses,
    'include_loans': options.includeLoans,
    'include_advances': options.includeAdvances,
    'allowance_taxable': options.allowanceTaxable,
    'overtime_taxable': options.overtimeTaxable,
    'bonus_taxable': options.bonusTaxable,
    'override_rebate_requirement': options.overrideRebateRequirement,
    'apply_rebate_for_employees': options.overrideRebateRequirement
        ? (options.rebateEmployeeIds.toList()..sort())
        : const <String>[],
  };

  String get _payloadKey => jsonEncode(payload);

  int get employeeCount => form.selection.includedEmployeeIds.length;

  /// The result no longer describes what is selected: it can be looked at,
  /// not saved.
  bool get isStale => _result != null && _resultKey != _payloadKey;

  bool get canSimulate =>
      form.selection.isReady &&
      !form.selection.verifyLoading &&
      employeeCount > 0 &&
      !_simulating;

  Future<void> simulate() async {
    if (!canSimulate) return;
    final sent = payload;
    final key = jsonEncode(sent);
    _simulating = true;
    _simulateError = null;
    _notify();
    try {
      _result = await _repository.simulate(sent);
      _resultKey = key;
      _savedName = '';
    } on ApiException catch (e) {
      _result = null;
      _simulateError = e.message ?? 'Simulation failed.';
    } catch (_) {
      _result = null;
      _simulateError = _networkError;
    }
    _simulating = false;
    _notify();
  }

  /// Saves the result on screen under [name]. Saving re-runs the calculation,
  /// so if an input moved since, the saved (current) figures replace it.
  Future<bool> save({required String name, required String notes}) async {
    final current = _result;
    final trimmed = name.trim();
    if (current == null || isStale || trimmed.isEmpty || _saving) return false;
    final sent = payload;
    final key = jsonEncode(sent);
    _saving = true;
    _notify();
    bool ok = false;
    try {
      final saved = await _repository.saveSimulation({
        ...sent,
        'name': trimmed,
        'notes': notes.trim(),
        'expected_total_net_pay': current.summary.totalNetPay.toStringAsFixed(
          2,
        ),
      });
      _savedName = saved.name.isEmpty ? trimmed : saved.name;
      if (saved.totalsChanged) {
        _result = saved;
        _resultKey = key;
        CustomToast.showToast(
          'Saved — figures changed since your last run, so the saved '
          '(current) figures are now shown.',
          type: ToastType.warning,
        );
      } else {
        CustomToast.showToast('Simulation saved.', type: ToastType.success);
      }
      ok = true;
      _historyLoaded = false;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to save simulation.',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    _saving = false;
    _notify();
    return ok;
  }

  // ── History ───────────────────────────────────────────────────────────────

  static const int historyPageSize = 10;

  List<PayrollSimulationRow> _history = const [];
  int _historyCount = 0;
  int _historyPage = 1;
  String _historySearch = '';
  int? _historyPayPeriodId;
  bool _historyLoading = false;
  bool _historyLoaded = false;
  int _historyToken = 0;
  PayrollSimulationResult? _viewing;
  bool _viewingLoading = false;
  bool _deleting = false;

  List<PayrollSimulationRow> get history => _history;
  int get historyPage => _historyPage;
  int get historyPages {
    final pages = (_historyCount / historyPageSize).ceil();
    return pages < 1 ? 1 : pages;
  }

  String get historySearch => _historySearch;
  int? get historyPayPeriodId => _historyPayPeriodId;
  bool get historyLoading => _historyLoading;
  bool get historyFiltered =>
      _historySearch.isNotEmpty || _historyPayPeriodId != null;

  /// The saved simulation opened from the list, or `null` on the list.
  PayrollSimulationResult? get viewing => _viewing;
  bool get viewingLoading => _viewingLoading;
  bool get isDeleting => _deleting;

  /// Loads the list the first time the History tab is shown (and again after
  /// a save).
  Future<void> ensureHistory() async {
    if (_historyLoaded || _historyLoading) return;
    await loadHistory();
  }

  Future<void> loadHistory() async {
    final token = ++_historyToken;
    _historyLoading = true;
    _notify();
    try {
      final page = await _repository.fetchSimulations(
        companyId: companyId,
        payPeriodId: _historyPayPeriodId,
        search: _historySearch,
        page: _historyPage,
        pageSize: historyPageSize,
      );
      if (token != _historyToken) return;
      _history = page.rows;
      _historyCount = page.count;
      _historyLoaded = true;
    } on ApiException catch (e) {
      if (token != _historyToken) return;
      CustomToast.showToast(
        e.message ?? 'Failed to load saved simulations.',
        type: ToastType.error,
      );
    } catch (_) {
      if (token != _historyToken) return;
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    _historyLoading = false;
    _notify();
  }

  Future<void> searchHistory(String query) {
    _historySearch = query.trim();
    _historyPage = 1;
    return loadHistory();
  }

  Future<void> filterHistoryByPayPeriod(int? id) {
    _historyPayPeriodId = id;
    _historyPage = 1;
    return loadHistory();
  }

  Future<void> goToHistoryPage(int page) {
    if (page < 1 || page > historyPages || page == _historyPage) {
      return Future.value();
    }
    _historyPage = page;
    return loadHistory();
  }

  Future<void> openSaved(int id) async {
    _viewingLoading = true;
    _notify();
    try {
      _viewing = await _repository.fetchSimulation(id);
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to load simulation.',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    _viewingLoading = false;
    _notify();
  }

  void closeSaved() {
    _viewing = null;
    _notify();
  }

  /// Removes a saved preview. No payroll is affected.
  Future<bool> deleteSaved(int id) async {
    if (_deleting) return false;
    _deleting = true;
    _notify();
    bool ok = false;
    try {
      await _repository.deleteSimulation(id);
      CustomToast.showToast('Simulation deleted.', type: ToastType.success);
      ok = true;
      if (_viewing?.id == id) _viewing = null;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to delete simulation.',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    _deleting = false;
    _notify();
    if (ok) {
      if (_history.length == 1 && _historyPage > 1) _historyPage--;
      await loadHistory();
    }
    return ok;
  }
}
