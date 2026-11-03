import 'package:flutter/foundation.dart';

import '../../models/businessCompany/company_department_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/businessCompanyRepositories/company_department_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../leaveManagementProviders/paged_option_list.dart';

/// The company-scoped, paged and server-searched lists a department screen
/// picks from: locations, parent departments, department types, employees and
/// designations.
///
/// Not a notifier itself — its owner passes its own `notifyListeners`, so the
/// list provider (which needs locations and types for its filters) and the
/// sheets (which need others) share one implementation. A company's lists are
/// fetched **together in one `utils` call** ([load]); a search or "Load More"
/// then asks for that one list only.
class CompanyDepartmentOptions {
  final CompanyDepartmentRepository _repository;
  final VoidCallback _notify;

  CompanyDepartmentOptions({
    required CompanyDepartmentRepository repository,
    required VoidCallback notify,
  }) : _repository = repository,
       _notify = notify;

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  final PagedOptionList<DepartmentLocationOption> locations =
      PagedOptionList<DepartmentLocationOption>();
  final PagedOptionList<DepartmentParentOption> parentDepartments =
      PagedOptionList<DepartmentParentOption>();
  final PagedOptionList<DepartmentTypeChoice> departmentTypes =
      PagedOptionList<DepartmentTypeChoice>();
  final PagedOptionList<DepartmentEmployeeOption> employees =
      PagedOptionList<DepartmentEmployeeOption>();
  final PagedOptionList<DepartmentDesignationOption> designations =
      PagedOptionList<DepartmentDesignationOption>();

  int? _companyId;
  int _loadToken = 0;
  DataUiStatus _status = DataUiStatus.initial;
  String? _error;

  int? get companyId => _companyId;

  /// `loading` while a company's first pages are on their way.
  DataUiStatus get status => _status;
  String? get error => _error;

  /// Forgets everything (another company, or leaving the screen).
  void reset() {
    _loadToken++;
    _companyId = null;
    _status = DataUiStatus.initial;
    _error = null;
    locations.reset();
    parentDepartments.reset();
    departmentTypes.reset();
    employees.reset();
    designations.reset();
  }

  /// Loads the first page of [lists] for [companyId] in one request; a list not
  /// asked for is emptied. With no company there is nothing to load. A failure
  /// keeps [error] for the host to show and leaves the lists empty.
  Future<void> load(int? companyId, Set<DepartmentOptionList> lists) async {
    reset();
    if (companyId == null || lists.isEmpty) {
      _notify();
      return;
    }

    _companyId = companyId;
    final token = _loadToken;
    _status = DataUiStatus.loading;
    _notify();

    try {
      final response = await _repository.fetchOptions(
        companyId: companyId,
        lists: lists,
      );
      if (token != _loadToken) return;
      locations.setPage(response.locations);
      parentDepartments.setPage(response.parentDepartments);
      departmentTypes.setPage(response.departmentTypes);
      employees.setPage(response.employees);
      designations.setPage(response.designations);
      _status = DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (token != _loadToken) return;
      _status = DataUiStatus.error;
      _error = e.message ?? 'Failed to load the options';
    } catch (_) {
      if (token != _loadToken) return;
      _status = DataUiStatus.error;
      _error = _networkError;
    }
    _notify();
  }

  /// One list's fetcher: asks for that list alone, forwarding only its own
  /// page param. Null on failure, which [PagedOptionList] treats as "leave what
  /// is shown alone".
  PagedOptionFetcher<T> _fetcher<T>(
    DepartmentOptionList list,
    UtilsPaginatedList<T>? Function(CompanyDepartmentOptionsResponse) pick,
  ) {
    return (search, pageParams) async {
      final companyId = _companyId;
      if (companyId == null) return null;
      try {
        final response = await _repository.fetchOptions(
          companyId: companyId,
          lists: {list},
          search: {if (search != null) list: search},
          pageParams: pageParams,
        );
        return pick(response);
      } catch (_) {
        return null;
      }
    };
  }

  late final PagedOptionFetcher<DepartmentLocationOption> _locationFetcher =
      _fetcher(DepartmentOptionList.locations, (r) => r.locations);
  late final PagedOptionFetcher<DepartmentParentOption> _parentFetcher =
      _fetcher(
        DepartmentOptionList.parentDepartments,
        (r) => r.parentDepartments,
      );
  late final PagedOptionFetcher<DepartmentTypeChoice> _typeFetcher = _fetcher(
    DepartmentOptionList.departmentTypes,
    (r) => r.departmentTypes,
  );
  late final PagedOptionFetcher<DepartmentEmployeeOption> _employeeFetcher =
      _fetcher(DepartmentOptionList.employees, (r) => r.employees);
  late final PagedOptionFetcher<DepartmentDesignationOption>
  _designationFetcher = _fetcher(
    DepartmentOptionList.designations,
    (r) => r.designations,
  );

  Future<void> searchLocations(String query) =>
      locations.search(query, _locationFetcher, _notify);
  Future<void> loadMoreLocations() =>
      locations.loadMore(_locationFetcher, _notify);

  Future<void> searchParentDepartments(String query) =>
      parentDepartments.search(query, _parentFetcher, _notify);
  Future<void> loadMoreParentDepartments() =>
      parentDepartments.loadMore(_parentFetcher, _notify);

  Future<void> searchDepartmentTypes(String query) =>
      departmentTypes.search(query, _typeFetcher, _notify);
  Future<void> loadMoreDepartmentTypes() =>
      departmentTypes.loadMore(_typeFetcher, _notify);

  Future<void> searchEmployees(String query) =>
      employees.search(query, _employeeFetcher, _notify);
  Future<void> loadMoreEmployees() =>
      employees.loadMore(_employeeFetcher, _notify);

  Future<void> searchDesignations(String query) =>
      designations.search(query, _designationFetcher, _notify);
  Future<void> loadMoreDesignations() =>
      designations.loadMore(_designationFetcher, _notify);
}
