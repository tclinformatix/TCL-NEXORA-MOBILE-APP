import 'package:flutter/foundation.dart';

import '../../models/businessCompany/company_designation_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/businessCompanyRepositories/company_designation_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../leaveManagementProviders/paged_option_list.dart';

/// The company-scoped, paged and server-searched lists a designation screen
/// picks from: departments (the list's filter), employees (the assign picker)
/// and the designations themselves (the picker for which designation the
/// employees go into).
///
/// Not a notifier itself — its owner passes its own `notifyListeners`, so the
/// list provider (which needs departments for its filter) and the sheets (which
/// need the others) share one implementation. The `utils` lists are fetched
/// **together in one call** ([load]); a search or "Load More" then asks for that
/// one list only. The designations have no `utils` flag, so they page
/// `fetch-all/` alongside it.
class CompanyDesignationOptions {
  final CompanyDesignationRepository _repository;
  final VoidCallback _notify;

  CompanyDesignationOptions({
    required CompanyDesignationRepository repository,
    required VoidCallback notify,
  }) : _repository = repository,
       _notify = notify;

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  /// The size of one page of options, as `utils` pages them.
  static const int pageSize = 20;

  final PagedOptionList<DesignationDepartmentOption> departments =
      PagedOptionList<DesignationDepartmentOption>();
  final PagedOptionList<DesignationEmployeeOption> employees =
      PagedOptionList<DesignationEmployeeOption>();
  final PagedOptionList<CompanyDesignationListItem> designations =
      PagedOptionList<CompanyDesignationListItem>();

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
    departments.reset();
    employees.reset();
    designations.reset();
  }

  /// Loads the first page of [lists] for [companyId] in one request, and of the
  /// designations when [withDesignations]; a list not asked for is emptied.
  /// With no company there is nothing to load. A failure keeps [error] for the
  /// host to show and leaves the lists empty.
  Future<void> load(
    int? companyId,
    Set<DesignationOptionList> lists, {
    bool withDesignations = false,
  }) async {
    reset();
    if (companyId == null || (lists.isEmpty && !withDesignations)) {
      _notify();
      return;
    }

    _companyId = companyId;
    final token = _loadToken;
    _status = DataUiStatus.loading;
    _notify();

    try {
      final answers = await Future.wait<Object?>([
        lists.isEmpty
            ? Future<Object?>.value(null)
            : _repository.fetchOptions(companyId: companyId, lists: lists),
        withDesignations
            ? _repository.fetchDesignations(
                companyId: companyId,
                pageSize: pageSize,
              )
            : Future<Object?>.value(null),
      ]);
      if (token != _loadToken) return;
      final options = answers[0] as CompanyDesignationOptionsResponse?;
      final designationPage =
          answers[1] as CompanyDesignationListResponseModel?;
      departments.setPage(options?.departments);
      employees.setPage(options?.employees);
      designations.setPage(
        designationPage == null ? null : _asPage(designationPage),
      );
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

  /// A page of `fetch-all/` as a page of options. Its `next` only has to carry
  /// the page number, which [_designationFetcher] reads back from
  /// `nextPageQueryParams`.
  UtilsPaginatedList<CompanyDesignationListItem> _asPage(
    CompanyDesignationListResponseModel response,
  ) {
    return UtilsPaginatedList<CompanyDesignationListItem>(
      count: response.count,
      next: response.currentPage < response.totalPages
          ? '?page=${response.currentPage + 1}'
          : null,
      results: response.results,
    );
  }

  /// One `utils` list's fetcher: asks for that list alone, forwarding only its
  /// own page param. Null on failure, which [PagedOptionList] treats as "leave
  /// what is shown alone".
  PagedOptionFetcher<T> _fetcher<T>(
    DesignationOptionList list,
    UtilsPaginatedList<T>? Function(CompanyDesignationOptionsResponse) pick,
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

  late final PagedOptionFetcher<DesignationDepartmentOption>
  _departmentFetcher = _fetcher(
    DesignationOptionList.departments,
    (r) => r.departments,
  );
  late final PagedOptionFetcher<DesignationEmployeeOption> _employeeFetcher =
      _fetcher(DesignationOptionList.employees, (r) => r.employees);

  /// The designations' fetcher: pages `fetch-all/`, reading the page back from
  /// the `?page=` that [_asPage] put in `next`. Null on failure.
  Future<UtilsPaginatedList<CompanyDesignationListItem>?> _fetchDesignations(
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    final companyId = _companyId;
    if (companyId == null) return null;
    try {
      final response = await _repository.fetchDesignations(
        companyId: companyId,
        search: search,
        page: int.tryParse('${pageParams?['page'] ?? ''}') ?? 1,
        pageSize: pageSize,
      );
      return _asPage(response);
    } catch (_) {
      return null;
    }
  }

  Future<void> searchDepartments(String query) =>
      departments.search(query, _departmentFetcher, _notify);
  Future<void> loadMoreDepartments() =>
      departments.loadMore(_departmentFetcher, _notify);

  Future<void> searchEmployees(String query) =>
      employees.search(query, _employeeFetcher, _notify);
  Future<void> loadMoreEmployees() =>
      employees.loadMore(_employeeFetcher, _notify);

  Future<void> searchDesignations(String query) =>
      designations.search(query, _fetchDesignations, _notify);
  Future<void> loadMoreDesignations() =>
      designations.loadMore(_fetchDesignations, _notify);
}
