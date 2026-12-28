
import '../../models/salary/bonus_record_models.dart' show BonusEmployeeOption;
import '../../models/salary/salary_structure_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/salaryRepositories/salary_structure_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

const String _networkError =
    'Network error. Please check your connection and try again.';

/// The option lists of the create / edit form of a salary structure, owned by
/// the form so it works the same from the list and from the details page.
///
/// A company's salary grades, allowance types and deduction types are paged,
/// server-searched lists; the first page of each loads in **one** utils call.
/// The create form can change company, which starts the lists over; the edit
/// form fixes the company and only needs the grades (components are managed on
/// the details page's own tab).
class SalaryStructureFormProvider extends SafeChangeNotifier {
  final SalaryStructureRepository _repository;
  final bool _withComponents;
  int? _companyId;

  SalaryStructureFormProvider({
    required SalaryStructureRepository repository,
    int? companyId,
    bool withComponents = true,
  }) : _repository = repository,
       _companyId = companyId,
       _withComponents = withComponents;

  DataUiStatus _status = DataUiStatus.initial;
  String? _error;
  int _loadToken = 0;

  final PagedOptionList<SalaryStructureGradeOption> _grades =
      PagedOptionList<SalaryStructureGradeOption>();
  final PagedOptionList<SalaryComponentOption> _allowanceTypes =
      PagedOptionList<SalaryComponentOption>();
  final PagedOptionList<SalaryComponentOption> _deductionTypes =
      PagedOptionList<SalaryComponentOption>();

  DataUiStatus get status => _status;

  /// Why the lists could not load; the form stays usable on what it has.
  String? get error => _error;
  int? get companyId => _companyId;

  List<SalaryStructureGradeOption> get grades => _grades.items;
  bool get gradesHasMore => _grades.hasMore;
  bool get gradesLoadingMore => _grades.isLoadingMore;

  List<SalaryComponentOption> get allowanceTypes => _allowanceTypes.items;
  bool get allowanceTypesHasMore => _allowanceTypes.hasMore;
  bool get allowanceTypesLoadingMore => _allowanceTypes.isLoadingMore;

  List<SalaryComponentOption> get deductionTypes => _deductionTypes.items;
  bool get deductionTypesHasMore => _deductionTypes.hasMore;
  bool get deductionTypesLoadingMore => _deductionTypes.isLoadingMore;

  /// Loads the first page of every list for the current company.
  Future<void> load() async {
    final companyId = _companyId;
    if (companyId == null) return;

    final token = ++_loadToken;
    _status = DataUiStatus.loading;
    _error = null;
    notifyListeners();

    try {
      final response = await _repository.fetchScopedOptions(
        companyId: companyId,
        grades: true,
        allowanceTypes: _withComponents,
        deductionTypes: _withComponents,
      );
      // A company switched in the meantime has started the lists over.
      if (token != _loadToken) return;
      _grades.setPage(response.grades);
      _allowanceTypes.setPage(response.allowanceTypes);
      _deductionTypes.setPage(response.deductionTypes);
      _status = DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (token != _loadToken) return;
      _status = DataUiStatus.error;
      _error = e.message ?? 'Failed to load the form options';
    } catch (_) {
      if (token != _loadToken) return;
      _status = DataUiStatus.error;
      _error = _networkError;
    }
    notifyListeners();
  }

  /// Create form only: the grade and the components belong to the company, so a
  /// new one empties the lists and loads its own.
  Future<void> setCompany(int? companyId) async {
    if (companyId == _companyId) return;
    _companyId = companyId;
    _loadToken++;
    _grades.reset();
    _allowanceTypes.reset();
    _deductionTypes.reset();
    _status = DataUiStatus.initial;
    _error = null;
    notifyListeners();
    await load();
  }

  Future<UtilsPaginatedList<SalaryStructureGradeOption>?> _fetchGrades(
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    final companyId = _companyId;
    if (companyId == null) return null;
    try {
      final response = await _repository.fetchScopedOptions(
        companyId: companyId,
        grades: true,
        gradeSearch: search,
        pageParams: pageParams,
      );
      return response.grades ??
          UtilsPaginatedList<SalaryStructureGradeOption>.initial();
    } catch (_) {
      return null;
    }
  }

  Future<UtilsPaginatedList<SalaryComponentOption>?> _fetchAllowanceTypes(
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    final companyId = _companyId;
    if (companyId == null) return null;
    try {
      final response = await _repository.fetchScopedOptions(
        companyId: companyId,
        allowanceTypes: true,
        allowanceTypeSearch: search,
        pageParams: pageParams,
      );
      return response.allowanceTypes ??
          UtilsPaginatedList<SalaryComponentOption>.initial();
    } catch (_) {
      return null;
    }
  }

  Future<UtilsPaginatedList<SalaryComponentOption>?> _fetchDeductionTypes(
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    final companyId = _companyId;
    if (companyId == null) return null;
    try {
      final response = await _repository.fetchScopedOptions(
        companyId: companyId,
        deductionTypes: true,
        deductionTypeSearch: search,
        pageParams: pageParams,
      );
      return response.deductionTypes ??
          UtilsPaginatedList<SalaryComponentOption>.initial();
    } catch (_) {
      return null;
    }
  }

  Future<void> searchGrades(String query) =>
      _grades.search(query, _fetchGrades, notifyListeners);
  Future<void> loadMoreGrades() =>
      _grades.loadMore(_fetchGrades, notifyListeners);

  Future<void> searchAllowanceTypes(String query) =>
      _allowanceTypes.search(query, _fetchAllowanceTypes, notifyListeners);
  Future<void> loadMoreAllowanceTypes() =>
      _allowanceTypes.loadMore(_fetchAllowanceTypes, notifyListeners);

  Future<void> searchDeductionTypes(String query) =>
      _deductionTypes.search(query, _fetchDeductionTypes, notifyListeners);
  Future<void> loadMoreDeductionTypes() =>
      _deductionTypes.loadMore(_fetchDeductionTypes, notifyListeners);
}

/// The single paged list a picker sheet needs: either a company's allowance
/// types, its deduction types or its active employees. Owned by the sheet, so
/// the search and "Load More" state dies with it.
enum SalaryStructurePickerKind { allowances, deductions, employees }

class SalaryStructurePickerProvider extends SafeChangeNotifier {
  final SalaryStructureRepository _repository;
  final int companyId;
  final SalaryStructurePickerKind kind;

  SalaryStructurePickerProvider({
    required SalaryStructureRepository repository,
    required this.companyId,
    required this.kind,
  }) : _repository = repository;

  DataUiStatus _status = DataUiStatus.initial;
  String? _error;
  final PagedOptionList<SalaryComponentOption> _components =
      PagedOptionList<SalaryComponentOption>();
  final PagedOptionList<BonusEmployeeOption> _employees =
      PagedOptionList<BonusEmployeeOption>();

  DataUiStatus get status => _status;
  String? get error => _error;

  /// The loaded allowance or deduction types (empty for the employee picker).
  List<SalaryComponentOption> get components => _components.items;

  /// The loaded employees (empty for a component picker).
  List<BonusEmployeeOption> get employees => _employees.items;

  bool get hasMore => kind == SalaryStructurePickerKind.employees
      ? _employees.hasMore
      : _components.hasMore;
  bool get isLoadingMore => kind == SalaryStructurePickerKind.employees
      ? _employees.isLoadingMore
      : _components.isLoadingMore;

  Future<SalaryStructureUtilsResponse> _request(
    String? search,
    Map<String, dynamic>? pageParams,
  ) {
    return _repository.fetchScopedOptions(
      companyId: companyId,
      allowanceTypes: kind == SalaryStructurePickerKind.allowances,
      deductionTypes: kind == SalaryStructurePickerKind.deductions,
      employees: kind == SalaryStructurePickerKind.employees,
      allowanceTypeSearch: search,
      deductionTypeSearch: search,
      employeeSearch: search,
      pageParams: pageParams,
    );
  }

  UtilsPaginatedList<SalaryComponentOption>? _componentPage(
    SalaryStructureUtilsResponse response,
  ) => kind == SalaryStructurePickerKind.allowances
      ? response.allowanceTypes
      : response.deductionTypes;

  Future<void> load() async {
    _status = DataUiStatus.loading;
    _error = null;
    notifyListeners();
    try {
      final response = await _request(null, null);
      if (kind == SalaryStructurePickerKind.employees) {
        _employees.setPage(response.employees);
      } else {
        _components.setPage(_componentPage(response));
      }
      _status = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _status = DataUiStatus.error;
      _error = e.message ?? 'Failed to load the list';
    } catch (_) {
      _status = DataUiStatus.error;
      _error = _networkError;
    }
    notifyListeners();
  }

  Future<UtilsPaginatedList<SalaryComponentOption>?> _fetchComponents(
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    try {
      final response = await _request(search, pageParams);
      return _componentPage(response) ??
          UtilsPaginatedList<SalaryComponentOption>.initial();
    } catch (_) {
      return null;
    }
  }

  Future<UtilsPaginatedList<BonusEmployeeOption>?> _fetchEmployees(
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    try {
      final response = await _request(search, pageParams);
      return response.employees ??
          UtilsPaginatedList<BonusEmployeeOption>.initial();
    } catch (_) {
      return null;
    }
  }

  Future<void> search(String query) =>
      kind == SalaryStructurePickerKind.employees
      ? _employees.search(query, _fetchEmployees, notifyListeners)
      : _components.search(query, _fetchComponents, notifyListeners);

  Future<void> loadMore() => kind == SalaryStructurePickerKind.employees
      ? _employees.loadMore(_fetchEmployees, notifyListeners)
      : _components.loadMore(_fetchComponents, notifyListeners);
}
