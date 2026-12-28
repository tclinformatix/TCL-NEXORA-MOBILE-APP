import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/loan/loan_calculator_models.dart';
import 'package:nexora/models/loan/loan_repayment_models.dart';
import 'package:nexora/repositories/loanRepositories/loan_calculator_repository.dart';
import 'package:nexora/repositories/loanRepositories/loan_management_repository.dart';
import 'package:nexora/repositories/loanRepositories/loan_repayment_repository.dart';
import 'package:nexora/repositories/loanRepositories/loan_settlement_repository.dart';
import 'package:nexora/repositories/loanRepositories/loan_type_repository.dart';
import 'package:nexora/repositories/loanRepositories/my_loan_repository.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/services/download_manager.dart';
import 'package:nexora/utils/api_endpoints.dart';

import '../../helpers/app_harness.dart';
import '../../helpers/repository_harness.dart';

DownloadManager _downloads(ApiService api) =>
    DownloadManager(dio: api.dio, notifications: QuietNotificationService());

/// A lookup that is only a convenience: a failure gives null, never an error.
final _quietNull = completion(isNull);

void main() {
  group('LoanRepaymentRepository', () {
    testRepository<LoanRepaymentRepository>(
      (api) => LoanRepaymentRepository(apiService: api),
      [
        ApiCase(
          'fetchPage',
          (r) => r.fetchPage(page: 2, pageSize: 30, search: 'ra'),
          method: 'GET',
          path: ApiEndpoints.loanRepaymentsBrowse,
          query: {'page': '2', 'page_size': '30', 'search': 'ra'},
          backend: BackendSource.hrm,
          ok: const {
            'count': 31,
            'total_pages': 2,
            'results': [
              {'id': 4, 'loan_id': 9, 'settlement_id': 5},
            ],
          },
          expect: (result) {
            final page =
                result
                    as ({List<LoanRepayment> items, int count, int totalPages});
            expect((page.count, page.totalPages), (31, 2));
            expect(page.items.single.loanId, 9);
            expect(page.items.single.settlementId, 5);
          },
        ),
        ApiCase(
          'fetchTotal',
          (r) => r.fetchTotal(search: 'ra'),
          method: 'GET',
          path: ApiEndpoints.loanRepaymentsSummary,
          query: {'search': 'ra'},
          ok: const {
            'repayments': {'count': 2, 'amount': '6500.50'},
          },
          expect: (result) => expect(result, 6500.5),
        ),
      ],
    );
  });

  group('LoanSettlementRepository', () {
    testRepository<LoanSettlementRepository>(
      (api) => LoanSettlementRepository(
        apiService: api,
        downloadManager: _downloads(api),
      ),
      [
        ApiCase(
          'fetchMine',
          (r) => r.fetchMine(9),
          method: 'GET',
          path: ApiEndpoints.myLoanSettlementsFetchAll,
          query: {'loan_id': '9'},
          backend: BackendSource.hrm,
          ok: emptyPage,
        ),
        ApiCase(
          'fetchQuote',
          (r) => r.fetchQuote(
            loanId: 9,
            date: '2026-12-27',
            settlementType: 'FULL',
          ),
          method: 'GET',
          path: ApiEndpoints.myLoanSettlementQuote,
          query: {
            'loan_id': '9',
            'date': '2026-12-27',
            'settlement_type': 'FULL',
          },
        ),
        ApiCase(
          "fetchDetails of one's own",
          (r) => r.fetchDetails(5, own: true),
          method: 'GET',
          path: ApiEndpoints.myLoanSettlementDetails('5'),
        ),
        ApiCase(
          'fetchDetails for an approver',
          (r) => r.fetchDetails(5, own: false),
          method: 'GET',
          path: ApiEndpoints.loanSettlementDetails('5'),
        ),
        ApiCase(
          'create',
          (r) => r.create({'loan': 9}),
          method: 'POST',
          path: ApiEndpoints.myLoanSettlementCreate,
          body: {'loan': 9},
          okStatus: 201,
        ),
        ApiCase(
          'update',
          (r) => r.update(5, {'amount': '100'}),
          method: 'PATCH',
          path: ApiEndpoints.myLoanSettlementUpdate('5'),
          body: {'amount': '100'},
        ),
        ApiCase(
          'submit',
          (r) => r.submit(5),
          method: 'POST',
          path: ApiEndpoints.myLoanSettlementSubmit('5'),
        ),
        ApiCase(
          'cancel',
          (r) => r.cancel(5),
          method: 'POST',
          path: ApiEndpoints.myLoanSettlementCancel('5'),
        ),
        ApiCase(
          'delete',
          (r) => r.delete(5),
          method: 'DELETE',
          path: ApiEndpoints.myLoanSettlementDelete('5'),
        ),
        ApiCase(
          'addAttachments',
          (r) => r.addAttachments(5, [tempUpload('slip.pdf')]),
          method: 'POST',
          path: ApiEndpoints.myLoanSettlementAttachments('5'),
        ),
        ApiCase(
          'deleteAttachment',
          (r) => r.deleteAttachment(5, 3),
          method: 'DELETE',
          path: ApiEndpoints.myLoanSettlementAttachment('5', '3'),
        ),
      ],
    );
  });

  group('LoanCalculatorRepository', () {
    testRepository<LoanCalculatorRepository>(
      (api) => LoanCalculatorRepository(
        apiService: api,
        downloadManager: _downloads(api),
      ),
      [
        ApiCase(
          'fetchUtils',
          (r) =>
              r.fetchUtils(companyId: 3, employee: true, employeeSearch: 'ra'),
          method: 'GET',
          path: ApiEndpoints.loanCalculatorUtils,
          query: {
            'company_id': '3',
            'employee': 'true',
            'employee_search': 'ra',
          },
        ),
        ApiCase(
          'calculateInstallment',
          (r) => r.calculateInstallment(
            loanAmount: '100000',
            interestRate: '9',
            totalInstallments: 12,
            method: LoanCalculationMethod.simple,
          ),
          method: 'POST',
          path: ApiEndpoints.loanCalculatorInstallment,
          body: {
            'loan_amount': '100000',
            'interest_rate': '9',
            'total_installments': 12,
            'calculation_method': LoanCalculationMethod.simple.apiValue,
          },
        ),
        ApiCase(
          'generateSchedule',
          (r) => r.generateSchedule(
            loanAmount: '100000',
            interestRate: '9',
            totalInstallments: 12,
            startDate: '2027-01-01',
            method: LoanCalculationMethod.compound,
          ),
          method: 'POST',
          path: ApiEndpoints.loanCalculatorSchedule,
          body: {
            'start_date': '2027-01-01',
            'calculation_method': LoanCalculationMethod.compound.apiValue,
          },
        ),
        ApiCase(
          'checkEligibility',
          (r) => r.checkEligibility(
            employeeId: 'E1',
            loanTypeId: 2,
            requestedAmount: '5000',
            totalInstallments: 6,
          ),
          method: 'POST',
          path: ApiEndpoints.loanCalculatorEligibility,
          body: {
            'employee_id': 'E1',
            'loan_type_id': 2,
            'requested_amount': '5000',
            'total_installments': 6,
          },
        ),
        ApiCase(
          'calculateEarlySettlement',
          (r) => r.calculateEarlySettlement(
            loanId: 7,
            settlementDate: '2027-03-01',
            penaltyRate: '2',
          ),
          method: 'POST',
          path: ApiEndpoints.loanCalculatorEarlySettlement('7'),
          body: {'settlement_date': '2027-03-01', 'penalty_rate': '2'},
        ),
      ],
    );
  });

  group('LoanManagementRepository', () {
    testRepository<LoanManagementRepository>(
      (api) => LoanManagementRepository(
        apiService: api,
        downloadManager: _downloads(api),
      ),
      [
        ApiCase(
          'fetchUtils',
          (r) => r.fetchUtils(companyId: 3, payPeriod: true),
          method: 'GET',
          path: ApiEndpoints.loanManagementUtils,
          query: {'company_id': '3', 'pay_period': 'true'},
        ),
        ApiCase(
          'fetchLoans',
          (r) => r.fetchLoans(
            companyId: 3,
            employeeId: 'E1',
            status: 'APPROVED',
            loanTypeId: 2,
          ),
          method: 'GET',
          path: ApiEndpoints.loanManagementFetch,
          query: {
            'company_id': '3',
            'employee_id': 'E1',
            'status': 'APPROVED',
            'loan_type_id': '2',
          },
          ok: emptyPage,
        ),
        ApiCase(
          'fetchSuggestedStart',
          (r) => r.fetchSuggestedStart(loanTypeId: 2, employeeId: 'E1'),
          method: 'GET',
          path: ApiEndpoints.loanManagementSuggestiveRecovery,
          query: {'loan_type': '2', 'employee_id': 'E1'},
          refused: _quietNull,
        ),
        ApiCase(
          'createLoan',
          (r) => r.createLoan({'employee': 'E1'}),
          method: 'POST',
          path: ApiEndpoints.loanManagementCreate,
          body: {'employee': 'E1'},
        ),
        ApiCase(
          'updateLoan',
          (r) => r.updateLoan(7, {'amount': '5000'}),
          method: 'PATCH',
          path: ApiEndpoints.loanManagementUpdate('7'),
          body: {'amount': '5000'},
        ),
        ApiCase(
          'submitLoan',
          (r) => r.submitLoan(7),
          method: 'POST',
          path: ApiEndpoints.loanManagementSubmit('7'),
        ),
        ApiCase(
          'deleteLoan',
          (r) => r.deleteLoan(7),
          method: 'DELETE',
          path: ApiEndpoints.loanManagementDelete('7'),
          okStatus: 204,
          ok: '',
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById(7),
          method: 'GET',
          path: ApiEndpoints.loanManagementHistoryById('7'),
          ok: historyOk,
        ),
        ApiCase(
          'fetchDetails',
          (r) => r.fetchDetails(7),
          method: 'GET',
          path: ApiEndpoints.loanManagementDetails('7'),
        ),
        ApiCase(
          'fetchEmployeeStatistics',
          (r) => r.fetchEmployeeStatistics(7),
          method: 'GET',
          path: ApiEndpoints.loanManagementEmployeeStatistics,
          query: {'loan_id': '7'},
        ),
        ApiCase(
          'fetchInstallmentSchedule',
          (r) => r.fetchInstallmentSchedule(7),
          method: 'GET',
          path: ApiEndpoints.loanManagementInstallmentSchedule('7'),
        ),
        ApiCase(
          'fetchDisbursements',
          (r) => r.fetchDisbursements(7),
          method: 'GET',
          path: ApiEndpoints.loanManagementDisbursements('7'),
        ),
        ApiCase(
          'disburseLoan',
          (r) => r.disburseLoan(7, {'method': 'BANK'}),
          method: 'POST',
          path: ApiEndpoints.loanManagementDisburse('7'),
          body: {'method': 'BANK'},
        ),
        ApiCase(
          'disburseBatch',
          (r) => r.disburseBatch({
            'loan_ids': [7, 8],
          }),
          method: 'POST',
          path: ApiEndpoints.loanManagementDisburseBatch,
          body: {
            'loan_ids': [7, 8],
          },
        ),
        ApiCase(
          'voidDisbursement',
          (r) => r.voidDisbursement(
            11,
            reason: 'wrong account',
            voidSiblings: true,
          ),
          method: 'POST',
          path: ApiEndpoints.loanManagementVoidDisbursement('11'),
          body: {'reason': 'wrong account', 'void_siblings': true},
        ),
        ApiCase(
          'fetchErpBankAccounts',
          (r) => r.fetchErpBankAccounts(companyId: 3),
          method: 'GET',
          path: ApiEndpoints.loanManagementErpBankAccounts,
          query: {'company_id': '3'},
        ),
        ApiCase(
          'fetchErpCashAccounts',
          (r) => r.fetchErpCashAccounts(companyId: 3),
          method: 'GET',
          path: ApiEndpoints.loanManagementErpCashAccounts,
          query: {'company_id': '3'},
        ),
        ApiCase(
          'fetchErpChequeBooks',
          (r) => r.fetchErpChequeBooks(companyId: 3, bankAccountId: 'B1'),
          method: 'GET',
          path: ApiEndpoints.loanManagementErpChequeBooks,
          query: {'company_id': '3', 'bank_account_id': 'B1'},
        ),
        ApiCase(
          'fetchErpChequeLeaves',
          (r) => r.fetchErpChequeLeaves(companyId: 3, chequeBookId: 'CB1'),
          method: 'GET',
          path: ApiEndpoints.loanManagementErpChequeLeaves,
          query: {'company_id': '3', 'cheque_book_id': 'CB1'},
        ),
        ApiCase(
          'fetchOverview',
          (r) => r.fetchOverview(companyId: 3),
          method: 'GET',
          path: ApiEndpoints.loanManagementOverview,
          query: {'company_id': '3'},
        ),
        ApiCase(
          'fetchPayPeriodStatistics',
          (r) => r.fetchPayPeriodStatistics(companyId: 3, payPeriodId: 5),
          method: 'GET',
          path: ApiEndpoints.loanManagementCompanyStatistics,
          query: {'company_id': '3', 'pay_period_id': '5'},
        ),
        ApiCase(
          'fetchApplicationTemplates',
          (r) => r.fetchApplicationTemplates(7),
          method: 'GET',
          path: ApiEndpoints.loanManagementApplicationTemplates('7'),
          refused: _quietNull,
        ),
      ],
    );
  });

  group('LoanTypeRepository', () {
    testRepository<LoanTypeRepository>(
      (api) => LoanTypeRepository(apiService: api),
      [
        ApiCase(
          'fetchUtils',
          (r) => r.fetchUtils(),
          method: 'GET',
          path: ApiEndpoints.loanTypeUtils,
          query: {'static': 'true'},
        ),
        ApiCase(
          'fetchLoanTypes',
          (r) => r.fetchLoanTypes(
            companyId: 3,
            limitType: 'FIXED',
            allowMultiple: true,
            isActive: true,
          ),
          method: 'GET',
          path: ApiEndpoints.loanTypeFetch,
          query: {
            'company_id': '3',
            'max_loan_calculation_type': 'FIXED',
            'allow_multiple': 'true',
            'is_active': 'true',
          },
          ok: emptyPage,
        ),
        ApiCase(
          'fetchDetails',
          (r) => r.fetchDetails(2),
          method: 'GET',
          path: ApiEndpoints.loanTypeDetails('2'),
        ),
        ApiCase(
          'createLoanType',
          (r) => r.createLoanType({'name': 'House'}),
          method: 'POST',
          path: ApiEndpoints.loanTypeCreate,
          body: {'name': 'House'},
        ),
        ApiCase(
          'updateLoanType',
          (r) => r.updateLoanType(2, {'name': 'House'}),
          method: 'PATCH',
          path: ApiEndpoints.loanTypeUpdate('2'),
        ),
        ApiCase(
          'deleteLoanType',
          (r) => r.deleteLoanType(2),
          method: 'DELETE',
          path: ApiEndpoints.loanTypeDelete('2'),
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById(2),
          method: 'GET',
          path: ApiEndpoints.loanTypeHistoryById('2'),
          ok: historyOk,
        ),
      ],
    );
  });

  group('MyLoanRepository', () {
    testRepository<MyLoanRepository>(
      (api) =>
          MyLoanRepository(apiService: api, downloadManager: _downloads(api)),
      [
        ApiCase(
          'fetchPortfolio',
          (r) => r.fetchPortfolio(),
          method: 'GET',
          path: ApiEndpoints.myLoanPortfolio,
        ),
        ApiCase(
          'fetchLoanTypes',
          (r) => r.fetchLoanTypes(companyId: 3, search: 'house'),
          method: 'GET',
          path: ApiEndpoints.myLoanUtils,
          query: {
            'company_id': '3',
            'loan_type': 'true',
            'loan_type_search': 'house',
          },
        ),
        ApiCase(
          'fetchSuggestedStart',
          (r) => r.fetchSuggestedStart(2),
          method: 'GET',
          path: ApiEndpoints.myLoanSuggestiveRecovery,
          query: {'loan_type': '2'},
          refused: _quietNull,
        ),
        ApiCase(
          'fetchDetails',
          (r) => r.fetchDetails(7),
          method: 'GET',
          path: ApiEndpoints.myLoanDetails('7'),
        ),
        ApiCase(
          'fetchInstallmentSchedule',
          (r) => r.fetchInstallmentSchedule(7),
          method: 'GET',
          path: ApiEndpoints.myLoanInstallmentSchedule('7'),
        ),
        ApiCase(
          'createLoan',
          (r) => r.createLoan({'loan_type': 2}),
          method: 'POST',
          path: ApiEndpoints.myLoanCreate,
          body: {'loan_type': 2},
        ),
        ApiCase(
          'updateLoan',
          (r) => r.updateLoan(7, {'amount': '1'}),
          method: 'PATCH',
          path: ApiEndpoints.myLoanUpdate('7'),
        ),
        ApiCase(
          'submitLoan',
          (r) => r.submitLoan(7),
          method: 'POST',
          path: ApiEndpoints.myLoanSubmit('7'),
        ),
        ApiCase(
          'deleteLoan',
          (r) => r.deleteLoan(7),
          method: 'DELETE',
          path: ApiEndpoints.myLoanDelete('7'),
          okStatus: 204,
          ok: '',
        ),
        ApiCase(
          'fetchApplicationTemplates',
          (r) => r.fetchApplicationTemplates(7),
          method: 'GET',
          path: ApiEndpoints.myLoanApplicationTemplates('7'),
          refused: _quietNull,
        ),
      ],
    );
  });
}
