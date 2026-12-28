
import '../../models/loan/loan_management_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/loanRepositories/my_loan_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The loan types of the loan request form, and the repayment start date to
/// suggest once one is picked. Owned by the form modal (created with it,
/// disposed with it) rather than registered app-wide, so the same form works
/// from the list and from the details page without either provider carrying
/// the other's lookup.
///
/// The loan type's ceilings (`max_loan_amount`, `max_repayment_period_months`)
/// come from the selected option: that is what the form warns against before
/// the server would refuse.
class MyLoanFormProvider extends SafeChangeNotifier {
  final MyLoanRepository _repository;
  final int companyId;

  MyLoanFormProvider({
    required MyLoanRepository repository,
    required this.companyId,
  }) : _repository = repository;

  final PagedOptionList<LoanTypeOptionModel> _loanTypes =
      PagedOptionList<LoanTypeOptionModel>();

  DataUiStatus _status = DataUiStatus.initial;
  String? _error;
  bool _disposed = false;

  List<LoanTypeOptionModel> get loanTypes => _loanTypes.items;
  bool get hasMore => _loanTypes.hasMore;
  bool get isLoadingMore => _loanTypes.isLoadingMore;
  DataUiStatus get status => _status;
  String? get error => _error;

  Future<UtilsPaginatedList<LoanTypeOptionModel>?> _fetch(
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    try {
      final response = await _repository.fetchLoanTypes(
        companyId: companyId,
        search: search,
        pageParams: pageParams,
      );
      return response.loanTypes ??
          UtilsPaginatedList<LoanTypeOptionModel>.initial();
    } on ApiException catch (e) {
      _error = e.message ?? 'Failed to load loan types';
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
    _loanTypes.setPage(page);
    _status = page == null ? DataUiStatus.error : DataUiStatus.loaded;
    _notify();
  }

  Future<void> search(String query) =>
      _loanTypes.search(query, _fetch, _notify);

  Future<void> loadMore() => _loanTypes.loadMore(_fetch, _notify);

  /// When repayment of a new loan of [loanTypeId] could start; null if there is
  /// no suggestion (the user simply picks a date).
  Future<DateTime?> suggestRepaymentStart(int loanTypeId) async {
    return (await _repository.fetchSuggestedStart(loanTypeId))?.startDate;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
