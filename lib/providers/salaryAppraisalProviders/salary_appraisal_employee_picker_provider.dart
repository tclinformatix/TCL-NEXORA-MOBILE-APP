
import '../../models/salary/bonus_record_models.dart' show BonusEmployeeOption;
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/salaryAppraisalRepositories/salary_appraisal_setting_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

const String _networkError =
    'Network error. Please check your connection and try again.';

/// A company's active employees for a picker sheet: a paged list searched on
/// the server. Owned by the sheet (created inside it), so the search and "Load
/// More" state die with it. The create form can change company, which starts
/// the list over; the "add exempt employees" sheet fixes it.
class SalaryAppraisalEmployeePickerProvider extends SafeChangeNotifier {
  final SalaryAppraisalSettingRepository _repository;
  int? _companyId;

  SalaryAppraisalEmployeePickerProvider({
    required SalaryAppraisalSettingRepository repository,
    int? companyId,
  }) : _repository = repository,
       _companyId = companyId;

  DataUiStatus _status = DataUiStatus.initial;
  String? _error;
  int _loadToken = 0;
  final PagedOptionList<BonusEmployeeOption> _employees =
      PagedOptionList<BonusEmployeeOption>();

  DataUiStatus get status => _status;
  String? get error => _error;
  int? get companyId => _companyId;
  List<BonusEmployeeOption> get employees => _employees.items;
  bool get hasMore => _employees.hasMore;
  bool get isLoadingMore => _employees.isLoadingMore;

  Future<void> load() async {
    final companyId = _companyId;
    if (companyId == null) return;

    final token = ++_loadToken;
    _status = DataUiStatus.loading;
    _error = null;
    notifyListeners();

    try {
      final page = await _repository.fetchEmployees(companyId: companyId);
      if (token != _loadToken) return;
      _employees.setPage(page);
      _status = DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (token != _loadToken) return;
      _status = DataUiStatus.error;
      _error = e.message ?? 'Failed to load the employees';
    } catch (_) {
      if (token != _loadToken) return;
      _status = DataUiStatus.error;
      _error = _networkError;
    }
    notifyListeners();
  }

  /// Another company's employees replace the list.
  Future<void> setCompany(int? companyId) async {
    if (companyId == _companyId) return;
    _companyId = companyId;
    _loadToken++;
    _employees.reset();
    _status = DataUiStatus.initial;
    _error = null;
    notifyListeners();
    await load();
  }

  Future<UtilsPaginatedList<BonusEmployeeOption>?> _fetch(
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    final companyId = _companyId;
    if (companyId == null) return null;
    try {
      return await _repository.fetchEmployees(
        companyId: companyId,
        search: search,
        pageParams: pageParams,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> search(String query) =>
      _employees.search(query, _fetch, notifyListeners);
  Future<void> loadMore() => _employees.loadMore(_fetch, notifyListeners);
}
