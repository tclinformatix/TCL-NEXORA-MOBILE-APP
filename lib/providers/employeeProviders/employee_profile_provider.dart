import 'package:material_ui/material_ui.dart';

import '../../models/employee/employee_list_models.dart';
import '../../repositories/employeeRepositories/employee_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import 'employee_provider_mixins.dart';

/// One employee's details for the profile sheet Employee List opens from a row:
/// the `{id}/detail/` answer, its status and error. Created with the sheet.
class EmployeeProfileProvider extends ChangeNotifier {
  final EmployeeRepository _repository;

  EmployeeProfileProvider({required EmployeeRepository repository})
    : _repository = repository;

  DataUiStatus _status = DataUiStatus.initial;
  String? _error;
  EmployeeDetail? _detail;
  int _serial = 0;

  DataUiStatus get status => _status;
  String? get error => _error;
  EmployeeDetail? get detail => _detail;

  Future<void> load(String employeeId) async {
    final serial = ++_serial;
    _status = DataUiStatus.loading;
    _error = null;
    notifyListeners();
    try {
      final detail = await _repository.fetchDetail(employeeId);
      if (serial != _serial) return;
      _detail = detail;
      _status = DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (serial != _serial) return;
      _status = DataUiStatus.error;
      _error = e.message ?? 'Failed to load the employee';
    } catch (_) {
      if (serial != _serial) return;
      _status = DataUiStatus.error;
      _error = employeeNetworkError;
    }
    notifyListeners();
  }
}
