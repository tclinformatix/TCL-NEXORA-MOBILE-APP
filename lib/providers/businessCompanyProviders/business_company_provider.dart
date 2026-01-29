
import 'dart:developer';

import 'package:flutter/material.dart';

import '../../models/company_department_model.dart';
import '../../models/company_location_model.dart';
import '../../models/company_model.dart';
import '../../models/designation_model.dart';
import '../../repositories/businessCompanyRepositories/business_company_repository.dart';
import '../../utils/api_exception.dart';

enum BusinessCompanyDataStatus { initial, loading, loaded, error }

class BusinessCompanyProvider extends ChangeNotifier {
  final BusinessCompanyRepository _repository;

  BusinessCompanyDataStatus _status = BusinessCompanyDataStatus.initial;
  String? _errorMessage;

  List<CompanyModel> _companies = const [];
  List<CompanyLocationModel> _locations = const [];
  List<CompanyDepartmentModel> _departments = const [];
  List<DesignationModel> _designations = const [];

  BusinessCompanyProvider({required BusinessCompanyRepository repository}) : _repository = repository;

  BusinessCompanyDataStatus get status => _status;
  String? get errorMessage => _errorMessage;

  List<CompanyModel> get companies => _companies;
  List<CompanyLocationModel> get locations => _locations;
  List<CompanyDepartmentModel> get departments => _departments;
  List<DesignationModel> get designations => _designations;

  Future<void> fetchAllFilterData({bool force = false}) async {
    if (!force && (_status == BusinessCompanyDataStatus.loading || _status == BusinessCompanyDataStatus.loaded)) {
      log('DEBUG: Business Company Filter data already loaded');
      return;
    }

    _status = BusinessCompanyDataStatus.loading;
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

      _status = BusinessCompanyDataStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _status = BusinessCompanyDataStatus.error;
      _errorMessage = e.message ?? 'Failed to load filter data';
      notifyListeners();
    } catch (e) {
      _status = BusinessCompanyDataStatus.error;
      _errorMessage = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }
}
