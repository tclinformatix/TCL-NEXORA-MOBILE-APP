
import '../../models/salaryAdvance/emergency_advance_payout_models.dart';
import '../../models/salaryAdvance/salary_advance_management_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/salaryAdvanceRepositories/my_advance_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The recovery-start-period options of the advance request form, and how much
/// the chosen period lets the employee request. Owned by the
/// form modal (created with it, disposed with it) rather than registered
/// app-wide, so the same form works from the list and from the details page
/// without either provider carrying the other's lookup.
///
/// The backend judges the periods against the signed-in employee's own payroll:
/// a period whose payroll is already approved still comes back, carrying
/// `approved_payroll_run_id`, so the form can say an advance can't be raised
/// against it instead of letting the API refuse.
class MyAdvanceFormProvider extends SafeChangeNotifier {
  final MyAdvanceRepository _repository;
  final int companyId;

  MyAdvanceFormProvider({
    required MyAdvanceRepository repository,
    required this.companyId,
  }) : _repository = repository;

  final PagedOptionList<SalaryAdvancePayPeriodModel> _payPeriods =
      PagedOptionList<SalaryAdvancePayPeriodModel>();

  DataUiStatus _status = DataUiStatus.initial;
  String? _error;
  bool _disposed = false;

  List<SalaryAdvancePayPeriodModel> get payPeriods => _payPeriods.items;
  bool get hasMore => _payPeriods.hasMore;
  bool get isLoadingMore => _payPeriods.isLoadingMore;
  DataUiStatus get status => _status;
  String? get error => _error;

  Future<UtilsPaginatedList<SalaryAdvancePayPeriodModel>?> _fetch(
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    try {
      final response = await _repository.fetchPayPeriods(
        companyId: companyId,
        search: search,
        pageParams: pageParams,
      );
      return response.payPeriods ??
          UtilsPaginatedList<SalaryAdvancePayPeriodModel>.initial();
    } on ApiException catch (e) {
      _error = e.message ?? 'Failed to load pay periods';
    } catch (_) {
      _error = 'Network error. Please check your connection and try again.';
    }
    return null;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load() async {
    _status = DataUiStatus.loading;
    _error = null;
    _notify();
    final page = await _fetch(null, null);
    _payPeriods.setPage(page);
    _status = page == null ? DataUiStatus.error : DataUiStatus.loaded;
    _notify();
  }

  Future<void> search(String query) =>
      _payPeriods.search(query, _fetch, _notify);

  Future<void> loadMore() => _payPeriods.loadMore(_fetch, _notify);

  // ── Advance headroom ─────────────────────────────────────────────────────
  //
  // An advance is repaid in full from one period's salary, so how much can be
  // requested depends on the period: the basic salary and the period's projected
  // net pay. Asked when the period is picked — never per keystroke of the amount,
  // which is checked against the answer locally. A request token discards an
  // answer for a period the user has since left.

  DataUiStatus _headroomStatus = DataUiStatus.initial;
  String? _headroomError;
  EmergencyAdvanceHeadroomEvaluation? _headroom;
  int _headroomToken = 0;

  DataUiStatus get headroomStatus => _headroomStatus;
  String? get headroomError => _headroomError;

  /// The latest answer; null while loading, after a failure, or before a pick —
  /// never the previous period's figures under this period's heading.
  EmergencyAdvanceHeadroomEvaluation? get headroom => _headroom;

  /// [excludeAdvanceId] is the Draft being edited.
  Future<void> loadHeadroom({
    required int payPeriodId,
    int? excludeAdvanceId,
  }) async {
    final token = ++_headroomToken;
    _headroomStatus = DataUiStatus.loading;
    _headroomError = null;
    _headroom = null;
    _notify();

    try {
      final evaluation = await _repository.fetchAdvanceHeadroom(
        payPeriodId: payPeriodId,
        excludeAdvanceId: excludeAdvanceId,
      );
      if (token != _headroomToken) return;
      _headroom = evaluation;
      _headroomStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (token != _headroomToken) return;
      _headroomStatus = DataUiStatus.error;
      _headroomError = e.message ?? 'Could not work out the advance limit';
    } catch (_) {
      if (token != _headroomToken) return;
      _headroomStatus = DataUiStatus.error;
      _headroomError =
          'Network error. Please check your connection and try again.';
    }
    _notify();
  }

  /// Forgets the figures: the period they were for was cleared or locked.
  void clearHeadroom() {
    _headroomToken++;
    _headroomStatus = DataUiStatus.initial;
    _headroomError = null;
    _headroom = null;
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
