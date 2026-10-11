import '../../models/salaryAdvance/employee_early_payout_models.dart';

/// What the shared early-payout create form needs from a provider that lets the
/// user pick an employee: the employees of one payroll run, with server-side
/// search and "Load More". Only the employee-facing feature implements it, so
/// the form shows an Employee field exactly when it is handed one.
abstract interface class EarlyPayoutEmployeeSource {
  List<EarlyPayoutEmployeeOptionModel> get formEmployees;
  bool get formEmployeesLoading;
  bool get formEmployeesHasMore;
  bool get formEmployeesLoadingMore;

  Future<void> loadFormEmployees({
    required int companyId,
    required int payrollRunId,
  });

  Future<void> searchFormEmployees({
    required int companyId,
    required int payrollRunId,
    required String query,
  });

  Future<void> loadMoreFormEmployees({
    required int companyId,
    required int payrollRunId,
  });

  void clearFormEmployees();
}
