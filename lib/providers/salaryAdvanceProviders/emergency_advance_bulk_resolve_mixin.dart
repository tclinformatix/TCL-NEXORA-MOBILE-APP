import '../../models/salaryAdvance/emergency_advance_payout_models.dart';
import '../../repositories/salaryAdvanceRepositories/emergency_advance_payout_repository.dart';
import '../../repositories/salaryAdvanceRepositories/salary_advance_management_repository.dart';
import '../../utils/api_exception.dart';
import '../../widgets/general/show_toast_message.dart';
import '../../widgets/sections/payroll_breakdown_view.dart'
    show formatPayrollAmount;
import '../safe_change_notifier.dart';
import '../selection_mode_mixin.dart';

/// Resolving several emergency requests from their list: which step is on offer,
/// which rows may be ticked, and the three runs.
///
/// A step is offered only while the Next Step filter names one that can be taken
/// for several records at once (pay from payroll, raise the advance, disburse
/// it): the filter is the action, and only rows on that step can be ticked. The
/// runs are the real flows, so each needs their permissions as well as
/// `resolve` ([canBulkResolve]).
mixin EmergencyAdvanceBulkResolveMixin
    on SafeChangeNotifier, SelectionModeMixin<int> {
  /// The steps the list can take for several records at once.
  static const bulkSteps = {
    EmergencyAdvanceNextAction.payFromPayroll,
    EmergencyAdvanceNextAction.startAdvance,
    EmergencyAdvanceNextAction.disburseAdvance,
  };

  EmergencyAdvancePayoutRepository get bulkRepository;
  List<EmergencyAdvancePayoutListItem> get items;
  int? get selectedCompanyId;
  String? get selectedNextAction;

  /// Whether the signed-in user may take [nextAction] for several records.
  bool canBulkResolve(String nextAction);

  /// Re-reads the current page of the list.
  Future<void> refreshAfterChange();

  /// The step on offer now, or null.
  String? get bulkStep {
    final step = selectedNextAction;
    return step != null && bulkSteps.contains(step) && canBulkResolve(step)
        ? step
        : null;
  }

  bool isBulkSelectable(EmergencyAdvancePayoutListItem item) =>
      bulkStep != null && item.nextAction.key == bulkStep;

  List<int> get selectableIds => [
    for (final item in items)
      if (isBulkSelectable(item)) item.id,
  ];

  /// How many payroll runs the ticked rows are in. One run is one voucher, so
  /// paying from payroll is held to one.
  int get selectedRunCount => {
    for (final item in items)
      if (isSelected(item.id)) ?item.payrollRunId,
  }.length;

  bool get selectionSpansRuns =>
      bulkStep == EmergencyAdvanceNextAction.payFromPayroll &&
      selectedRunCount > 1;

  /// Long press on a row: does nothing while no bulk step is on offer.
  void startSelectionMode(EmergencyAdvancePayoutListItem item) {
    if (bulkStep == null) return;
    enterSelectionMode(isBulkSelectable(item) ? item.id : null);
  }

  void toggleItemSelection(EmergencyAdvancePayoutListItem item) {
    if (isBulkSelectable(item)) toggleSelection(item.id);
  }

  void toggleSelectAll() {
    final all = selectableIds;
    if (all.every(isSelected)) {
      deselectAll();
    } else {
      selectAll(all);
    }
  }

  /// After the list was re-read: a tick on a row that is no longer shown, or no
  /// longer on the step, is one nobody can see and must not be acted on. With no
  /// step left to take, selection mode ends.
  void pruneSelection() {
    if (!isSelectionMode) return;
    if (bulkStep == null) {
      resetSelectionMode();
      return;
    }
    final keep = selectableIds.toSet();
    selectedIds.removeWhere((id) => !keep.contains(id));
  }

  bool _preparingBulk = false;

  /// The ticked records are being re-read before a sheet opens.
  bool get isPreparingBulk => _preparingBulk;

  void _setPreparing(bool value) {
    _preparingBulk = value;
    notifyListeners();
  }

  /// Reads the live state of the ticked records — a list row can be stale — and
  /// answers those still on the step. Null when there is nothing to open a sheet
  /// with; why has been toasted.
  Future<List<EmergencyAdvanceBulkRecord>?> prepareBulk() async {
    final step = bulkStep;
    final companyId = selectedCompanyId;
    if (step == null || companyId == null || !hasSelection) return null;
    if (_preparingBulk) return null;
    _setPreparing(true);
    try {
      final answer = await bulkRepository.fetchBulkResolution(
        companyId: companyId,
        ids: selectedIds.toList(),
      );
      final current = [
        for (final record in answer.results)
          if (record.resolution.nextAction.key == step) record,
      ];
      final dropped = [
        for (final record in answer.results)
          if (record.resolution.nextAction.key != step) record.id,
        ...answer.missing,
      ];
      if (dropped.isNotEmpty) {
        final one = dropped.length == 1;
        CustomToast.showToast(
          '${dropped.map((id) => '#$id').join(', ')} no longer '
          '${one ? 'needs' : 'need'} "${emergencyAdvanceNextActionLabel(step)}" '
          'and ${one ? 'was' : 'were'} left out.',
          type: ToastType.info,
        );
      }
      if (current.isEmpty) {
        await refreshAfterChange();
        return null;
      }
      if (step == EmergencyAdvanceNextAction.payFromPayroll) {
        final problem = _payrollBatchProblem(current);
        if (problem != null) {
          CustomToast.showToast(problem, type: ToastType.warning);
          return null;
        }
      }
      return current;
    } on ApiException catch (error) {
      CustomToast.showToast(
        error.message ?? 'Could not load the selected requests.',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    } finally {
      _setPreparing(false);
    }
    return null;
  }

  /// The server's two refusals that no amount typed in the window can fix.
  String? _payrollBatchProblem(List<EmergencyAdvanceBulkRecord> records) {
    final runs = {
      for (final record in records) record.resolution.payroll.runId,
    };
    if (runs.length != 1 || runs.first == null) {
      return 'The selected requests are in more than one payroll run. Filter '
          'by one pay period to pay them together.';
    }
    final employees = {for (final record in records) record.employeeId};
    if (employees.length != records.length) {
      return 'Two of the selected requests are for the same employee and '
          'payroll. Pay them one at a time.';
    }
    return null;
  }

  Future<void> _finishBulk() async {
    exitSelectionMode();
    await refreshAfterChange();
  }

  /// Pays [records] on one voucher. [payment] is the pay window's answer, with
  /// an amount per employee; only the people it names are sent. False leaves the
  /// window open: nothing was paid.
  Future<bool> bulkPayFromPayroll(
    List<EmergencyAdvanceBulkRecord> records,
    Map<String, dynamic> payment,
  ) async {
    final amounts = payment['amounts'] as Map<String, String>;
    try {
      final paid = await bulkRepository.bulkResolveViaPayroll(
        ids: [
          for (final record in records)
            if (amounts.containsKey(record.employeeId)) record.id,
        ],
        payment: payment,
      );
      CustomToast.showToast(
        'Paid ${paid.count} request${paid.count == 1 ? '' : 's'} from '
        '${paid.payrollRun} (${formatPayrollAmount(paid.total)}) on one voucher.',
        type: ToastType.success,
      );
      await _finishBulk();
      return true;
    } on ApiException catch (error) {
      final rows = error.details?['rows'];
      final named = [
        if (rows is List)
          for (final row in rows)
            if (row is Map) '#${row['id']}: ${row['error']}',
      ].join(' · ');
      CustomToast.showToast(
        [
          error.message ?? 'The payment did not go through. Nothing was paid.',
          if (named.isNotEmpty) named,
        ].join(' '),
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    return false;
  }

  /// Raises the advances. The sheet shows the outcome per record, and a failure
  /// of the whole request, so this throws rather than toasting.
  Future<EmergencyAdvanceBulkRaiseResult> bulkStartAdvance(
    List<({int id, double amount})> requests,
    String remarks,
  ) async {
    final result = await bulkRepository.bulkStartAdvance(
      items: requests,
      remarks: remarks,
    );
    await _finishBulk();
    return result;
  }

  /// Disburses the records' advances in one batch, through the Salary Advance
  /// Management call. False leaves the sheet open: nothing was paid.
  Future<bool> bulkDisburse(
    SalaryAdvanceManagementRepository advances,
    Map<String, dynamic> payload,
  ) async {
    try {
      final result = await advances.disburseBatch(payload);
      CustomToast.showToast(
        result.message.isNotEmpty
            ? result.message
            : 'Salary advances disbursed successfully',
        type: ToastType.success,
      );
      await _finishBulk();
      return true;
    } on ApiException catch (error) {
      CustomToast.showToast(
        error.message ?? 'Failed to disburse selected salary advances',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    return false;
  }
}
