import '../../../routes/app_routes.dart';

/// What the early payout request form opens with when another screen sends the
/// user there: the payroll run the money comes from, who it is for, and any text
/// already typed. It is the only way into the pre-filled form — a screen that
/// finds a payroll approved (the salary advance forms today, payroll itself
/// later) builds one and calls [openEarlyPayoutRequest]; the early payout list
/// opens its create form from it, never submitting anything.
///
/// Everything but [payrollRunId] is optional, and the names are only for display:
/// the form lists runs and employees a page at a time, so the ones named here may
/// not be in the loaded page and are shown from these instead.
class EarlyPayoutPrefill {
  final int payrollRunId;

  /// Scopes the payroll-run lookup; null falls back to the list's own company.
  final int? companyId;

  /// Only used when HR raises the request for an employee
  /// (`onBehalfOfEmployee`): a self-service request is always the caller's own.
  final String? employeeId;
  final String? employeeName;

  /// The run's pay period, shown when the run isn't among the loaded options.
  final String? periodName;
  final String reason;
  final String remarks;

  const EarlyPayoutPrefill({
    required this.payrollRunId,
    this.companyId,
    this.employeeId,
    this.employeeName,
    this.periodName,
    this.reason = '',
    this.remarks = '',
  });
}

/// Opens the early payout request form, pre-filled, on top of the current screen
/// (so anything typed there survives the trip back). [onBehalfOfEmployee] picks
/// Employee Early Payouts, where HR chooses the employee; otherwise it is My
/// Early Payouts, the signed-in employee's own. Each screen applies its own
/// permission: without `create` it says so instead of opening the form.
void openEarlyPayoutRequest(
  EarlyPayoutPrefill prefill, {
  required bool onBehalfOfEmployee,
}) {
  AppRoutes.navigatorKey.currentState?.pushNamed(
    onBehalfOfEmployee
        ? AppRoutes.employeeEarlyPayouts
        : AppRoutes.myEarlyPayouts,
    arguments: prefill,
  );
}
