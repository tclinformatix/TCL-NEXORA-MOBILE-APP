
import '../../models/payroll/attendance_pay_rule_models.dart';
import '../../repositories/payrollRepositories/attendance_pay_rule_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The "Preview Deductions" dry run: one employee, one pay period, the
/// deductions the rules in force for that period would produce. Nothing is
/// written.
///
/// Owned by the sheet that shows it (created from the app-wide repository, not
/// registered in `main.dart`), so each opening starts clean.
class AttendancePayPreviewProvider extends SafeChangeNotifier {
  final AttendancePayRuleRepository _repository;
  final int companyId;

  AttendancePayPreviewProvider({
    required AttendancePayRuleRepository repository,
    required this.companyId,
  }) : _repository = repository;

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  /// Both pickers search on the server: the utils lists are 20 a page, so a
  /// client-side filter over one page could never find most of a large company.
  final PagedOptionList<AttendancePayPreviewEmployeeOption> employees =
      PagedOptionList<AttendancePayPreviewEmployeeOption>();
  final PagedOptionList<AttendancePayPreviewPeriodOption> payPeriods =
      PagedOptionList<AttendancePayPreviewPeriodOption>();

  DataUiStatus _optionsStatus = DataUiStatus.initial;
  DataUiStatus _resultStatus = DataUiStatus.initial;
  String? _resultError;
  String? _employeeId;
  int? _payPeriodId;
  AttendancePayPreviewResult? _result;

  /// Latest run wins: changing the pickers while a run is in flight must not
  /// let the older answer land.
  int _runToken = 0;
  bool _disposed = false;

  DataUiStatus get optionsStatus => _optionsStatus;
  DataUiStatus get resultStatus => _resultStatus;
  String? get resultError => _resultError;
  String? get employeeId => _employeeId;
  int? get payPeriodId => _payPeriodId;
  AttendancePayPreviewResult? get result => _result;

  bool get canRun =>
      _employeeId != null &&
      _payPeriodId != null &&
      _resultStatus != DataUiStatus.loading;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  @override
  void notifyListeners() {
    if (_disposed) return;
    super.notifyListeners();
  }

  /// First page of both pickers. They are fetched separately (each flag has its
  /// own cursor), but together with the sheet opening.
  Future<void> loadOptions() async {
    _optionsStatus = DataUiStatus.loading;
    notifyListeners();

    // Both requests start at once; neither can throw (a failure is `null`).
    final employeesPage = _repository.fetchEmployeeOptions(
      companyId: companyId,
    );
    final payPeriodsPage = _repository.fetchPayPeriodOptions(
      companyId: companyId,
    );
    final employeeResult = await employeesPage;
    final payPeriodResult = await payPeriodsPage;
    if (_disposed) return;
    employees.setPage(employeeResult);
    payPeriods.setPage(payPeriodResult);
    _optionsStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  Future<void> searchEmployees(String query) => employees.search(
    query,
    (search, pageParams) => _repository.fetchEmployeeOptions(
      companyId: companyId,
      search: search,
      pageParams: pageParams,
    ),
    notifyListeners,
  );

  Future<void> loadMoreEmployees() => employees.loadMore(
    (search, pageParams) => _repository.fetchEmployeeOptions(
      companyId: companyId,
      search: search,
      pageParams: pageParams,
    ),
    notifyListeners,
  );

  Future<void> searchPayPeriods(String query) => payPeriods.search(
    query,
    (search, pageParams) => _repository.fetchPayPeriodOptions(
      companyId: companyId,
      search: search,
      pageParams: pageParams,
    ),
    notifyListeners,
  );

  Future<void> loadMorePayPeriods() => payPeriods.loadMore(
    (search, pageParams) => _repository.fetchPayPeriodOptions(
      companyId: companyId,
      search: search,
      pageParams: pageParams,
    ),
    notifyListeners,
  );

  /// A change of selection drops the previous result: it no longer answers the
  /// question the pickers now ask.
  void selectEmployee(String? employeeId) {
    if (employeeId == _employeeId) return;
    _employeeId = employeeId;
    _clearResult();
    notifyListeners();
  }

  void selectPayPeriod(int? payPeriodId) {
    if (payPeriodId == _payPeriodId) return;
    _payPeriodId = payPeriodId;
    _clearResult();
    notifyListeners();
  }

  void _clearResult() {
    _runToken++;
    _result = null;
    _resultError = null;
    _resultStatus = DataUiStatus.initial;
  }

  Future<void> run() async {
    final employeeId = _employeeId;
    final payPeriodId = _payPeriodId;
    if (employeeId == null || payPeriodId == null) return;

    final token = ++_runToken;
    _result = null;
    _resultError = null;
    _resultStatus = DataUiStatus.loading;
    notifyListeners();

    try {
      final result = await _repository.fetchPreview(
        employeeId: employeeId,
        payPeriodId: payPeriodId,
      );
      if (token != _runToken) return;
      _result = result;
      _resultStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (token != _runToken) return;
      _resultStatus = DataUiStatus.error;
      _resultError = e.message ?? 'Failed to preview the attendance deductions';
    } catch (_) {
      if (token != _runToken) return;
      _resultStatus = DataUiStatus.error;
      _resultError = _networkError;
    }
    notifyListeners();
  }
}
