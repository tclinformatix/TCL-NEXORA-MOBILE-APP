
import '../../models/messFooding/mess_fooding_common_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/messFoodingRepositories/mess_fooding_collection_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import 'mess_fooding_messages.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The employee options of the collection form: the company's active
/// employees and whoever left during the header's pay period, paged and
/// server-searched. Owned by the form modal (created with it, disposed with it).
class MessFoodingCollectionFormProvider extends SafeChangeNotifier {
  final MessFoodingCollectionRepository _repository;
  final int companyId;
  final int? payPeriodId;

  MessFoodingCollectionFormProvider({
    required MessFoodingCollectionRepository repository,
    required this.companyId,
    this.payPeriodId,
  }) : _repository = repository;

  final PagedOptionList<MessFoodingEmployeeOption> _employees =
      PagedOptionList<MessFoodingEmployeeOption>();

  DataUiStatus _status = DataUiStatus.initial;
  String? _error;
  bool _disposed = false;

  DataUiStatus get status => _status;
  String? get error => _error;

  List<MessFoodingEmployeeOption> get employees => _employees.items;
  bool get employeesHasMore => _employees.hasMore;
  bool get employeesLoadingMore => _employees.isLoadingMore;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<UtilsPaginatedList<MessFoodingEmployeeOption>?> _fetch(
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    try {
      final response = await _repository.fetchEmployees(
        companyId: companyId,
        payPeriodId: payPeriodId,
        search: search,
        pageParams: pageParams,
      );
      return response.employees ??
          UtilsPaginatedList<MessFoodingEmployeeOption>.initial();
    } on ApiException catch (e) {
      _error = e.message ?? 'Failed to load employees';
    } catch (_) {
      _error = messFoodingNetworkError;
    }
    return null;
  }

  Future<void> load() async {
    _status = DataUiStatus.loading;
    _error = null;
    _notify();
    final page = await _fetch(null, null);
    if (page == null) {
      _status = DataUiStatus.error;
    } else {
      _employees.setPage(page);
      _status = DataUiStatus.loaded;
    }
    _notify();
  }

  Future<void> searchEmployees(String query) =>
      _employees.search(query, _fetch, _notify);

  Future<void> loadMoreEmployees() => _employees.loadMore(_fetch, _notify);

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
