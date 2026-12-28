
import '../../models/salary/bonus_record_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/salaryRepositories/bonus_record_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The option lists and the amount preview of the bonus record form. Owned by
/// the form modal (created with it, disposed with it) rather than registered
/// app-wide, so the same form works from the list and from the details page
/// without either provider carrying the other's lookups.
///
/// The employee, bonus type and pay period lists are scoped to [companyId] and
/// loaded in one utils call. When the employee is already known
/// ([fixedEmployeeId], the edit form), the employee list is not loaded at all.
class BonusRecordFormProvider extends SafeChangeNotifier {
  final BonusRecordRepository _repository;
  final int companyId;
  final String? fixedEmployeeId;

  BonusRecordFormProvider({
    required BonusRecordRepository repository,
    required this.companyId,
    this.fixedEmployeeId,
  }) : _repository = repository;

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  final PagedOptionList<BonusEmployeeOption> _employees =
      PagedOptionList<BonusEmployeeOption>();
  final PagedOptionList<BonusTypeOption> _bonusTypes =
      PagedOptionList<BonusTypeOption>();
  final PagedOptionList<BonusPayPeriodOption> _payPeriods =
      PagedOptionList<BonusPayPeriodOption>();

  DataUiStatus _status = DataUiStatus.initial;
  String? _error;
  bool _disposed = false;

  DataUiStatus get status => _status;
  String? get error => _error;

  List<BonusEmployeeOption> get employees => _employees.items;
  bool get employeesHasMore => _employees.hasMore;
  bool get employeesLoadingMore => _employees.isLoadingMore;

  List<BonusTypeOption> get bonusTypes => _bonusTypes.items;
  bool get bonusTypesHasMore => _bonusTypes.hasMore;
  bool get bonusTypesLoadingMore => _bonusTypes.isLoadingMore;

  List<BonusPayPeriodOption> get payPeriods => _payPeriods.items;
  bool get payPeriodsHasMore => _payPeriods.hasMore;
  bool get payPeriodsLoadingMore => _payPeriods.isLoadingMore;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load() async {
    _status = DataUiStatus.loading;
    _error = null;
    _notify();
    try {
      final response = await _repository.fetchScopedOptions(
        companyId: companyId,
        employees: fixedEmployeeId == null,
        bonusTypes: true,
        payPeriods: true,
      );
      _employees.setPage(response.employees);
      _bonusTypes.setPage(response.bonusTypes);
      _payPeriods.setPage(response.payPeriods);
      _status = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _status = DataUiStatus.error;
      _error = e.message ?? 'Failed to load the form options';
    } catch (_) {
      _status = DataUiStatus.error;
      _error = _networkError;
    }
    _notify();
  }

  // ── Paged lookups ─────────────────────────────────────────────────────────

  Future<UtilsPaginatedList<BonusEmployeeOption>?> _fetchEmployees(
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    try {
      final response = await _repository.fetchScopedOptions(
        companyId: companyId,
        employees: true,
        employeeSearch: search,
        pageParams: pageParams,
      );
      return response.employees ??
          UtilsPaginatedList<BonusEmployeeOption>.initial();
    } on ApiException catch (e) {
      _error = e.message ?? 'Failed to load employees';
    } catch (_) {
      _error = _networkError;
    }
    return null;
  }

  Future<UtilsPaginatedList<BonusTypeOption>?> _fetchBonusTypes(
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    try {
      final response = await _repository.fetchScopedOptions(
        companyId: companyId,
        bonusTypes: true,
        bonusTypeSearch: search,
        pageParams: pageParams,
      );
      return response.bonusTypes ??
          UtilsPaginatedList<BonusTypeOption>.initial();
    } on ApiException catch (e) {
      _error = e.message ?? 'Failed to load bonus types';
    } catch (_) {
      _error = _networkError;
    }
    return null;
  }

  Future<UtilsPaginatedList<BonusPayPeriodOption>?> _fetchPayPeriods(
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    try {
      final response = await _repository.fetchScopedOptions(
        companyId: companyId,
        payPeriods: true,
        payPeriodSearch: search,
        pageParams: pageParams,
      );
      return response.payPeriods ??
          UtilsPaginatedList<BonusPayPeriodOption>.initial();
    } on ApiException catch (e) {
      _error = e.message ?? 'Failed to load pay periods';
    } catch (_) {
      _error = _networkError;
    }
    return null;
  }

  Future<void> searchEmployees(String query) =>
      _employees.search(query, _fetchEmployees, _notify);
  Future<void> loadMoreEmployees() =>
      _employees.loadMore(_fetchEmployees, _notify);

  Future<void> searchBonusTypes(String query) =>
      _bonusTypes.search(query, _fetchBonusTypes, _notify);
  Future<void> loadMoreBonusTypes() =>
      _bonusTypes.loadMore(_fetchBonusTypes, _notify);

  Future<void> searchPayPeriods(String query) =>
      _payPeriods.search(query, _fetchPayPeriods, _notify);
  Future<void> loadMorePayPeriods() =>
      _payPeriods.loadMore(_fetchPayPeriods, _notify);

  // ── Amount preview ────────────────────────────────────────────────────────
  //
  // What the bonus type works out to for the employee, with the salary and rule
  // behind it. Asked when both are picked. A token discards an answer for a pair
  // the user has since changed.

  DataUiStatus _previewStatus = DataUiStatus.initial;
  String? _previewError;
  BonusAmountPreview? _preview;
  int _previewToken = 0;

  DataUiStatus get previewStatus => _previewStatus;
  String? get previewError => _previewError;

  /// The latest answer; `null` while loading, after a failure, or before a pick
  /// — never the previous pair's figures under this pair's heading.
  BonusAmountPreview? get preview => _preview;

  Future<void> loadPreview({
    required String employeeId,
    required int bonusTypeId,
  }) async {
    final token = ++_previewToken;
    _previewStatus = DataUiStatus.loading;
    _previewError = null;
    _preview = null;
    _notify();

    try {
      final result = await _repository.calculateAmount(
        employeeId: employeeId,
        bonusTypeId: bonusTypeId,
      );
      if (token != _previewToken) return;
      _preview = result;
      _previewStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (token != _previewToken) return;
      _previewStatus = DataUiStatus.error;
      _previewError = e.message ?? 'Could not work out the bonus amount';
    } catch (_) {
      if (token != _previewToken) return;
      _previewStatus = DataUiStatus.error;
      _previewError = _networkError;
    }
    _notify();
  }

  /// Forgets the figures: the employee or bonus type they were for was cleared.
  void clearPreview() {
    _previewToken++;
    _previewStatus = DataUiStatus.initial;
    _previewError = null;
    _preview = null;
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
