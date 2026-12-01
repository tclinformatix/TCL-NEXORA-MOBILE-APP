import '../../../models/offboarding/termination_models.dart';
import '../../../routes/app_routes.dart';
import '../../employees/working_location_transfer_details_screen.dart';
import '../../loan/utils/loan_utils.dart';
import '../../salaryAdvance/utils/early_payout_prefill.dart';
import '../../salaryAdvance/utils/my_advance_widgets.dart';
import '../../salaryAdvance/utils/salary_advance_utils.dart';
import '../../salaryAppraisal/utils/salary_increment_utils.dart';

/// An app route and its arguments.
typedef WorkspaceLink = ({String route, Object? arguments});

/// The servers link a record by its **web** path
/// (`/loan/my-loans/12`, `salary/salary-advance-management/4?company_id=1`).
/// This is the app's page for it, or null where the app has none.
WorkspaceLink? workspaceLink(String? deepLink) {
  if (deepLink == null || deepLink.isEmpty) return null;
  final uri = Uri.tryParse(deepLink);
  if (uri == null) return null;
  final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
  if (segments.isEmpty) return null;

  final query = uri.queryParameters;
  final companyId = int.tryParse(query['company_id'] ?? query['company'] ?? '');

  // The one link that names a list with a form to open, not a record.
  if (segments.last == 'my-early-payouts') {
    final runId = int.tryParse(query['early_payout_run'] ?? '');
    return (
      route: AppRoutes.myEarlyPayouts,
      arguments: runId == null ? null : EarlyPayoutPrefill(payrollRunId: runId),
    );
  }

  if (segments.length < 2) return null;
  final page = segments[segments.length - 2];
  final rawId = segments.last;
  final id = int.tryParse(rawId);

  // ERP records are keyed by UUID.
  switch (page) {
    case 'voucher-details':
      return (route: AppRoutes.accountingVoucherDetails, arguments: rawId);
    case 'requisition-details':
      return (route: AppRoutes.requisitionDetails, arguments: rawId);
  }
  if (id == null) return null;

  WorkspaceLink to(String route, [Object? arguments]) =>
      (route: route, arguments: arguments ?? id);

  return switch (page) {
    // The caller's own records.
    'my-leave-requests' => to(AppRoutes.myLeaveRequestDetails),
    'my-regularization-request' => to(
      AppRoutes.attendanceMyRegularizationRequestDetails,
    ),
    'my-loans' => to(
      AppRoutes.myLoanDetails,
      MyLoanDetailsArgs(loanId: id, companyId: companyId),
    ),
    'my-advances' => to(
      AppRoutes.myAdvanceDetails,
      MyAdvanceDetailsArgs(advanceId: id, companyId: companyId),
    ),
    // What an approver acts on.
    'employee-leave-management' => to(AppRoutes.employeeLeaveManagementDetails),
    'employee-encashment' => to(AppRoutes.employeeEncashmentDetails),
    'employee-regularization' => to(
      AppRoutes.attendanceEmployeeRegularizationDetails,
    ),
    'salary-advance-management' => to(
      AppRoutes.salaryAdvanceManagementDetails,
      SalaryAdvanceDetailsArgs(advanceId: id, companyId: companyId),
    ),
    'loan-management' => to(
      AppRoutes.loanManagementDetails,
      LoanDetailsArgs(loanId: id, companyId: companyId),
    ),
    'payroll-run-management' => to(AppRoutes.payrollRunDetails),
    'employee-early-payouts' => to(AppRoutes.employeeEarlyPayoutDetails),
    'employee-resignation-management' => to(
      AppRoutes.employeeResignationDetails,
    ),
    'employee-termination-management' => to(
      AppRoutes.employeeTerminationDetails,
      TerminationDetailsArgs(terminationId: id, companyId: companyId),
    ),
    'employee-working-location-transfer-management' => to(
      AppRoutes.employeeWorkingLocationTransferDetails,
      WorkingLocationTransferDetailsArgs(transferId: id, companyId: companyId),
    ),
    'employee-investment-management' => to(AppRoutes.employeeInvestmentDetails),
    'salary-increment-management' => to(
      AppRoutes.salaryIncrementManagementDetails,
      SalaryIncrementDetailsArgs(requestId: id, companyId: companyId),
    ),
    _ => null,
  };
}

/// Opens [deepLink] over the workspace. False when the app has no page for it.
bool openWorkspaceLink(String? deepLink) {
  final link = workspaceLink(deepLink);
  if (link == null) return false;
  AppRoutes.navigatorKey.currentState?.pushNamed(
    link.route,
    arguments: link.arguments,
  );
  return true;
}
