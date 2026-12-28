import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/routes/app_links.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/loan/utils/loan_utils.dart';
import 'package:nexora/screens/salaryAdvance/utils/early_payout_prefill.dart';
import 'package:nexora/screens/salaryAdvance/utils/salary_advance_utils.dart';
import 'package:nexora/screens/salaryAppraisal/utils/salary_increment_utils.dart';

PageLink page(String? link) => AppLinks.resolve(link) as PageLink;

void main() {
  group('a record', () {
    test('a whole web address is read by its path alone', () {
      expect(
        page(
          'https://hrm.example.com/leave-management/employee-leave-management/12?company=3',
        ),
        const PageLink(AppRoutes.employeeLeaveManagementDetails, arguments: 12),
      );
    });

    test('a bare path or a path with a leading slash is the same link', () {
      const expected = PageLink(AppRoutes.myLeaveRequestDetails, arguments: 7);
      expect(page('leave-management/my-leave-requests/7'), expected);
      expect(page('/leave-management/my-leave-requests/7'), expected);
      expect(
        page('http://localhost:3000/leave-management/my-leave-requests/7'),
        expected,
      );
    });

    test('the company travels as `company` or `company_id`', () {
      final loan = page('loan/loan-management/5?company_id=2').arguments;
      expect(loan, isA<LoanDetailsArgs>());
      expect((loan as LoanDetailsArgs).loanId, 5);
      expect(loan.companyId, 2);

      final advance =
          page('salary/salary-advance-management/4?company=9').arguments
              as SalaryAdvanceDetailsArgs;
      expect(advance.advanceId, 4);
      expect(advance.companyId, 9);
    });

    test('every kind of link the server builds has its page', () {
      final cases = <String, String>{
        'attendance/employee-regularization/3?company=1':
            AppRoutes.attendanceEmployeeRegularizationDetails,
        'attendance/my-regularization-request/3?company=1':
            AppRoutes.attendanceMyRegularizationRequestDetails,
        'leave-management/employee-encashment/8?company=1':
            AppRoutes.employeeEncashmentDetails,
        'leave-management/my-encashment-requests/8':
            AppRoutes.myEncashmentRequestDetails,
        'investment/employee-investment-management/2?company=1':
            AppRoutes.employeeInvestmentDetails,
        'investment/my-investment-requests/2?company=1':
            AppRoutes.myInvestmentRequestDetails,
        'offboarding/employee-resignation-management/6?company=1':
            AppRoutes.employeeResignationDetails,
        'offboarding/my-resignation-requests/6?company=1':
            AppRoutes.myResignationRequestDetails,
        'offboarding/employee-termination-management/6?company=1':
            AppRoutes.employeeTerminationDetails,
        'payroll/payroll-run-management/11?company=1':
            AppRoutes.payrollRunDetails,
        'salary/employee-early-payouts/5?company=1':
            AppRoutes.employeeEarlyPayoutDetails,
        'salary/my-early-payouts/5?company=1': AppRoutes.myEarlyPayoutDetails,
        'salary/my-advances/5': AppRoutes.myAdvanceDetails,
        'salary/emergency-advance-payouts/5?company_id=1':
            AppRoutes.emergencyAdvancePayoutDetails,
        'mess-fooding/mess-fooding-management/9?company=1':
            AppRoutes.messFoodingManagementDetails,
        'employees/employee-loan-request/4?company_id=1':
            AppRoutes.loanManagementDetails,
        'loan/my-loans/4': AppRoutes.myLoanDetails,
        'loan/my-loans/settlements/4?company=1':
            AppRoutes.myLoanSettlementDetails,
        'loan/loan-repayments/settlements/4?company=1':
            AppRoutes.loanSettlementDetails,
      };
      for (final entry in cases.entries) {
        final link = page(entry.key);
        expect(link.route, entry.value, reason: entry.key);
        expect(link.detail, isTrue, reason: entry.key);
      }
    });

    test('a salary increment is the employee\'s own or the approver\'s', () {
      final own = page(
        'salary-appraisal/employee-salary-increment-request/4?company=1',
      );
      expect(own.route, AppRoutes.mySalaryIncrementDetails);
      expect((own.arguments as SalaryIncrementDetailsArgs).requestId, 4);

      final approver = page(
        'salary-appraisal/employee-salary-increment-management/4?company=1',
      );
      expect(approver.route, AppRoutes.salaryIncrementManagementDetails);
    });

    test('an appraisal waiting for approval opens its details page', () {
      final link = page('salary-appraisal/hr-salary-appraisal/9?company=1');
      expect(link.route, AppRoutes.hrSalaryAppraisalDetails);
      expect(link.arguments, 9);
    });

    test('an ERP record is keyed by its UUID', () {
      expect(
        page('requisition-management/requisition-details/ab-1').arguments,
        'ab-1',
      );
    });
  });

  group('a list', () {
    test('a link naming only a page opens that page as a destination', () {
      final link = page(
        'salary/emergency-advance-payouts?company_id=1&status=UNRESOLVED',
      );
      expect(link.route, AppRoutes.emergencyAdvancePayouts);
      expect(link.detail, isFalse);

      expect(
        page('attendance/record-attendance?date=01-12-2026'),
        const PageLink(AppRoutes.attendanceRecords, detail: false),
      );
      expect(page('salary/bonus-records').route, AppRoutes.bonusRecords);
      expect(
        page('mess-fooding/mess-fooding-management?company=1').route,
        AppRoutes.messFoodingManagement,
      );
    });

    test('a pay run to ask an early payout from carries its prefill', () {
      final link = page('salary/my-early-payouts?early_payout_run=3');
      expect(link.route, AppRoutes.myEarlyPayouts);
      expect(link.detail, isFalse);
      expect((link.arguments as EarlyPayoutPrefill).payrollRunId, 3);
    });
  });

  group('what is never followed', () {
    test('nothing, or a link with no page', () {
      expect(AppLinks.resolve(null), isNull);
      expect(AppLinks.resolve(''), isNull);
      expect(AppLinks.resolve('   '), isNull);
      // The server's own home address, as an empty link is made into.
      expect(AppLinks.resolve('https://hrm.example.com/'), isNull);
    });

    test('a page the app does not have is not guessed at', () {
      expect(
        AppLinks.resolve('sales-management/sales-order/5'),
        isNull,
      );
      expect(AppLinks.resolve('payroll/payroll-approval?id=3'), isNull);
      expect(
        AppLinks.resolve('leave-management/employee-leave-management/x'),
        isNull,
      );
    });

    test('anything but a web link', () {
      for (final link in [
        'javascript:alert(1)',
        'intent://leave-management/my-leave-requests/7#Intent;scheme=x;end',
        'file:///leave-management/my-leave-requests/7',
        'tel:+8801700000000',
      ]) {
        expect(AppLinks.resolve(link), isNull, reason: link);
      }
    });

    test('a link too long to be the server\'s', () {
      final long = 'leave-management/my-leave-requests/7?x=${'a' * 3000}';
      expect(AppLinks.resolve(long), isNull);
    });
  });

  group('a prepared download', () {
    const link =
        'https://hrm-api.example.com/api/service_attendance/attendance-records/download-temp/?token=abc';

    test('is followed from the app\'s own server only', () {
      expect(
        AppLinks.resolve(link, apiHost: 'hrm-api.example.com'),
        isA<DownloadLink>(),
      );
      expect(AppLinks.resolve(link, apiHost: 'other.example.com'), isNull);
      expect(AppLinks.resolve(link), isNull);
    });
  });
}
