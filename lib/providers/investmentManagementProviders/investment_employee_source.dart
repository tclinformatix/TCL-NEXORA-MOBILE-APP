import 'package:flutter/foundation.dart' show Listenable;

import '../../models/investmentManagement/investment_models.dart';

/// What the shared investment create form needs from a provider that lets the
/// user pick an employee: the companies (the employee lookup is scoped on one)
/// and the chosen company's employees, with server-side search and "Load More".
/// Only the HR feature implements it, so the form shows Company and Employee
/// fields exactly when it is handed one. It is a [Listenable] so the form can
/// rebuild as the lookup loads.
abstract interface class InvestmentEmployeeSource implements Listenable {
  List<InvestmentCompanyModel> get companies;

  List<InvestmentEmployeeOptionModel> get formEmployees;
  bool get formEmployeesLoading;
  bool get formEmployeesHasMore;
  bool get formEmployeesLoadingMore;

  Future<void> loadFormEmployees({required int companyId});

  Future<void> searchFormEmployees({
    required int companyId,
    required String query,
  });

  Future<void> loadMoreFormEmployees({required int companyId});

  void clearFormEmployees();
}
