
import '../../models/payroll/payroll_cost_center_models.dart';
import '../../models/payroll/payroll_run_models.dart';
import '../../repositories/payrollRepositories/payroll_cost_center_repository.dart';
import '../../utils/api_exception.dart';
import '../../widgets/general/show_toast_message.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

const String _networkError =
    'Network error. Please check your connection and try again.';

/// The Employee Cost Centres sheet. Two jobs, two lists:
///
/// - **Needs assignment** is the blocking one: an employee with no cost centre
///   stops a run reaching the ledger. Pick one for each and save them together.
/// - **Assigned** is for afterwards: change or remove an assignment. One is
///   only a fallback, used while the employee's payroll location has no active
///   cost centre.
///
/// Owned by the sheet. [extraEmployees] are a run's own unassigned employees
/// (leavers included), which the company list of *active* employees misses.
class PayrollCostCenterProvider extends SafeChangeNotifier {
  final PayrollCostCenterRepository _repository;
  final int companyId;
  final List<PayrollCoverageEmployee> extraEmployees;

  PayrollCostCenterProvider({
    required PayrollCostCenterRepository repository,
    required this.companyId,
    this.extraEmployees = const [],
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

  // ── Needs assignment ──────────────────────────────────────────────────────

  bool _loading = false;
  String? _loadError;
  List<PayrollCoverageEmployee> _employees = const [];
  List<PayrollCostCenter> _costCenters = const [];
  String _erpCompanyId = '';
  Map<String, String> _selections = {};
  bool _submitting = false;

  bool get isLoading => _loading;
  String? get loadError => _loadError;
  List<PayrollCoverageEmployee> get employees => _employees;
  List<PayrollCostCenter> get costCenters => _costCenters;
  bool get isSubmitting => _submitting;

  String? selectionOf(String employeeId) => _selections[employeeId];

  /// How many employees have a cost centre chosen.
  int get chosenCount =>
      _employees.where((e) => _selections.containsKey(e.employeeId)).length;

  List<PayrollCoverageEmployee> filteredEmployees(String search) {
    final term = search.trim().toLowerCase();
    if (term.isEmpty) return _employees;
    return [
      for (final e in _employees)
        if ('${e.employeeId} ${e.employeeName} ${e.locationName}'
            .toLowerCase()
            .contains(term))
          e,
    ];
  }

  /// Answers how many employees of the company still need a cost centre.
  Future<int> loadUnassigned() async {
    _loading = true;
    _loadError = null;
    _notify();
    int remaining = 0;
    try {
      final result = await _repository.fetchUnassigned(companyId);
      final known = {for (final e in result.employees) e.employeeId};
      _employees = [
        // ERP cannot hold an assignment for someone it has never received.
        for (final e in extraEmployees)
          if (e.isAssignable && !known.contains(e.employeeId)) e,
        ...result.employees,
      ];
      _costCenters = result.costCenters;
      _erpCompanyId = result.erpCompanyId;
      _selections = {};
      remaining = result.count;
    } on ApiException catch (e) {
      _loadError = e.message ?? 'Failed to load employees.';
    } catch (_) {
      _loadError = _networkError;
    }
    _loading = false;
    _notify();
    return remaining;
  }

  void select(String employeeId, String? costCenterId) {
    if (costCenterId == null || costCenterId.isEmpty) {
      _selections.remove(employeeId);
    } else {
      _selections[employeeId] = costCenterId;
    }
    _notify();
  }

  /// One cost centre for every employee currently [shown] — the common case,
  /// where a whole location's people belong to the same centre.
  void applyToAll(String costCenterId, List<PayrollCoverageEmployee> shown) {
    for (final e in shown) {
      _selections[e.employeeId] = costCenterId;
    }
    _notify();
  }

  /// Saves every chosen assignment in one all-or-nothing call. Answers how
  /// many employees still need one, or `null` on a refusal (nothing written).
  Future<int?> submit() async {
    final payload = [
      for (final e in _employees)
        if (_selections.containsKey(e.employeeId))
          {
            'employee': e.employeeId,
            'cost_center': _selections[e.employeeId],
            'assignment_reason': e.reason.isEmpty
                ? 'MANUAL_OVERRIDE'
                : e.reason,
          },
    ];
    if (payload.isEmpty) {
      CustomToast.showToast(
        'Pick a cost centre for at least one employee.',
        type: ToastType.warning,
      );
      return null;
    }

    _submitting = true;
    _notify();
    int? remaining;
    try {
      final saved = await _repository.bulkAssign(
        erpCompanyId: _erpCompanyId,
        assignments: payload,
      );
      remaining = await loadUnassigned();
      CustomToast.showToast(
        remaining > 0
            ? '$saved employee(s) assigned. $remaining still need a cost '
                  'centre.'
            : '$saved employee(s) assigned. Payroll can now be posted.',
        type: remaining > 0 ? ToastType.warning : ToastType.success,
      );
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to assign cost centres.',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    _submitting = false;
    _notify();
    return remaining;
  }

  // ── Assigned ──────────────────────────────────────────────────────────────

  List<PayrollCostCenterAssignment> _assignments = const [];
  bool _assignmentsLoading = false;
  bool _assignmentsLoaded = false;
  String? _savingId;

  List<PayrollCostCenterAssignment> get assignments => _assignments;
  bool get assignmentsLoading => _assignmentsLoading;

  /// The assignment being changed or removed.
  String? get savingId => _savingId;

  List<PayrollCostCenterAssignment> filteredAssignments(String search) => [
    for (final a in _assignments)
      if (a.matches(search)) a,
  ];

  Future<void> ensureAssignments() async {
    if (_assignmentsLoaded || _assignmentsLoading) return;
    await loadAssignments();
  }

  Future<void> loadAssignments() async {
    _assignmentsLoading = true;
    _notify();
    try {
      _assignments = await _repository.fetchAssignments(companyId);
      _assignmentsLoaded = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to load existing assignments.',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    _assignmentsLoading = false;
    _notify();
  }

  Future<bool> changeAssignment(
    PayrollCostCenterAssignment row,
    String? costCenterId,
  ) async {
    if (costCenterId == null ||
        costCenterId.isEmpty ||
        costCenterId == row.costCenterId ||
        _savingId != null) {
      return false;
    }
    _savingId = row.id;
    _notify();
    bool ok = false;
    try {
      await _repository.updateAssignment(row.id, costCenterId);
      CustomToast.showToast(
        'Updated ${row.displayName}.',
        type: ToastType.success,
      );
      ok = true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to update the assignment.',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    _savingId = null;
    if (ok) {
      await loadAssignments();
    } else {
      _notify();
    }
    return ok;
  }

  /// Drops the assignment: the employee falls back to their location, and is
  /// flagged again if that resolves to nothing. Answers how many employees
  /// need a cost centre afterwards, or `null` on a refusal.
  Future<int?> removeAssignment(PayrollCostCenterAssignment row) async {
    if (_savingId != null) return null;
    _savingId = row.id;
    _notify();
    int? remaining;
    try {
      await _repository.deactivateAssignment(row.id);
      CustomToast.showToast(
        'Removed. ${row.displayName} falls back to their location, and will '
        'be flagged again if it resolves to nothing.',
        type: ToastType.info,
      );
      _savingId = null;
      await loadAssignments();
      remaining = await loadUnassigned();
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to remove the assignment.',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    _savingId = null;
    _notify();
    return remaining;
  }
}
