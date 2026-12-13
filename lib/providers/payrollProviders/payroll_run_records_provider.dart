import 'dart:async';


import '../../models/payroll/payroll_disbursement_models.dart';
import '../../models/payroll/payroll_run_records_models.dart';
import '../../repositories/payrollRepositories/payroll_run_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/general/show_toast_message.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

const String _networkError =
    'Network error. Please check your connection and try again.';

String _messageOf(Object error, String fallback) =>
    error is ApiException ? (error.message ?? fallback) : _networkError;

/// The run's Summary of Salary (read only).
class PayrollRunSummaryProvider extends SafeChangeNotifier {
  final PayrollRunRepository _repository;
  final int runId;

  PayrollRunSummaryProvider({
    required PayrollRunRepository repository,
    required this.runId,
  }) : _repository = repository;

  bool _disposed = false;
  DataUiStatus _status = DataUiStatus.initial;
  String? _error;
  PayrollRunSummary? _summary;

  DataUiStatus get status => _status;
  String? get error => _error;
  PayrollRunSummary? get summary => _summary;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// [silent] keeps what is on screen while it reloads.
  Future<void> load({bool silent = false}) async {
    if (!silent || _summary == null) {
      _status = DataUiStatus.loading;
      _error = null;
      _notify();
    }
    try {
      _summary = await _repository.fetchRunSummary(runId);
      _status = _summary!.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      _error = null;
    } catch (e) {
      _error = _messageOf(e, 'Failed to load the payroll summary');
      if (_summary == null) _status = DataUiStatus.error;
    }
    _notify();
  }
}

/// One edit of one cell, for undo and redo.
class PayrollSheetChange {
  final int recordId;
  final PayrollSheetColumn column;

  /// A number for amounts and day counts, text for remarks.
  final Object before;
  final Object after;

  const PayrollSheetChange({
    required this.recordId,
    required this.column,
    required this.before,
    required this.after,
  });
}

/// The record sheet: the whole run's rows, edited a cell at a time.
///
/// **Server-authoritative.** An edit is shown straight away, then the whole
/// row is sent and replaced by what the server recalculated (gross, tax, the
/// deduction waterfall, net), so the sheet never shows a figure of its own
/// making. Rows save one at a time: an edit made while its row is saving is
/// sent right after, and a refused save puts the row back as it was.
class PayrollRunSheetProvider extends SafeChangeNotifier {
  final PayrollRunRepository _repository;
  final int runId;

  PayrollRunSheetProvider({
    required PayrollRunRepository repository,
    required this.runId,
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

  // ── Loading ───────────────────────────────────────────────────────────────

  DataUiStatus _status = DataUiStatus.initial;
  String? _error;
  List<PayrollSheetRecord> _rows = const [];
  final Map<int, PayrollSheetRecord> _lastGood = {};
  PayrollSheetKeys _keys = const PayrollSheetKeys();
  int _version = 0;

  DataUiStatus get status => _status;
  String? get error => _error;
  List<PayrollSheetRecord> get rows => _rows;
  int get version => _version;

  Future<void> load({bool silent = false}) async {
    if (!silent || _rows.isEmpty) {
      _status = DataUiStatus.loading;
      _error = null;
      _notify();
    }
    try {
      final rows = await _repository.fetchSheetRecords(runId);
      _setRows(rows);
      _lastGood
        ..clear()
        ..addEntries(rows.map((r) => MapEntry(r.id, r)));
      _keys = buildPayrollSheetKeys(rows);
      _allColumns = null;
      // A location nobody is in any more (deleted, moved) no longer filters.
      if (_location != null && !locationCounts.containsKey(_location)) {
        _location = null;
        _visible = null;
        _totals = null;
        _breakdown = null;
      }
      _undo.clear();
      _redo.clear();
      _selected = null;
      _disburse.removeWhere((id) => !rows.any((r) => r.employeeId == id));
      _status = rows.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      _error = null;
    } catch (e) {
      _error = _messageOf(e, 'Failed to load the payroll records');
      if (_rows.isEmpty) _status = DataUiStatus.error;
    }
    _notify();
  }

  void _setRows(List<PayrollSheetRecord> rows) {
    _rows = rows;
    _version++;
    _visible = null;
    _totals = null;
    _breakdown = null;
  }

  PayrollSheetRecord? rowById(int id) {
    for (final r in _rows) {
      if (r.id == id) return r;
    }
    return null;
  }

  void _replace(PayrollSheetRecord next) {
    final index = _rows.indexWhere((r) => r.id == next.id);
    if (index < 0) return;
    _setRows([..._rows]..[index] = next);
  }

  // ── Configuration pushed in by the screen ─────────────────────────────────

  bool _isApproved = false;
  bool _canEditSalary = false;
  bool _readOnly = true;
  List<PayrollDisbursementLocation> _locations = const [];

  bool get isReadOnly => _readOnly;
  List<PayrollDisbursementLocation> get locations => _locations;

  /// Called from the screen's build: no notification, the screen is already
  /// building with the new values.
  void configure({
    required bool isApproved,
    required bool canEditSalary,
    required bool readOnly,
    required List<PayrollDisbursementLocation> locations,
  }) {
    if (_isApproved == isApproved &&
        _canEditSalary == canEditSalary &&
        _readOnly == readOnly &&
        _locations.length == locations.length) {
      return;
    }
    _isApproved = isApproved;
    _canEditSalary = canEditSalary;
    _readOnly = readOnly;
    _locations = locations;
    _allColumns = null;
  }

  // ── Columns ───────────────────────────────────────────────────────────────

  List<PayrollSheetColumn>? _allColumns;
  final Set<String> _hidden = {};
  final List<String> _pinned = [];

  List<PayrollSheetColumn> get allColumns =>
      _allColumns ??= buildPayrollSheetColumns(
        _keys,
        isApproved: _isApproved,
        canEditSalary: _canEditSalary,
        showActions: !_readOnly,
        hasLocations: !_readOnly && _locations.isNotEmpty,
      );

  Set<String> get hiddenKeys => _hidden;
  List<String> get pinnedKeys => _pinned;
  int get hiddenCount =>
      allColumns.where((c) => _hidden.contains(c.key)).length;

  /// The columns on screen: hidden ones dropped and, when [pinning] is on (a
  /// wide screen), the pinned ones moved up front in the order they were
  /// pinned. The sheet's row number is always frozen and is not one of them.
  List<PayrollSheetColumn> visibleColumns({required bool pinning}) {
    final visible = allColumns.where((c) => !_hidden.contains(c.key)).toList();
    if (!pinning || _pinned.isEmpty) return visible;
    final pinned = [
      for (final key in _pinned)
        for (final c in visible)
          if (c.key == key) c,
    ];
    return [...pinned, ...visible.where((c) => !_pinned.contains(c.key))];
  }

  void toggleHidden(String key) {
    if (!_hidden.add(key)) _hidden.remove(key);
    _notify();
  }

  void showAllColumns() {
    _hidden.clear();
    _notify();
  }

  void togglePinned(String key) {
    if (!_pinned.remove(key)) _pinned.add(key);
    _notify();
  }

  void unpinAll() {
    _pinned.clear();
    _notify();
  }

  // ── Search and the rows on screen ─────────────────────────────────────────

  String _query = '';
  List<PayrollSheetRecord>? _visible;
  PayrollSheetTotals? _totals;
  PayrollSheetBreakdown? _breakdown;

  String get query => _query;

  // ── Location filter ──

  String? _location;

  /// The salary location the sheet is narrowed to, or `null` for all. Read
  /// from the record's own payroll location (salary, else working), which is
  /// the one bank advice and the reports group by.
  String? get locationFilter => _location;

  /// Every location the rows carry, with how many employees each has.
  Map<String, int> get locationCounts {
    final counts = <String, int>{};
    for (final r in _rows) {
      final name = r.payrollLocation;
      if (name.isNotEmpty) counts[name] = (counts[name] ?? 0) + 1;
    }
    return Map.fromEntries(
      counts.entries.toList()..sort((a, b) => a.key.compareTo(b.key)),
    );
  }

  /// Worth offering only when there is more than one to choose from.
  bool get canFilterByLocation => locationCounts.length > 1;

  void setLocation(String? name) {
    if (name == _location) return;
    _location = name;
    _invalidateRows();
    _notify();
  }

  void _invalidateRows() {
    _visible = null;
    _totals = null;
    _breakdown = null;
  }

  // ── Payroll group filter ──

  /// The company's active payroll groups ("Operators", "Drivers"). A screen
  /// filter only, applied in the app to the rows already loaded — exports and
  /// the reports never see it.
  List<PayrollGroupOption> _payrollGroups = const [];
  final Set<int> _groupIds = {};

  /// The groups the sheet can be narrowed to; empty when the company has none
  /// (or they could not be read), which hides the filter.
  List<PayrollGroupOption> get payrollGroups => _payrollGroups;

  /// The groups picked; a row stays when its employee is in any of them.
  Set<int> get groupFilter => Set.unmodifiable(_groupIds);

  /// Non-fatal: a failure leaves the filter out rather than the sheet broken.
  Future<void> loadPayrollGroups(int companyId) async {
    try {
      _payrollGroups = await _repository.fetchPayrollGroups(companyId);
    } catch (_) {
      _payrollGroups = const [];
    }
    _groupIds.removeWhere((id) => !_payrollGroups.any((g) => g.id == id));
    _invalidateRows();
    _notify();
  }

  void toggleGroup(int id) {
    if (!_groupIds.remove(id)) _groupIds.add(id);
    _invalidateRows();
    _notify();
  }

  void clearGroups() {
    if (_groupIds.isEmpty) return;
    _groupIds.clear();
    _invalidateRows();
    _notify();
  }

  /// Employees in any picked group, or null when no group is picked.
  Set<String>? get _groupMembers {
    if (_groupIds.isEmpty) return null;
    return {
      for (final g in _payrollGroups)
        if (_groupIds.contains(g.id)) ...g.employeeIds,
    };
  }

  /// Worth offering when there is a location or a group to choose.
  bool get canFilter => canFilterByLocation || _payrollGroups.isNotEmpty;

  /// How many filters are on (the location, and each picked group).
  int get filterCount => (_location != null ? 1 : 0) + _groupIds.length;

  void search(String value) {
    if (value == _query) return;
    _query = value;
    _invalidateRows();
    _notify();
  }

  List<PayrollSheetRecord> get visibleRows {
    final cached = _visible;
    if (cached != null) return cached;
    final members = _groupMembers;
    return _visible =
        (_query.trim().isEmpty && _location == null && members == null)
        ? _rows
        : _rows
              .where(
                (r) =>
                    (_location == null || r.payrollLocation == _location) &&
                    (members == null || members.contains(r.employeeId)) &&
                    r.matches(_query),
              )
              .toList(growable: false);
  }

  /// Over the rows on screen, so a search narrows the figures with it.
  PayrollSheetTotals get totals =>
      _totals ??= PayrollSheetTotals.of(visibleRows);

  PayrollSheetBreakdown get breakdown =>
      _breakdown ??= PayrollSheetBreakdown.of(visibleRows);

  // ── Cell selection ────────────────────────────────────────────────────────

  ({int recordId, String columnKey})? _selected;

  ({int recordId, String columnKey})? get selected => _selected;

  bool isSelected(int recordId, String columnKey) =>
      _selected?.recordId == recordId && _selected?.columnKey == columnKey;

  void selectCell(int recordId, String columnKey) {
    if (isSelected(recordId, columnKey)) return;
    _selected = (recordId: recordId, columnKey: columnKey);
    _notify();
  }

  void clearSelection() {
    if (_selected == null) return;
    _selected = null;
    _notify();
  }

  /// Whether a tap on [column] of [row] starts an edit.
  bool canEdit(PayrollSheetRecord row, PayrollSheetColumn column) {
    if (_readOnly || !column.isInput || row.isPaid) return false;
    if (column.needsSalaryPermission && !_canEditSalary) return false;
    if (column.staticFor?.call(row) ?? false) return false;
    return true;
  }

  // ── Editing ───────────────────────────────────────────────────────────────

  final List<PayrollSheetChange> _undo = [];
  final List<PayrollSheetChange> _redo = [];
  final Set<int> _saving = {};
  final Set<int> _dirty = {};
  final Map<int, List<PayrollSheetChange>> _unconfirmed = {};

  bool get canUndo => !_readOnly && _undo.isNotEmpty;
  bool get canRedo => !_readOnly && _redo.isNotEmpty;
  bool isSaving(int recordId) => _saving.contains(recordId);
  bool get isSavingAny => _saving.isNotEmpty;

  void _toast(String message, [ToastType type = ToastType.warning]) =>
      CustomToast.showToast(message, type: type);

  /// Commits what was typed into [column] of the row. Nothing is sent when
  /// the value did not change.
  void commit({
    required int recordId,
    required PayrollSheetColumn column,
    required String text,
  }) {
    final row = rowById(recordId);
    if (row == null || !canEdit(row, column)) return;

    final Object before;
    final Object after;
    if (column.isText) {
      before = row.remarks;
      after = text.trim();
    } else {
      final raw = text.trim().replaceAll(',', '');
      final parsed = raw.isEmpty ? 0.0 : double.tryParse(raw);
      if (parsed == null) {
        _toast('"${text.trim()}" is not a number');
        return;
      }
      if (parsed < 0) {
        _toast('${column.header} cannot be negative');
        return;
      }
      if (column.isDay) {
        if (parsed != parsed.roundToDouble()) {
          _toast('${column.header} must be a whole number of days');
          return;
        }
        if (parsed > row.totalDays) {
          _toast(
            '${column.header} cannot be more than the '
            '${row.totalDays.toStringAsFixed(0)} days in the month',
          );
          return;
        }
      }
      before = column.readValue(row);
      after = column.isDay ? parsed : payrollRoundTaka(parsed);
    }
    if (before == after) return;

    final change = PayrollSheetChange(
      recordId: recordId,
      column: column,
      before: before,
      after: after,
    );
    if (_apply(change, forward: true)) {
      _undo.add(change);
      _redo.clear();
      _notify();
    }
  }

  /// Puts a new salary location on the row.
  void changeLocation(int recordId, PayrollDisbursementLocation location) {
    final row = rowById(recordId);
    if (row == null || _readOnly || row.isPaid) return;
    if (row.payrollLocationId == location.id) return;
    final next = row
        .withValue('employee_payroll_location_id', null, location.id)
        .withLocation(
          id: location.id,
          name: location.name,
          shortName: location.name,
        );
    _replace(next);
    _enqueue(recordId, const []);
  }

  /// Applies [change] to its row and queues the save. False when the row
  /// would not be valid, which is said in a toast.
  bool _apply(PayrollSheetChange change, {required bool forward}) {
    final row = rowById(change.recordId);
    if (row == null) return false;
    final value = forward ? change.after : change.before;
    final field = change.column.field!;
    final next = row.withValue(field, change.column.subkey, value);
    final error = change.column.isDay ? next.dayError : null;
    if (error != null) {
      _toast(error);
      return false;
    }
    _replace(next);
    _enqueue(change.recordId, [change]);
    return true;
  }

  void _enqueue(int recordId, List<PayrollSheetChange> changes) {
    _unconfirmed.putIfAbsent(recordId, () => []).addAll(changes);
    _dirty.add(recordId);
    if (!_saving.contains(recordId)) unawaited(_drain(recordId));
  }

  Future<void> _drain(int recordId) async {
    _saving.add(recordId);
    _notify();
    while (_dirty.remove(recordId)) {
      final row = rowById(recordId);
      if (row == null) break;
      try {
        final payload = row.savePayload(
          stored: _lastGood[recordId],
          typed: [
            for (final change in _unconfirmed[recordId] ?? const [])
              (change.column.field!, change.column.subkey),
          ],
        );
        final saved = await _repository.updateSheetRecords([payload]);
        final fresh = saved.where((r) => r.id == recordId).firstOrNull;
        if (fresh != null) {
          _lastGood[recordId] = fresh;
          // An edit made while this save was out is already on the row and
          // goes out next; the answer replaces the row only once it is idle.
          if (!_dirty.contains(recordId)) {
            _replace(fresh);
            _keys = buildPayrollSheetKeys(_rows);
            _allColumns = null;
          }
        }
        if (!_dirty.contains(recordId)) _unconfirmed.remove(recordId);
      } catch (e) {
        _toast(_messageOf(e, 'Failed to save the change'), ToastType.error);
        _rollBack(recordId);
        break;
      }
      _notify();
    }
    _saving.remove(recordId);
    _notify();
  }

  /// Restores the row as the server last had it and forgets the edits that
  /// were refused (they must not be undone, or redone, later).
  void _rollBack(int recordId) {
    _dirty.remove(recordId);
    final refused = _unconfirmed.remove(recordId) ?? const [];
    _undo.removeWhere(refused.contains);
    _redo.removeWhere(refused.contains);
    final good = _lastGood[recordId];
    if (good != null) _replace(good);
  }

  void undo() {
    if (!canUndo) return;
    final change = _undo.removeLast();
    if (_apply(change, forward: false)) {
      _redo.add(change);
    }
    _notify();
  }

  void redo() {
    if (!canRedo) return;
    final change = _redo.removeLast();
    if (_apply(change, forward: true)) {
      _undo.add(change);
    }
    _notify();
  }

  // ── Row actions ───────────────────────────────────────────────────────────

  bool _busy = false;
  bool get isBusy => _busy;

  Future<bool> _runAction(
    Future<void> Function() action,
    String success,
    String failure,
  ) async {
    if (_busy) return false;
    _busy = true;
    _notify();
    try {
      await action();
      _toast(success, ToastType.success);
      await load(silent: true);
      return true;
    } catch (e) {
      _toast(_messageOf(e, failure), ToastType.error);
      return false;
    } finally {
      _busy = false;
      _notify();
    }
  }

  /// Rebuilds one record from its sources, discarding manual edits on it.
  Future<bool> recalculate(PayrollSheetRecord row) => _runAction(
    () => _repository.recalculateRecords([row.id]),
    'Payroll record recalculated.',
    'Failed to recalculate the payroll record',
  );

  /// Takes the employee out of the run.
  Future<bool> delete(PayrollSheetRecord row) => _runAction(
    () => _repository.deleteRecord(row.id),
    'Payroll record deleted.',
    'Failed to delete the payroll record',
  );

  Future<List<PayrollAddableEmployee>> fetchAddable({
    int? locationId,
    String? search,
  }) => _repository.fetchAddableEmployees(
    runId,
    locationId: locationId,
    search: search,
  );

  /// Adds and calculates only these employees, then reloads the sheet.
  Future<PayrollAddEmployeesResult?> addEmployees(
    List<String> employeeIds,
  ) async {
    if (_busy) return null;
    _busy = true;
    _notify();
    try {
      final result = await _repository.addEmployees(runId, employeeIds);
      _toast(
        result.message.isEmpty ? 'Employees added.' : result.message,
        ToastType.success,
      );
      for (final error in result.errors) {
        _toast(error);
      }
      await load(silent: true);
      return result;
    } catch (e) {
      _toast(_messageOf(e, 'Failed to add the employees'), ToastType.error);
      return null;
    } finally {
      _busy = false;
      _notify();
    }
  }

  // ── Disbursement selection ────────────────────────────────────────────────

  final Set<String> _disburse = {};

  Set<String> get disbursementSelection => _disburse;
  int get disbursementCount => _disburse.length;

  bool isMarkedForDisbursement(PayrollSheetRecord row) =>
      _disburse.contains(row.employeeId);

  void toggleDisbursement(PayrollSheetRecord row) {
    if (row.isPaid) return;
    if (!_disburse.add(row.employeeId)) _disburse.remove(row.employeeId);
    _notify();
  }

  /// Everyone on screen who is still unpaid.
  int selectAllUnpaid() {
    _disburse
      ..clear()
      ..addAll(
        visibleRows
            .where((r) => !r.isPaid && r.employeeId.isNotEmpty)
            .map((r) => r.employeeId),
      );
    _notify();
    return _disburse.length;
  }

  void clearDisbursement() {
    _disburse.clear();
    _notify();
  }
}
