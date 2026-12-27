import '../models/offboarding/termination_models.dart';
import '../screens/employees/working_location_transfer_details_screen.dart';
import '../screens/loan/utils/loan_utils.dart';
import '../screens/salaryAdvance/utils/early_payout_prefill.dart';
import '../screens/salaryAdvance/utils/my_advance_widgets.dart';
import '../screens/salaryAdvance/utils/salary_advance_utils.dart';
import '../screens/salaryAppraisal/utils/salary_increment_utils.dart';
import 'app_routes.dart';

/// Where a link the server sent leads inside the app.
sealed class AppLink {
  const AppLink();
}

/// A page of the app. A [detail] page is pushed over whatever is on screen, so
/// back returns to it; a list is a top-level destination, reached the way the
/// drawer reaches it.
class PageLink extends AppLink {
  final String route;
  final Object? arguments;
  final bool detail;

  const PageLink(this.route, {this.arguments, this.detail = true});

  @override
  bool operator ==(Object other) =>
      other is PageLink &&
      other.route == route &&
      other.arguments == arguments &&
      other.detail == detail;

  @override
  int get hashCode => Object.hash(route, arguments, detail);

  @override
  String toString() => 'PageLink($route, $arguments, detail: $detail)';
}

/// A file the server prepared and signed with a token of its own.
class DownloadLink extends AppLink {
  final Uri uri;

  const DownloadLink(this.uri);
}

/// Turns the links the HRM server puts in notifications and approval rows into
/// pages of the app.
///
/// The servers link a record by its **web** address, either whole
/// (`https://hrm.example.com/loan/my-loans/12?company=3`) or as a path
/// (`/loan/my-loans/12`, `salary/salary-advance-management/4?company_id=1`). The
/// address of the web site means nothing here, so only the path and the query
/// are read: the last segment names a record and the one before it the page.
/// Anything that is not a plain web link, or that the app has no page for,
/// resolves to null, never to a guess.
class AppLinks {
  AppLinks._();

  /// A link longer than this is not one the server wrote.
  static const int _maxLength = 2048;

  /// The page a link leads to, or null. [apiHost] is the host the app's own
  /// API runs on: a prepared download is only followed from there.
  static AppLink? resolve(String? link, {String? apiHost}) {
    final uri = _parse(link);
    if (uri == null) return null;
    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (segments.isEmpty) return null;

    if (segments.contains('download-temp')) {
      final sameHost = apiHost != null && uri.host == apiHost;
      return uri.hasScheme && sameHost ? DownloadLink(uri) : null;
    }

    final query = uri.queryParameters;
    final companyId = int.tryParse(
      query['company_id'] ?? query['company'] ?? '',
    );

    // The one link that names a list with a form to open, not a record.
    if (segments.last == 'my-early-payouts') {
      final runId = int.tryParse(query['early_payout_run'] ?? '');
      return PageLink(
        AppRoutes.myEarlyPayouts,
        arguments: runId == null
            ? null
            : EarlyPayoutPrefill(payrollRunId: runId),
        detail: false,
      );
    }

    // A settlement sits under the page of whoever is to read it: the employee's
    // loans, or the repayments its approvers work from.
    if (segments.length >= 3 && segments[segments.length - 2] == 'settlements') {
      final id = int.tryParse(segments.last);
      final route = switch (segments[segments.length - 3]) {
        'my-loans' => AppRoutes.myLoanSettlementDetails,
        'loan-repayments' => AppRoutes.loanSettlementDetails,
        _ => null,
      };
      return id == null || route == null
          ? null
          : PageLink(route, arguments: id);
    }

    if (segments.length >= 2) {
      final record = _record(
        page: segments[segments.length - 2],
        rawId: segments.last,
        companyId: companyId,
      );
      if (record != null) return record;
    }
    final list = _lists[segments.last];
    return list == null ? null : PageLink(list, detail: false);
  }

  static Uri? _parse(String? link) {
    final raw = link?.trim();
    if (raw == null || raw.isEmpty || raw.length > _maxLength) return null;
    final uri = Uri.tryParse(raw);
    if (uri == null) return null;
    // Only a web link or a path: never `javascript:`, `intent:`, `file:`.
    if (uri.hasScheme && uri.scheme != 'http' && uri.scheme != 'https') {
      return null;
    }
    return uri;
  }

  static PageLink? _record({
    required String page,
    required String rawId,
    required int? companyId,
  }) {
    // ERP records are keyed by UUID.
    switch (page) {
      case 'voucher-details':
        return PageLink(AppRoutes.accountingVoucherDetails, arguments: rawId);
      case 'requisition-details':
        return PageLink(AppRoutes.requisitionDetails, arguments: rawId);
    }
    final id = int.tryParse(rawId);
    if (id == null) return null;

    PageLink to(String route, [Object? arguments]) =>
        PageLink(route, arguments: arguments ?? id);

    return switch (page) {
      // The caller's own records.
      'my-leave-requests' => to(AppRoutes.myLeaveRequestDetails),
      'my-encashment-requests' => to(AppRoutes.myEncashmentRequestDetails),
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
      'my-early-payouts' => to(AppRoutes.myEarlyPayoutDetails),
      'my-resignation-requests' => to(AppRoutes.myResignationRequestDetails),
      'my-investment-requests' => to(AppRoutes.myInvestmentRequestDetails),
      'working-location-transfer-requests' => to(
        AppRoutes.myWorkingLocationTransferRequestDetails,
      ),
      'employee-salary-increment-request' => to(
        AppRoutes.mySalaryIncrementDetails,
        SalaryIncrementDetailsArgs(requestId: id, companyId: companyId),
      ),
      // What an approver acts on.
      'employee-leave-management' => to(
        AppRoutes.employeeLeaveManagementDetails,
      ),
      'employee-encashment' => to(AppRoutes.employeeEncashmentDetails),
      'employee-regularization' => to(
        AppRoutes.attendanceEmployeeRegularizationDetails,
      ),
      'salary-advance-management' => to(
        AppRoutes.salaryAdvanceManagementDetails,
        SalaryAdvanceDetailsArgs(advanceId: id, companyId: companyId),
      ),
      // The web's approval page for a loan request is the loan's own page.
      'loan-management' || 'employee-loan-request' => to(
        AppRoutes.loanManagementDetails,
        LoanDetailsArgs(loanId: id, companyId: companyId),
      ),
      'payroll-run-management' => to(AppRoutes.payrollRunDetails),
      'employee-early-payouts' => to(AppRoutes.employeeEarlyPayoutDetails),
      'emergency-advance-payouts' => to(
        AppRoutes.emergencyAdvancePayoutDetails,
      ),
      'mess-fooding-management' => to(AppRoutes.messFoodingManagementDetails),
      'employee-resignation-management' => to(
        AppRoutes.employeeResignationDetails,
      ),
      'employee-termination-management' => to(
        AppRoutes.employeeTerminationDetails,
        TerminationDetailsArgs(terminationId: id, companyId: companyId),
      ),
      'employee-working-location-transfer-management' => to(
        AppRoutes.employeeWorkingLocationTransferDetails,
        WorkingLocationTransferDetailsArgs(
          transferId: id,
          companyId: companyId,
        ),
      ),
      'employee-investment-management' => to(
        AppRoutes.employeeInvestmentDetails,
      ),
      'salary-increment-management' ||
      'employee-salary-increment-management' => to(
        AppRoutes.salaryIncrementManagementDetails,
        SalaryIncrementDetailsArgs(requestId: id, companyId: companyId),
      ),
      _ => null,
    };
  }

  /// Pages a link names without a record (the last segment alone).
  static const Map<String, String> _lists = {
    'record-attendance': AppRoutes.attendanceRecords,
    'my-leave-requests': AppRoutes.myLeaveRequests,
    'employee-leave-management': AppRoutes.employeeLeaveManagement,
    'my-encashment-requests': AppRoutes.myEncashmentRequests,
    'employee-encashment': AppRoutes.employeeEncashmentManagement,
    'my-regularization-request': AppRoutes.attendanceMyRegularizationRequest,
    'employee-regularization': AppRoutes.attendanceEmployeeRegularization,
    'my-loans': AppRoutes.myLoans,
    'loan-repayments': AppRoutes.loanRepayments,
    'payroll-record-management': AppRoutes.payrollRecords,
    'loan-management': AppRoutes.loanManagement,
    'my-advances': AppRoutes.myAdvances,
    'salary-advance-management': AppRoutes.salaryAdvanceManagement,
    'employee-early-payouts': AppRoutes.employeeEarlyPayouts,
    'emergency-advance-payouts': AppRoutes.emergencyAdvancePayouts,
    'bonus-records': AppRoutes.bonusRecords,
    'payroll-run-management': AppRoutes.payrollRun,
    'payroll-disbursement': AppRoutes.payrollDisbursement,
    'my-resignation-requests': AppRoutes.myResignationRequests,
    'employee-resignation-management': AppRoutes.employeeResignationManagement,
    'employee-termination-management': AppRoutes.employeeTerminationManagement,
    'my-investment-requests': AppRoutes.myInvestmentRequests,
    'employee-investment-management': AppRoutes.employeeInvestmentManagement,
    'mess-fooding-management': AppRoutes.messFoodingManagement,
    'my-salary-increments': AppRoutes.mySalaryIncrements,
    'employee-salary-increment-request': AppRoutes.mySalaryIncrements,
    'employee-salary-increment-management': AppRoutes.salaryIncrementManagement,
    'salary-increment-management': AppRoutes.salaryIncrementManagement,
    'employee-working-location-transfer-management':
        AppRoutes.employeeWorkingLocationTransferManagement,
    'working-location-transfer-requests':
        AppRoutes.myWorkingLocationTransferRequests,
    'analytics': AppRoutes.dashboardsAnalytics,
  };
}
