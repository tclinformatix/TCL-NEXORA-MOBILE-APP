
import '../../models/messFooding/mess_fooding_header_models.dart';
import '../../models/messFooding/mess_fooding_common_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/messFoodingRepositories/mess_fooding_header_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import 'mess_fooding_messages.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The option lists of the header form: the company's mess foodings and pay
/// periods, paged and server-searched, loaded in one utils call. Owned by the
/// form modal (created with it, disposed with it), so the same form works from
/// the list and from the details page.
class MessFoodingHeaderFormProvider extends SafeChangeNotifier {
  final MessFoodingHeaderRepository _repository;
  final int companyId;

  MessFoodingHeaderFormProvider({
    required MessFoodingHeaderRepository repository,
    required this.companyId,
  }) : _repository = repository;

  final PagedOptionList<MessFoodingOption> _messFoodings =
      PagedOptionList<MessFoodingOption>();
  final PagedOptionList<MessFoodingPayPeriodModel> _payPeriods =
      PagedOptionList<MessFoodingPayPeriodModel>();

  DataUiStatus _status = DataUiStatus.initial;
  String? _error;
  bool _disposed = false;

  DataUiStatus get status => _status;
  String? get error => _error;

  List<MessFoodingOption> get messFoodings => _messFoodings.items;
  bool get messFoodingsHasMore => _messFoodings.hasMore;
  bool get messFoodingsLoadingMore => _messFoodings.isLoadingMore;

  List<MessFoodingPayPeriodModel> get payPeriods => _payPeriods.items;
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
        messFooding: true,
        payPeriods: true,
      );
      _messFoodings.setPage(response.messFoodings);
      _payPeriods.setPage(response.payPeriods);
      _status = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _status = DataUiStatus.error;
      _error = e.message ?? 'Failed to load the form options';
    } catch (_) {
      _status = DataUiStatus.error;
      _error = messFoodingNetworkError;
    }
    _notify();
  }

  Future<UtilsPaginatedList<MessFoodingOption>?> _fetchMessFoodings(
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    try {
      final response = await _repository.fetchScopedOptions(
        companyId: companyId,
        messFooding: true,
        messFoodingSearch: search,
        pageParams: pageParams,
      );
      return response.messFoodings ??
          UtilsPaginatedList<MessFoodingOption>.initial();
    } on ApiException catch (e) {
      _error = e.message ?? 'Failed to load mess foodings';
    } catch (_) {
      _error = messFoodingNetworkError;
    }
    return null;
  }

  Future<UtilsPaginatedList<MessFoodingPayPeriodModel>?> _fetchPayPeriods(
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
          UtilsPaginatedList<MessFoodingPayPeriodModel>.initial();
    } on ApiException catch (e) {
      _error = e.message ?? 'Failed to load pay periods';
    } catch (_) {
      _error = messFoodingNetworkError;
    }
    return null;
  }

  Future<void> searchMessFoodings(String query) =>
      _messFoodings.search(query, _fetchMessFoodings, _notify);
  Future<void> loadMoreMessFoodings() =>
      _messFoodings.loadMore(_fetchMessFoodings, _notify);

  Future<void> searchPayPeriods(String query) =>
      _payPeriods.search(query, _fetchPayPeriods, _notify);
  Future<void> loadMorePayPeriods() =>
      _payPeriods.loadMore(_fetchPayPeriods, _notify);

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
