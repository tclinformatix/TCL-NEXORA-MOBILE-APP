import 'package:flutter/material.dart';

import '../../models/employee_model.dart';
import '../../repositories/employeeRepositories/employee_list_repository.dart';
import '../../utils/api_exception.dart';

enum EmployeeListStatus { initial, loading, loaded, error }

class EmployeeProvider extends ChangeNotifier {
  final EmployeeListRepository _employeeRepository;

  List<String> get employeeStatuses => [
    "Active",
    "Inactive",
    "Terminated",
    "Resigned"
  ];

  EmployeeListStatus _status = EmployeeListStatus.initial;
  List<EmployeeModel> _employees = const [];
  String? _errorMessage;

  EmployeeProvider({required EmployeeListRepository employeeRepository})
      : _employeeRepository = employeeRepository;

  EmployeeListStatus get status => _status;

  List<EmployeeModel> get employees => _employees;

  String? get errorMessage => _errorMessage;

  Future<void> fetchAllEmployees({int? companyId, bool force = false}) async {
    if (!force && (_status == EmployeeListStatus.loading || _status == EmployeeListStatus.loaded)) {
      return;
    }

    _status = EmployeeListStatus.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      final list = await _employeeRepository.fetchAllEmployees(companyId: companyId);
      _employees = list;
      _status = EmployeeListStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _status = EmployeeListStatus.error;
      _errorMessage = e.message ?? 'Failed to fetch employees';
      notifyListeners();
    } catch (_) {
      _status = EmployeeListStatus.error;
      _errorMessage = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }
}
