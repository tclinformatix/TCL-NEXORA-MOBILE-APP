
import '../../models/salaryAdvance/emergency_advance_payout_models.dart';
import '../../repositories/salaryAdvanceRepositories/emergency_advance_payout_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// One line of the bulk sheet: an employee, the pay period the request is
/// against, and optionally an amount and remarks. The period list is the
/// employee's own (only periods a record can still be raised against), so each
/// line owns one.
class EmergencyAdvanceBulkLine {
  final int key;
  String? employeeId;
  String employeeLabel = '';
  int? payPeriodId;
  String amount = '';
  String remarks = '';
  bool acknowledgeOverCap = false;

  final PagedOptionList<EmergencyAdvancePayPeriodOption> periods =
      PagedOptionList();
  bool periodsLoading = false;

  /// What the last check said about this line, and why a record was refused.
  EmergencyAdvanceBulkPreviewRow? preview;
  String? error;

  EmergencyAdvanceBulkLine(this.key);

  /// Names an employee and a period: enough to be checked.
  bool get isReady => employeeId != null && payPeriodId != null;
}

/// State behind the bulk sheet of Emergency Advance & Early Payouts, owned by
/// the sheet: several employees and pay periods recorded at once, for one
/// company and one shared reason.
///
/// Recording is two steps. **Check** asks the server what every line would
/// become (route, suggested amount, predicted maximum, warnings, or why it
/// cannot be recorded) and saves nothing; **Record** then saves all lines or
/// none. Any edit after a check makes it stale: the sheet asks to check again
/// before it will record, so what is recorded is what was shown.
class EmergencyAdvanceBulkProvider extends SafeChangeNotifier {
  final EmergencyAdvancePayoutRepository _repository;
  final int companyId;

  EmergencyAdvanceBulkProvider({
    required EmergencyAdvancePayoutRepository repository,
    required this.companyId,
  }) : _repository = repository {
    _lines.add(EmergencyAdvanceBulkLine(_nextKey++));
  }

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  /// The most rows one request may carry (the server's limit).
  static const int maxLines = 200;

  // ── Lines ─────────────────────────────────────────────────────────────────

  int _nextKey = 0;
  final List<EmergencyAdvanceBulkLine> _lines = [];

  List<EmergencyAdvanceBulkLine> get lines => List.unmodifiable(_lines);
  int get readyCount => _lines.where((l) => l.isReady).length;

  EmergencyAdvanceBulkLine? _line(int key) =>
      _lines.where((l) => l.key == key).firstOrNull;

  bool get canAddLine => _lines.length < maxLines;

  void addLine() {
    if (!canAddLine) return;
    _lines.add(EmergencyAdvanceBulkLine(_nextKey++));
    notifyListeners();
  }

  void removeLine(int key) {
    if (_lines.length <= 1) {
      // The last line is cleared rather than removed: there is always one.
      _lines
        ..clear()
        ..add(EmergencyAdvanceBulkLine(_nextKey++));
    } else {
      _lines.removeWhere((l) => l.key == key);
    }
    _edited();
  }

  /// A shared reason every line is recorded with.
  String _reason = '';
  String get reason => _reason;

  void setReason(String value) {
    _reason = value;
    notifyListeners();
  }

  // ── Employees (one list for the company, shared by every line) ────────────

  final PagedOptionList<EmergencyAdvanceEmployeeOption> _employees =
      PagedOptionList();
  bool _employeesLoading = false;

  List<EmergencyAdvanceEmployeeOption> get employees => _employees.items;
  bool get employeesHasMore => _employees.hasMore;
  bool get employeesLoadingMore => _employees.isLoadingMore;
  bool get employeesLoading => _employeesLoading;

  PagedOptionFetcher<EmergencyAdvanceEmployeeOption> get _employeeFetcher =>
      (search, pageParams) async {
        try {
          return await _repository.fetchEmployees(
            companyId: companyId,
            search: search,
            pageParams: pageParams,
          );
        } catch (_) {
          // Option loading is non-fatal: the dropdown just keeps what it has.
          return null;
        }
      };

  Future<void> loadEmployees() async {
    _employeesLoading = true;
    notifyListeners();
    try {
      await _employees.search('', _employeeFetcher, notifyListeners);
    } finally {
      _employeesLoading = false;
      notifyListeners();
    }
  }

  Future<void> searchEmployees(String query) =>
      _employees.search(query, _employeeFetcher, notifyListeners);

  Future<void> loadMoreEmployees() =>
      _employees.loadMore(_employeeFetcher, notifyListeners);

  // ── Editing a line ────────────────────────────────────────────────────────

  /// Picks the employee of a line; the period (and what was checked) belong to
  /// the previous one and are dropped, and the employee's periods load.
  Future<void> setEmployee(int key, String? employeeId) async {
    final line = _line(key);
    if (line == null || line.employeeId == employeeId) return;
    line.employeeId = employeeId;
    line.employeeLabel = employeeId == null
        ? ''
        : (employees
                  .where((e) => e.employeeId == employeeId)
                  .firstOrNull
                  ?.displayName ??
              employeeId);
    line.payPeriodId = null;
    line.periods.reset();
    line.periodsLoading = false;
    _edited();
    if (employeeId != null) await _loadPeriods(line);
  }

  PagedOptionFetcher<EmergencyAdvancePayPeriodOption> _periodFetcher(
    EmergencyAdvanceBulkLine line,
  ) {
    final employeeId = line.employeeId;
    return (search, pageParams) async {
      if (employeeId == null) return null;
      try {
        return await _repository.fetchPayPeriods(
          companyId: companyId,
          employeeId: employeeId,
          search: search,
          pageParams: pageParams,
        );
      } catch (_) {
        return null;
      }
    };
  }

  Future<void> _loadPeriods(EmergencyAdvanceBulkLine line) async {
    final employeeId = line.employeeId;
    line.periodsLoading = true;
    notifyListeners();
    try {
      await line.periods.search('', _periodFetcher(line), notifyListeners);
    } finally {
      // The line may have moved to another employee while this loaded.
      if (line.employeeId == employeeId) line.periodsLoading = false;
      notifyListeners();
    }
  }

  Future<void> searchPeriods(int key, String query) async {
    final line = _line(key);
    if (line == null) return;
    await line.periods.search(query, _periodFetcher(line), notifyListeners);
  }

  Future<void> loadMorePeriods(int key) async {
    final line = _line(key);
    if (line == null) return;
    await line.periods.loadMore(_periodFetcher(line), notifyListeners);
  }

  void setPeriod(int key, int? payPeriodId) {
    final line = _line(key);
    if (line == null || line.payPeriodId == payPeriodId) return;
    line.payPeriodId = payPeriodId;
    _edited();
  }

  void setAmount(int key, String value) {
    final line = _line(key);
    if (line == null || line.amount == value) return;
    line.amount = value;
    _edited();
  }

  void setRemarks(int key, String value) {
    final line = _line(key);
    if (line == null || line.remarks == value) return;
    line.remarks = value;
    // Remarks change nothing the server checked: the check stays good.
    notifyListeners();
  }

  /// Confirms (or withdraws) an amount above a line's predicted maximum. It
  /// answers what the check said, so the check stays good.
  void setAcknowledge(int key, bool value) {
    final line = _line(key);
    if (line == null) return;
    line.acknowledgeOverCap = value;
    notifyListeners();
  }

  /// Any change to who, which period or how much makes the last check stale.
  void _edited() {
    for (final line in _lines) {
      line.preview = null;
      line.error = null;
    }
    _checked = false;
    _checkStatus = DataUiStatus.initial;
    _checkError = null;
    _submitError = null;
    notifyListeners();
  }

  /// The line (1-based) an earlier line repeats, by key: one employee and pay
  /// period can be recorded once.
  Map<int, int> get repeatedLines {
    final first = <String, int>{};
    final repeats = <int, int>{};
    for (var i = 0; i < _lines.length; i++) {
      final line = _lines[i];
      if (!line.isReady) continue;
      final id = '${line.employeeId}|${line.payPeriodId}';
      if (first.containsKey(id)) {
        repeats[line.key] = first[id]! + 1;
      } else {
        first[id] = i;
      }
    }
    return repeats;
  }

  // ── Check ─────────────────────────────────────────────────────────────────

  DataUiStatus _checkStatus = DataUiStatus.initial;
  String? _checkError;
  bool _checked = false;

  /// The lines the last check or record request carried, in order: the server
  /// names a line by its position in that list.
  List<EmergencyAdvanceBulkLine> _sent = const [];

  DataUiStatus get checkStatus => _checkStatus;
  bool get isChecking => _checkStatus == DataUiStatus.loading;
  String? get checkError => _checkError;

  /// A check that still describes what is on the sheet.
  bool get isChecked => _checked;

  List<EmergencyAdvanceBulkRow> _rowsOf(List<EmergencyAdvanceBulkLine> lines) =>
      [
        for (final l in lines)
          EmergencyAdvanceBulkRow(
            employeeId: l.employeeId!,
            payPeriodId: l.payPeriodId!,
            amount: l.amount,
            remarks: l.remarks,
            acknowledgeOverCap: l.acknowledgeOverCap,
          ),
      ];

  /// Whether the sheet has something to check.
  bool get canCheck =>
      !isChecking && !isRecording && readyCount > 0 && repeatedLines.isEmpty;

  /// Asks the server what every ready line would become. Saves nothing.
  Future<void> check() async {
    if (!canCheck) return;
    _sent = [
      for (final l in _lines)
        if (l.isReady) l,
    ];
    _checkStatus = DataUiStatus.loading;
    _checkError = null;
    _submitError = null;
    notifyListeners();
    try {
      final preview = await _repository.previewBulkCreate(
        companyId: companyId,
        reason: _reason.trim(),
        rows: _rowsOf(_sent),
      );
      for (final row in preview.rows) {
        if (row.index >= 0 && row.index < _sent.length) {
          final line = _sent[row.index];
          line.preview = row;
          line.error = null;
          // A line the amount typed no longer exceeds needs no confirmation.
          if (!row.isOverCap) line.acknowledgeOverCap = false;
        }
      }
      _checked = true;
      _checkStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _checkStatus = DataUiStatus.error;
      _checkError = e.message ?? 'Failed to check the requests.';
    } catch (_) {
      _checkStatus = DataUiStatus.error;
      _checkError = _networkError;
    }
    notifyListeners();
  }

  // ── The checked picture ───────────────────────────────────────────────────

  List<EmergencyAdvanceBulkLine> get _checkedLines => [
    for (final l in _lines)
      if (l.isReady) l,
  ];

  /// Lines the server refused to record (a blocked period, say).
  int get blockedCount =>
      _checkedLines.where((l) => l.preview?.isBlocked ?? false).length;

  /// Lines above their predicted maximum that the user has not confirmed.
  int get unconfirmedCount => _checkedLines
      .where((l) => (l.preview?.isOverCap ?? false) && !l.acknowledgeOverCap)
      .length;

  /// What a record would add up to: each line's amount, or the suggested one
  /// when none was typed.
  double get total => _checkedLines.fold<double>(
    0,
    (sum, l) =>
        sum +
        (double.tryParse(l.amount.trim()) ??
            l.preview?.amount ??
            l.preview?.suggestedAmount ??
            0),
  );

  // ── Record ────────────────────────────────────────────────────────────────

  DataUiStatus _submitStatus = DataUiStatus.initial;
  String? _submitError;

  bool get isRecording => _submitStatus == DataUiStatus.loading;

  /// Why the last record was refused (nothing was saved), when it names no line.
  String? get submitError => _submitError;

  /// Checked, nothing blocked, every excess confirmed, a reason given.
  bool get canRecord =>
      !isRecording &&
      !isChecking &&
      _checked &&
      readyCount > 0 &&
      repeatedLines.isEmpty &&
      blockedCount == 0 &&
      unconfirmedCount == 0 &&
      _reason.trim().isNotEmpty;

  /// Records every line, or none. Returns what was recorded, or null on a
  /// refusal — [submitError], and the lines it names carry their own `error`.
  Future<EmergencyAdvanceBulkResult?> record() async {
    if (!canRecord) return null;
    _sent = _checkedLines;
    _submitStatus = DataUiStatus.loading;
    _submitError = null;
    for (final line in _lines) {
      line.error = null;
    }
    notifyListeners();
    try {
      final result = await _repository.bulkCreate(
        companyId: companyId,
        reason: _reason.trim(),
        rows: _rowsOf(_sent),
      );
      _submitStatus = DataUiStatus.loaded;
      notifyListeners();
      return result;
    } on ApiException catch (e) {
      _submitStatus = DataUiStatus.error;
      final byIndex = EmergencyAdvanceBulkRowError.byIndexFrom(e.details);
      for (final entry in byIndex.entries) {
        if (entry.key >= 0 && entry.key < _sent.length) {
          _sent[entry.key].error = entry.value;
        }
      }
      _submitError = e.message ?? 'Failed to record the requests.';
    } catch (_) {
      _submitStatus = DataUiStatus.error;
      _submitError = _networkError;
    }
    notifyListeners();
    return null;
  }
}
