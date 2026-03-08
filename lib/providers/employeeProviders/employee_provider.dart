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

  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;
  bool _hasEditPermission = false;
  bool _hasDeletePermission = false;
  bool _hasExportPermission = false;
  bool _hasExcelExportPermission = false;
  bool _hasAnalysisPermission = false;
  bool _hasCreateHrmUsePermission = false;

  EmployeeProvider({required EmployeeListRepository employeeRepository})
      : _employeeRepository = employeeRepository;

  EmployeeListStatus get status => _status;

  List<EmployeeModel> get employees => _employees;

  String? get errorMessage => _errorMessage;

  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;
  bool get hasEditPermission => _hasEditPermission;
  bool get hasDeletePermission => _hasDeletePermission;
  bool get hasExportPermission => _hasExportPermission;
  bool get hasExcelExportPermission => _hasExcelExportPermission;
  bool get hasAnalysisPermission => _hasAnalysisPermission;
  bool get hasCreateHrmUsePermission => _hasCreateHrmUsePermission;

  void setViewPermission(bool value) {
    _hasViewPermission = value;
    notifyListeners();
  }

  void setCreatePermission(bool value) {
    _hasCreatePermission = value;
    notifyListeners();
  }

  void setEditPermission(bool value) {
    _hasEditPermission = value;
    notifyListeners();
  }

  void setDeletePermission(bool value) {
    _hasDeletePermission = value;
    notifyListeners();
  }

  void setExportPermission(bool value) {
    _hasExportPermission = value;
    notifyListeners();
  }

  void setExcelExportPermission(bool value) {
    _hasExcelExportPermission = value;
    notifyListeners();
  }

  void setAnalysisPermission(bool value) {
    _hasAnalysisPermission = value;
    notifyListeners();
  }

  void setCreateHrmUsePermission(bool value) {
    _hasCreateHrmUsePermission = value;
    notifyListeners();
  }

  void setPermissions({
    bool? viewPermission,
    bool? createPermission,
    bool? editPermission,
    bool? deletePermission,
    bool? exportPermission,
    bool? excelExportPermission,
    bool? analysisPermission,
    bool? createHrmUsePermission,
  }) {
    _hasViewPermission = viewPermission ?? _hasViewPermission;
    _hasCreatePermission = createPermission ?? _hasCreatePermission;
    _hasEditPermission = editPermission ?? _hasEditPermission;
    _hasDeletePermission = deletePermission ?? _hasDeletePermission;
    _hasExportPermission = exportPermission ?? _hasExportPermission;
    _hasExcelExportPermission = excelExportPermission ?? _hasExcelExportPermission;
    _hasAnalysisPermission = analysisPermission ?? _hasAnalysisPermission;
    _hasCreateHrmUsePermission = createHrmUsePermission ?? _hasCreateHrmUsePermission;
    notifyListeners();
  }

  void clearPermissions() {
    _hasViewPermission = false;
    _hasCreatePermission = false;
    _hasEditPermission = false;
    _hasDeletePermission = false;
    _hasExportPermission = false;
    _hasExcelExportPermission = false;
    _hasAnalysisPermission = false;
    _hasCreateHrmUsePermission = false;
    notifyListeners();
  }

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
