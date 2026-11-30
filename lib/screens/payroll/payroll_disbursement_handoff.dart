import '../../routes/app_routes.dart';

/// Who was ticked for disbursement on a run's record sheet, handed to the
/// Payroll Disbursement page for that run. The page picks the people up once
/// and forgets them (the web's `sessionStorage` preselection).
class PayrollDisbursementHandoff {
  PayrollDisbursementHandoff._();

  static final Map<int, Set<String>> _pending = {};

  static void put(int runId, Set<String> employeeIds) {
    if (employeeIds.isEmpty) {
      _pending.remove(runId);
    } else {
      _pending[runId] = {...employeeIds};
    }
  }

  /// Forgets every selection, when the session ends.
  static void clear() => _pending.clear();

  /// The employees waiting for [runId], removing them.
  static Set<String> take(int runId) => _pending.remove(runId) ?? const {};
}

/// Opens the Payroll Disbursement page on [runId], with [selection] ticked
/// when it is not empty.
Future<void> openPayrollDisbursementFromSheet({
  required int runId,
  Set<String> selection = const {},
}) async {
  PayrollDisbursementHandoff.put(runId, selection);
  await AppRoutes.navigatorKey.currentState?.pushNamed(
    AppRoutes.payrollDisbursementDetails,
    arguments: runId,
  );
}
