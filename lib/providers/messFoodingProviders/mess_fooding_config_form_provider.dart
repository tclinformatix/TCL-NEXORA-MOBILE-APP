
import '../../models/messFooding/mess_fooding_common_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/messFoodingRepositories/mess_fooding_config_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import 'mess_fooding_messages.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The location options of the config form: the company's locations, paged and
/// server-searched. Owned by the form modal (created with it, disposed with
/// it), so the form needs nothing registered app-wide.
class MessFoodingConfigFormProvider extends SafeChangeNotifier {
  final MessFoodingConfigRepository _repository;
  final int companyId;

  MessFoodingConfigFormProvider({
    required MessFoodingConfigRepository repository,
    required this.companyId,
  }) : _repository = repository;

  final PagedOptionList<MessFoodingLocationOption> _locations =
      PagedOptionList<MessFoodingLocationOption>();

  DataUiStatus _status = DataUiStatus.initial;
  String? _error;
  bool _disposed = false;

  DataUiStatus get status => _status;
  String? get error => _error;

  List<MessFoodingLocationOption> get locations => _locations.items;
  bool get locationsHasMore => _locations.hasMore;
  bool get locationsLoadingMore => _locations.isLoadingMore;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<UtilsPaginatedList<MessFoodingLocationOption>?> _fetch(
    String? search,
    Map<String, dynamic>? pageParams,
  ) async {
    try {
      final response = await _repository.fetchLocations(
        companyId: companyId,
        search: search,
        pageParams: pageParams,
      );
      return response.locations ??
          UtilsPaginatedList<MessFoodingLocationOption>.initial();
    } on ApiException catch (e) {
      _error = e.message ?? 'Failed to load locations';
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
      _locations.setPage(page);
      _status = DataUiStatus.loaded;
    }
    _notify();
  }

  Future<void> searchLocations(String query) =>
      _locations.search(query, _fetch, _notify);

  Future<void> loadMoreLocations() => _locations.loadMore(_fetch, _notify);

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
