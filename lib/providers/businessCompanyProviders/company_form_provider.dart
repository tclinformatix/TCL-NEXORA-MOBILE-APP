
import '../../models/businessCompany/company_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/businessCompanyRepositories/company_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The option lists behind the company create / edit form, owned by the sheet
/// (created when it opens, disposed when it closes) so the same form works from
/// the list screen and from a route-scoped details page.
///
/// One utils call (`static` + `company_group` + `industry`) loads everything the
/// form needs; the group and industry lists then page and search on their own.
class CompanyFormProvider extends SafeChangeNotifier {
  final CompanyRepository _repository;

  CompanyFormProvider({required CompanyRepository repository})
    : _repository = repository;

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  bool _disposed = false;

  DataUiStatus _status = DataUiStatus.initial;
  String? _error;
  List<CompanyChoice> _companyTypes = const [];
  List<CompanyChoice> _statuses = const [];
  final _groups = PagedOptionList<CompanyGroupOption>();
  final _industries = PagedOptionList<CompanyIndustryOption>();

  /// `loading` while the first utils call runs, `error` if it failed (the form
  /// offers a retry), `loaded` once the type and status lists are in.
  DataUiStatus get status => _status;
  String? get error => _error;
  List<CompanyChoice> get companyTypes => _companyTypes;
  List<CompanyChoice> get statuses => _statuses;

  List<CompanyGroupOption> get groups => _groups.items;
  bool get groupsHasMore => _groups.hasMore;
  bool get groupsLoadingMore => _groups.isLoadingMore;

  List<CompanyIndustryOption> get industries => _industries.items;
  bool get industriesHasMore => _industries.hasMore;
  bool get industriesLoadingMore => _industries.isLoadingMore;

  @override
  void notifyListeners() {
    // A sheet can close while a utils / search call is still in flight.
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<void> load() async {
    if (_status == DataUiStatus.loading) return;
    _status = DataUiStatus.loading;
    _error = null;
    notifyListeners();

    try {
      final utils = await _repository.fetchUtils(
        staticData: true,
        companyGroup: true,
        industry: true,
      );
      _companyTypes = utils.companyTypes;
      _statuses = utils.statuses;
      _groups.setPage(utils.companyGroups);
      _industries.setPage(utils.industries);
      _status = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _status = DataUiStatus.error;
      _error = e.message ?? 'Failed to load the form options';
    } catch (_) {
      _status = DataUiStatus.error;
      _error = _networkError;
    } finally {
      notifyListeners();
    }
  }

  // ── Company group (single select, server search + Load More) ──────────────

  Future<UtilsPaginatedList<CompanyGroupOption>?> _fetchGroups(
    String? search,
    Map<String, dynamic>? pageParams,
  ) => _repository.fetchCompanyGroupOptions(
    search: search,
    pageParams: pageParams,
  );

  Future<void> searchGroups(String query) =>
      _groups.search(query, _fetchGroups, notifyListeners);

  Future<void> loadMoreGroups() =>
      _groups.loadMore(_fetchGroups, notifyListeners);

  // ── Industries (multi select, server search + Load More) ──────────────────

  Future<UtilsPaginatedList<CompanyIndustryOption>?> _fetchIndustries(
    String? search,
    Map<String, dynamic>? pageParams,
  ) => _repository.fetchIndustryOptions(search: search, pageParams: pageParams);

  Future<void> searchIndustries(String query) =>
      _industries.search(query, _fetchIndustries, notifyListeners);

  Future<void> loadMoreIndustries() =>
      _industries.loadMore(_fetchIndustries, notifyListeners);
}
