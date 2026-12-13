
import 'dart:developer';


import '../../models/company_department_model.dart';
import '../../models/company_location_model.dart';
import '../../models/company_model.dart';
import '../../models/designation_model.dart';
import '../../repositories/businessCompanyRepositories/business_company_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

class BusinessCompanyProvider extends SafeChangeNotifier {
  final BusinessCompanyRepository _repository;

  DataUiStatus _status = DataUiStatus.initial;
  String? _errorMessage;

  List<CompanyModel> _companies = const [];
  List<CompanyLocationModel> _locations = const [];
  List<CompanyDepartmentModel> _departments = const [];
  List<DesignationModel> _designations = const [];

  BusinessCompanyProvider({required BusinessCompanyRepository repository}) : _repository = repository;

  DataUiStatus get status => _status;
  String? get errorMessage => _errorMessage;

  List<CompanyModel> get companies => _companies;
  List<CompanyLocationModel> get locations => _locations;
  List<CompanyDepartmentModel> get departments => _departments;
  List<DesignationModel> get designations => _designations;

  Future<void> fetchAllFilterData({bool force = false}) async {
    if (!force && (_status == DataUiStatus.loading || _status == DataUiStatus.loaded)) {
      log('DEBUG: Business Company Filter data already loaded');
      return;
    }

    _status = DataUiStatus.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      final results = await Future.wait([
        _repository.fetchAllCompanies(),
        _repository.fetchAllLocations(),
        _repository.fetchAllDepartments(),
        _repository.fetchAllDesignations(),
      ]);

      _companies = (results[0] as List<CompanyModel>);
      _locations = (results[1] as List<CompanyLocationModel>);
      _departments = (results[2] as List<CompanyDepartmentModel>);
      _designations = (results[3] as List<DesignationModel>);

      _status = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _status = DataUiStatus.error;
      _errorMessage = e.message ?? 'Failed to load filter data';
      notifyListeners();
    } catch (e) {
      _status = DataUiStatus.error;
      _errorMessage = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }
}
