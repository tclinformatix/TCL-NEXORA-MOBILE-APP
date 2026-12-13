
import '../../models/salaryAdvance/emergency_advance_payout_models.dart';
import '../../repositories/salaryAdvanceRepositories/emergency_advance_payout_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// State behind the create and edit forms of Emergency Advance & Early Payouts,
/// owned by the form sheet (so the sheet works wherever it is opened from, and a sheet is
/// built above the page that opened it).
///
/// The form is a chain: Company → Employee → Pay Period, and the pay period is
/// what decides everything. Picking an employee loads their side panels
/// ([employeeContext]) and the pay periods a request can still be raised
/// against; picking a period asks the server ([creationState]) which flow will
/// resolve the request (payroll or a salary advance), the most it can be for,
/// and whether anything can be recorded at all. Recording moves no money. Each
/// step discards whatever hung off the one before, and a response for a pick the
/// user has since changed is dropped.
///
/// The edit sheet ([EmergencyAdvancePayoutFormProvider.edit]) starts at the end
/// of the chain, on an existing record, and can only change the pay period. The
/// server is asked about a period the record would move to, not about its own.
class EmergencyAdvancePayoutFormProvider extends SafeChangeNotifier {
  final EmergencyAdvancePayoutRepository _repository;

  EmergencyAdvancePayoutFormProvider({
    required EmergencyAdvancePayoutRepository repository,
    int? companyId,
  }) : _repository = repository,
       _companyId = companyId,
       recordId = null,
       _ownPeriodId = null;

  EmergencyAdvancePayoutFormProvider.edit({
    required EmergencyAdvancePayoutRepository repository,
    required int companyId,
    required String employeeId,
    required int this.recordId,
    required int payPeriodId,
  }) : _repository = repository,
       _companyId = companyId,
       _employeeId = employeeId,
       _ownPeriodId = payPeriodId,
       _periodId = payPeriodId;

  /// The record being edited; null when creating one.
  final int? recordId;
  final int? _ownPeriodId;

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  // A sheet can be closed while its options are still on the way.
  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  // ── Company ───────────────────────────────────────────────────────────────

  int? _companyId;

  int? get companyId => _companyId;

  /// Picks the company and loads its employees; everything below it is cleared.
  Future<void> selectCompany(int? id) async {
    if (id == _companyId) return;
    _companyId = id;
    _clearEmployee();
    _employees.reset();
    notifyListeners();
    await loadEmployees();
  }

  // ── Employee ──────────────────────────────────────────────────────────────

  final PagedOptionList<EmergencyAdvanceEmployeeOption> _employees =
      PagedOptionList();
  bool _employeesLoading = false;
  String? _employeeId;

  List<EmergencyAdvanceEmployeeOption> get employees => _employees.items;
  bool get employeesHasMore => _employees.hasMore;
  bool get employeesLoadingMore => _employees.isLoadingMore;
  bool get employeesLoading => _employeesLoading;
  String? get employeeId => _employeeId;

  PagedOptionFetcher<EmergencyAdvanceEmployeeOption> _employeeFetcher(
    int companyId,
  ) {
    return (search, pageParams) async {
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
  }

  Future<void> loadEmployees() async {
    final companyId = _companyId;
    if (companyId == null) return;
    _employeesLoading = true;
    notifyListeners();
    try {
      await _employees.search('', _employeeFetcher(companyId), notifyListeners);
    } finally {
      _employeesLoading = false;
      notifyListeners();
    }
  }

  Future<void> searchEmployees(String query) async {
    final companyId = _companyId;
    if (companyId == null) return;
    await _employees.search(
      query,
      _employeeFetcher(companyId),
      notifyListeners,
    );
  }

  Future<void> loadMoreEmployees() async {
    final companyId = _companyId;
    if (companyId == null) return;
    await _employees.loadMore(_employeeFetcher(companyId), notifyListeners);
  }

  /// Picks the employee. Their summary panels and the pay periods that apply to
  /// them load together; the previous employee's period and state are dropped.
  Future<void> selectEmployee(String? id) async {
    if (id == _employeeId) return;
    _clearEmployee();
    _employeeId = id;
    notifyListeners();
    final companyId = _companyId;
    if (id == null || companyId == null) return;
    await Future.wait([
      _loadContext(companyId, id),
      _loadPeriods(companyId, id),
    ]);
  }

  void _clearEmployee() {
    _employeeId = null;
    _contextToken++;
    _contextStatus = DataUiStatus.initial;
    _contextError = null;
    _context = null;
    _periods.reset();
    _periodsLoading = false;
    _clearPeriod();
  }

  // ── Employee context (side panels) ────────────────────────────────────────

  DataUiStatus _contextStatus = DataUiStatus.initial;
  String? _contextError;
  EmergencyAdvanceEmployeeContext? _context;
  int _contextToken = 0;

  DataUiStatus get contextStatus => _contextStatus;
  String? get contextError => _contextError;
  EmergencyAdvanceEmployeeContext? get employeeContext => _context;

  Future<void> _loadContext(int companyId, String employeeId) async {
    final token = ++_contextToken;
    _contextStatus = DataUiStatus.loading;
    _contextError = null;
    notifyListeners();
    try {
      final result = await _repository.fetchEmployeeContext(
        companyId: companyId,
        employeeId: employeeId,
      );
      if (token != _contextToken) return;
      _context = result;
      _contextStatus = DataUiStatus.loaded;
    } on ApiException catch (error) {
      if (token != _contextToken) return;
      _contextStatus = DataUiStatus.error;
      _contextError = error.message ?? 'Could not load the employee summary.';
    } catch (_) {
      if (token != _contextToken) return;
      _contextStatus = DataUiStatus.error;
      _contextError =
          'Network error. Please check your connection and try again.';
    }
    notifyListeners();
  }

  // ── Pay period ────────────────────────────────────────────────────────────

  final PagedOptionList<EmergencyAdvancePayPeriodOption> _periods =
      PagedOptionList();
  bool _periodsLoading = false;
  int? _periodId;

  List<EmergencyAdvancePayPeriodOption> get periods => _periods.items;
  bool get periodsHasMore => _periods.hasMore;
  bool get periodsLoadingMore => _periods.isLoadingMore;
  bool get periodsLoading => _periodsLoading;
  int? get periodId => _periodId;

  PagedOptionFetcher<EmergencyAdvancePayPeriodOption> _periodFetcher(
    int companyId,
    String employeeId,
  ) {
    return (search, pageParams) async {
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

  /// The pay periods of the employee already chosen (the edit sheet).
  Future<void> loadPeriods() async {
    final companyId = _companyId;
    final employeeId = _employeeId;
    if (companyId == null || employeeId == null) return;
    await _loadPeriods(companyId, employeeId);
  }

  Future<void> _loadPeriods(int companyId, String employeeId) async {
    _periodsLoading = true;
    notifyListeners();
    try {
      await _periods.search(
        '',
        _periodFetcher(companyId, employeeId),
        notifyListeners,
      );
    } finally {
      _periodsLoading = false;
      notifyListeners();
    }
  }

  Future<void> searchPeriods(String query) async {
    final companyId = _companyId;
    final employeeId = _employeeId;
    if (companyId == null || employeeId == null) return;
    await _periods.search(
      query,
      _periodFetcher(companyId, employeeId),
      notifyListeners,
    );
  }

  Future<void> loadMorePeriods() async {
    final companyId = _companyId;
    final employeeId = _employeeId;
    if (companyId == null || employeeId == null) return;
    await _periods.loadMore(
      _periodFetcher(companyId, employeeId),
      notifyListeners,
    );
  }

  /// Picks the pay period and asks the server what may be done with it.
  Future<void> selectPeriod(int? id) async {
    if (id == _periodId) return;
    _clearPeriod();
    _periodId = id;
    notifyListeners();
    final companyId = _companyId;
    final employeeId = _employeeId;
    if (id == null || companyId == null || employeeId == null) return;
    if (id == _ownPeriodId) return;
    await _loadCreationState(companyId, employeeId, id);
  }

  // ── Creation state ────────────────────────────────────────────────────────

  DataUiStatus _stateStatus = DataUiStatus.initial;
  String? _stateError;
  EmergencyAdvanceCreationState? _state;
  int _stateToken = 0;

  DataUiStatus get stateStatus => _stateStatus;
  String? get stateError => _stateError;
  EmergencyAdvanceCreationState? get creationState => _state;

  void _clearPeriod() {
    _periodId = null;
    _stateToken++;
    _stateStatus = DataUiStatus.initial;
    _stateError = null;
    _state = null;
    _submitStatus = DataUiStatus.initial;
    _submitError = null;
  }

  Future<void> _loadCreationState(
    int companyId,
    String employeeId,
    int periodId,
  ) async {
    final token = ++_stateToken;
    _stateStatus = DataUiStatus.loading;
    _stateError = null;
    notifyListeners();
    try {
      final result = await _repository.fetchCreationState(
        companyId: companyId,
        employeeId: employeeId,
        payPeriodId: periodId,
        recordId: recordId,
      );
      if (token != _stateToken) return;
      _state = result;
      _stateStatus = DataUiStatus.loaded;
    } on ApiException catch (error) {
      if (token != _stateToken) return;
      _stateStatus = DataUiStatus.error;
      _stateError =
          error.message ?? 'Could not read the payroll for this period.';
    } catch (_) {
      if (token != _stateToken) return;
      _stateStatus = DataUiStatus.error;
      _stateError =
          'Network error. Please check your connection and try again.';
    }
    notifyListeners();
  }

  // ── Submit ────────────────────────────────────────────────────────────────

  DataUiStatus _submitStatus = DataUiStatus.initial;
  String? _submitError;

  DataUiStatus get submitStatus => _submitStatus;
  bool get isSubmitting => _submitStatus == DataUiStatus.loading;

  /// The backend's reason for refusing the last submit (nothing was saved),
  /// shown in the form so it can be corrected.
  String? get submitError => _submitError;

  /// Records the request and returns the saved record (null on failure — see
  /// [submitError]). Nothing is paid; the record starts unresolved. [amount]
  /// above the creation state's predicted maximum is recorded only with
  /// [acknowledgeOverCap] (the user confirmed it).
  Future<EmergencyAdvancePayoutDetail?> submit({
    required double amount,
    required String reason,
    required String remarks,
    bool acknowledgeOverCap = false,
  }) async {
    final companyId = _companyId;
    final employeeId = _employeeId;
    final periodId = _periodId;
    final state = _state;
    if (isSubmitting ||
        companyId == null ||
        employeeId == null ||
        periodId == null ||
        state == null ||
        state.isBlocked) {
      return null;
    }
    _submitStatus = DataUiStatus.loading;
    _submitError = null;
    notifyListeners();
    try {
      final record = await _repository.create(
        companyId: companyId,
        employeeId: employeeId,
        payPeriodId: periodId,
        amount: amount,
        reason: reason,
        remarks: remarks,
        acknowledgeOverCap: acknowledgeOverCap,
      );
      _submitStatus = DataUiStatus.loaded;
      notifyListeners();
      return record;
    } on ApiException catch (error) {
      _submitStatus = DataUiStatus.error;
      _submitError = error.message ?? 'Could not record the request.';
    } catch (_) {
      _submitStatus = DataUiStatus.error;
      _submitError =
          'Network error. Please check your connection and try again.';
    }
    notifyListeners();
    return null;
  }
}
