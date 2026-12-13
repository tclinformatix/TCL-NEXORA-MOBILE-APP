import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../models/reports/report_catalogue_models.dart';
import '../../models/reports/report_models.dart';
import '../../repositories/reportRepositories/report_catalogue_repository.dart';
import '../../services/api_service.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/pagination_utils.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import '../permissions_provider.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

class ReportProvider extends SafeChangeNotifier {
  final ReportCatalogueRepository _repository;
  final ReportCatalogueItem reportDefinition;
  final String permissionFeature;
  final String utilsEndpoint;
  final String previewEndpoint;
  final String pdfEndpoint;
  final String excelEndpoint;
  final BackendSource backend;

  /// The permission that unlocks PDF and Excel.
  final String exportAction;

  /// Builds the endpoint of a remote filter's options from its `lookupPath`.
  final String Function(String path)? lookupEndpoint;

  ReportProvider({
    required ReportCatalogueRepository repository,
    required this.reportDefinition,
    required this.permissionFeature,
    required this.utilsEndpoint,
    required this.previewEndpoint,
    required this.pdfEndpoint,
    required this.excelEndpoint,
    required this.backend,
    this.exportAction = PermissionAction.export,
    this.lookupEndpoint,
  }) : _repository = repository;

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  String? _permissionError;
  bool _hasViewPermission = false;
  bool _hasExportPermission = false;

  DataUiStatus get permissionStatus => _permissionStatus;
  String? get permissionError => _permissionError;
  bool get hasViewPermission => _hasViewPermission;
  bool get hasExportPermission => _hasExportPermission;

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  String? _utilsError;
  ReportUtilsResponse? _utils;

  DataUiStatus get utilsStatus => _utilsStatus;
  String? get utilsError => _utilsError;
  List<ReportFilterOption> optionsFor(String? source) =>
      source == null ? const [] : _utils?.optionsBySource[source] ?? const [];

  DataUiStatus _previewStatus = DataUiStatus.initial;
  String? _previewError;
  ReportPreviewResponse? _preview;

  DataUiStatus get previewStatus => _previewStatus;
  String? get previewError => _previewError;
  ReportPreviewResponse? get preview => _preview;

  Object? _companyId;
  String? _search;
  final Map<String, dynamic> _selectedFilters = {};
  int _page = 1;
  int _pageSize = PaginationUtils.defaultPageSize;

  /// A number on HRM, a UUID on the ERP.
  Object? get companyId => _companyId;

  static Object? parseCompanyId(Object? value) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? null : int.tryParse(text) ?? text;
  }
  String? get search => _search;
  Map<String, dynamic> get selectedFilters =>
      Map<String, dynamic>.unmodifiable(_selectedFilters);
  dynamic filterValue(String key) => _selectedFilters[key];

  /// How many drawer filters hold a value (search and company excluded; a
  /// boolean is kept only while it differs from its default); the filter
  /// button's badge shows it.
  int get activeFilterCount => _selectedFilters.length;

  /// Required drawer filters (never the company/search ones, which the page
  /// handles itself, nor booleans, which always have a value) that have no
  /// selection yet. While any exist the report can't run — the API would
  /// reject the request — so the preview and exports are not called.
  List<ReportFilterDefinition> get missingRequiredFilters =>
      reportDefinition.filters.where((filter) {
        final key = filter.key.toLowerCase();
        if (!filter.isRequired ||
            filter.type == 'boolean' ||
            key == 'search' ||
            key == 'company' ||
            key == 'company_id' ||
            filter.source?.toLowerCase() == 'companies') {
          return false;
        }
        return _selectedFilters[filter.key]?.toString().trim().isNotEmpty !=
            true;
      }).toList(growable: false);
  int get currentPage => _preview?.page ?? _page;
  int get totalPages => _preview?.totalPages ?? 1;
  int get pageSize => _pageSize;
  bool get canGoPrevious => currentPage > 1;
  bool get canGoNext => currentPage < totalPages;

  bool _viewingPdf = false;
  bool _downloadingExcel = false;
  bool get viewingPdf => _viewingPdf;
  bool get downloadingExcel => _downloadingExcel;

  /// Pass the [companyId] the report runs for. A backend with its own company
  /// ids is given [companyReference] instead, and the id is looked up.
  Future<void> initialize({
    required BuildContext context,
    Object? companyId,
    String? companyReference,
  }) async {
    resetDataAndState();
    _companyId = companyId;
    await checkActionPermissions(context: context, forceRefresh: true);
    if (!_hasViewPermission) return;
    if (_companyId == null) {
      await _resolveCompany(companyReference);
      if (_companyId == null) return;
    }
    await Future.wait([fetchUtils(), fetchPreview()]);
  }

  /// The utils list the user's companies without being told one, each with
  /// the HRM company as `reference_id`.
  Future<void> _resolveCompany(String? reference) async {
    _utilsStatus = DataUiStatus.loading;
    _utilsError = null;
    notifyListeners();
    try {
      final utils = await _repository.fetchUtils(
        endpoint: utilsEndpoint,
        backend: backend,
      );
      final companies = utils.optionsBySource['companies'] ?? const [];
      final own =
          companies.where((c) => c.referenceId == reference).firstOrNull ??
          companies.firstOrNull;
      _companyId = parseCompanyId(own?.id);
      _utilsStatus = _companyId == null
          ? DataUiStatus.empty
          : DataUiStatus.initial;
    } on ApiException catch (error) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = error.message ?? 'Failed to load your company';
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError =
          'Network error. Please check your connection and try again.';
    }
    notifyListeners();
  }

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    _permissionError = null;
    notifyListeners();
    try {
      final permissions = context.read<PermissionsProvider>();
      final results = await permissions.bulkCheckPermissions(
        requests: [
          PermissionCheckRequest(permissionFeature, PermissionAction.view),
          if (exportAction != PermissionAction.view)
            PermissionCheckRequest(permissionFeature, exportAction),
        ],
        userId:
            permissions.loadedUserId ??
            context.read<AuthProvider>().currentUser!.username,
        forceRefresh: forceRefresh,
      );
      _hasViewPermission = false;
      _hasExportPermission = false;
      for (final result in results) {
        if (result.action == PermissionAction.view) {
          _hasViewPermission = result.allowed;
        }
        if (result.action == exportAction) {
          _hasExportPermission = result.allowed;
        }
      }
      _permissionStatus = DataUiStatus.loaded;
    } on ApiException catch (error) {
      _permissionStatus = DataUiStatus.error;
      _permissionError = error.message ?? 'Failed to verify report access';
    } catch (_) {
      _permissionStatus = DataUiStatus.error;
      _permissionError =
          'Network error. Please check your connection and try again.';
    } finally {
      notifyListeners();
    }
  }

  Future<void> fetchUtils({bool force = false}) async {
    final companyId = _companyId;
    if (companyId == null ||
        (!force &&
            (_utilsStatus == DataUiStatus.loading ||
                _utilsStatus == DataUiStatus.loaded))) {
      return;
    }
    _utilsStatus = DataUiStatus.loading;
    _utilsError = null;
    notifyListeners();
    try {
      _utils = await _repository.fetchUtils(
        endpoint: utilsEndpoint,
        backend: backend,
        companyId: companyId,
        params: _dependentUtilsParams,
      );
      _utilsStatus = DataUiStatus.loaded;
    } on ApiException catch (error) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = error.message ?? 'Failed to load report filters';
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError =
          'Network error. Please check your connection and try again.';
    } finally {
      notifyListeners();
    }
  }

  Future<void> fetchPreview({int? page, bool force = false}) async {
    final companyId = _companyId;
    if (companyId == null ||
        (!force && _previewStatus == DataUiStatus.loading)) {
      return;
    }
    _page = page ?? _page;
    if (missingRequiredFilters.isNotEmpty) {
      _showAwaitingRequiredFilters();
      return;
    }
    _previewStatus = DataUiStatus.loading;
    _previewError = null;
    notifyListeners();
    try {
      _preview = await _repository.fetchPreview(
        endpoint: previewEndpoint,
        backend: backend,
        companyId: companyId,
        page: _page,
        pageSize: _pageSize,
        search: _search,
        filters: queryFilters,
      );
      // A required filter was cleared while this request was in flight.
      if (missingRequiredFilters.isNotEmpty) {
        _showAwaitingRequiredFilters();
        return;
      }
      _page = _preview!.page;
      if (PaginationUtils.pageSizeOptions.contains(_preview!.pageSize)) {
        _pageSize = _preview!.pageSize;
      }
      _previewStatus = _preview!.sections.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (error) {
      _previewStatus = DataUiStatus.error;
      _previewError = error.message ?? 'Failed to load the report preview';
    } catch (_) {
      _previewStatus = DataUiStatus.error;
      _previewError =
          'Network error. Please check your connection and try again.';
    } finally {
      notifyListeners();
    }
  }

  void _showAwaitingRequiredFilters() {
    _preview = null;
    _previewError = null;
    _previewStatus = DataUiStatus.initial;
    notifyListeners();
  }

  Future<void> setSearch(String value) async {
    _search = value.trim().isEmpty ? null : value.trim();
    await fetchPreview(page: 1, force: true);
  }

  Future<void> selectCompany(Object? value) async {
    final companyId = parseCompanyId(value);
    if (companyId == null || companyId == _companyId) return;

    _companyId = companyId;
    _search = null;
    _selectedFilters.clear();
    _resetLookups();
    _page = 1;
    _preview = null;
    notifyListeners();

    await Future.wait([
      fetchUtils(force: true),
      fetchPreview(page: 1, force: true),
    ]);
  }

  Future<void> setFilter(String key, dynamic value) async {
    final previous = _selectedFilters[key];
    if (value == null || value.toString().trim().isEmpty) {
      _selectedFilters.remove(key);
    } else {
      _selectedFilters[key] = value;
    }
    final changed = previous != _selectedFilters[key];
    if (changed) _clearDependents(key);
    notifyListeners();
    await Future.wait([
      if (changed && _dependentsOf(key).any((f) => !f.isRemote))
        _reloadDependentOptions(),
      fetchPreview(page: 1, force: true),
    ]);
  }

  /// What the report runs with: the date filters' own defaults, overridden
  /// by the user's choices.
  Map<String, dynamic> get queryFilters => {
    for (final filter in reportDefinition.filters)
      if (filter.defaultDate != null) filter.key: filter.defaultDate,
    ..._selectedFilters,
  };

  /// Sets a `date` filter; going back to its default drops the choice.
  Future<void> setDateFilter(ReportFilterDefinition filter, String? value) {
    return setFilter(filter.key, value == filter.defaultDate ? null : value);
  }

  // ── Filters that depend on another ──

  ReportFilterDefinition? parentOf(ReportFilterDefinition filter) =>
      reportDefinition.filters
          .where((f) => f.key == filter.dependsOn)
          .firstOrNull;

  /// A dependent filter can't be used until its parent has a value.
  bool isFilterLocked(ReportFilterDefinition filter) {
    final parent = parentOf(filter);
    return parent != null && !_selectedFilters.containsKey(parent.key);
  }

  Iterable<ReportFilterDefinition> _dependentsOf(String key) =>
      reportDefinition.filters.where((f) => f.dependsOn == key);

  void _clearDependents(String key) {
    for (final dependent in _dependentsOf(key)) {
      _selectedFilters.remove(dependent.key);
      _resetLookup(dependent.key);
      _clearDependents(dependent.key);
    }
  }

  /// The parent's value, as a remote or utils request for [filter] sends it.
  Map<String, dynamic> _parentParams(ReportFilterDefinition filter) {
    final value = _selectedFilters[filter.dependsOn];
    return value == null ? const {} : {filter.dependsOnParam!: value};
  }

  Map<String, dynamic> get _dependentUtilsParams => {
    for (final filter in reportDefinition.filters)
      if (!filter.isRemote) ..._parentParams(filter),
  };

  bool _reloadingOptions = false;
  int _optionsToken = 0;

  /// True while the lists that depend on a just-changed filter are reloading.
  bool get reloadingOptions => _reloadingOptions;

  /// Refetches the utils without putting the whole drawer back to loading.
  Future<void> _reloadDependentOptions() async {
    final companyId = _companyId;
    if (companyId == null) return;
    final token = ++_optionsToken;
    _reloadingOptions = true;
    notifyListeners();
    try {
      final utils = await _repository.fetchUtils(
        endpoint: utilsEndpoint,
        backend: backend,
        companyId: companyId,
        params: _dependentUtilsParams,
      );
      if (token == _optionsToken) _utils = utils;
    } on ApiException catch (error) {
      CustomToast.showToast(
        error.message ?? 'Failed to load report filters',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Failed to load report filters',
        type: ToastType.error,
      );
    } finally {
      if (token == _optionsToken) {
        _reloadingOptions = false;
        notifyListeners();
      }
    }
  }

  // ── Server-searched filters ──

  final Map<String, PagedOptionList<ReportFilterOption>> _lookups = {};
  final Set<String> _openedLookups = {};
  final Set<String> _loadingLookups = {};

  PagedOptionList<ReportFilterOption> lookupFor(String key) =>
      _lookups.putIfAbsent(key, PagedOptionList.new);

  bool isLookupLoading(String key) => _loadingLookups.contains(key);

  /// Loads a remote filter's options as its dropdown opens, unless the ones
  /// already there answer [query].
  Future<void> openLookup(
    ReportFilterDefinition filter, [
    String query = '',
  ]) async {
    if (_openedLookups.contains(filter.key) &&
        lookupFor(filter.key).searchText == query.trim()) {
      return;
    }
    await searchLookup(filter, query);
  }

  Future<void> searchLookup(
    ReportFilterDefinition filter,
    String query,
  ) async {
    if (isFilterLocked(filter)) return;
    final list = lookupFor(filter.key);
    _loadingLookups.add(filter.key);
    notifyListeners();
    await list.search(query, _lookupFetcher(filter), () {});
    // A newer search is still on its way.
    if (list.searchText != query.trim()) return;
    _loadingLookups.remove(filter.key);
    notifyListeners();
  }

  Future<void> loadMoreLookup(ReportFilterDefinition filter) =>
      lookupFor(filter.key).loadMore(_lookupFetcher(filter), notifyListeners);

  PagedOptionFetcher<ReportFilterOption> _lookupFetcher(
    ReportFilterDefinition filter,
  ) => (search, pageParams) async {
    final companyId = _companyId;
    final endpoint = lookupEndpoint;
    final path = filter.lookupPath;
    if (companyId == null || endpoint == null || path == null) return null;
    try {
      final page = await _repository.fetchLookup(
        endpoint: endpoint(path),
        backend: backend,
        companyId: companyId,
        page: int.tryParse('${pageParams?['page']}') ?? 1,
        search: search,
        params: _parentParams(filter),
      );
      _openedLookups.add(filter.key);
      return page;
    } on ApiException catch (error) {
      CustomToast.showToast(
        error.message ?? 'Failed to load ${filter.label} options',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Failed to load ${filter.label} options',
        type: ToastType.error,
      );
    }
    return null;
  };

  void _resetLookup(String key) {
    _lookups[key]?.reset();
    _openedLookups.remove(key);
    _loadingLookups.remove(key);
  }

  void _resetLookups() => _lookups.keys.toList().forEach(_resetLookup);

  /// Current state of a `boolean` filter: the user's choice, else its default.
  bool booleanFilterValue(ReportFilterDefinition filter) {
    final value = _selectedFilters[filter.key];
    return value is bool ? value : filter.defaultValue;
  }

  /// Sets a `boolean` filter. Only a value that differs from the filter's
  /// default is kept (and so sent as a query param); going back to the
  /// default drops it.
  Future<void> setBooleanFilter(ReportFilterDefinition filter, bool value) {
    return setFilter(filter.key, value == filter.defaultValue ? null : value);
  }

  Future<void> resetFilters() async {
    _selectedFilters.clear();
    _search = null;
    for (final filter in reportDefinition.filters) {
      if (filter.dependsOn != null) _resetLookup(filter.key);
    }
    notifyListeners();
    await fetchPreview(page: 1, force: true);
  }

  Future<void> goToFirstPage() => fetchPreview(page: 1, force: true);
  Future<void> goToPreviousPage() =>
      fetchPreview(page: currentPage - 1, force: true);
  Future<void> goToNextPage() =>
      fetchPreview(page: currentPage + 1, force: true);
  Future<void> goToLastPage() => fetchPreview(page: totalPages, force: true);
  Future<void> jumpToPage(int page) => fetchPreview(page: page, force: true);

  Future<void> changePageSize(int value) async {
    if (_pageSize == value) return;
    _pageSize = value;
    await fetchPreview(page: 1, force: true);
  }

  Future<void> viewPdf() async {
    final companyId = _companyId;
    if (companyId == null || _viewingPdf || missingRequiredFilters.isNotEmpty) {
      return;
    }
    _viewingPdf = true;
    notifyListeners();
    try {
      await _repository.viewPdf(
        endpoint: pdfEndpoint,
        backend: backend,
        companyId: companyId,
        fileName: _preview?.fileName ?? reportDefinition.slug,
        search: _search,
        filters: queryFilters,
      );
    } on ApiException catch (error) {
      CustomToast.showToast(
        error.message ?? (
            error.statusCode == 404
            ? 'Requested Document not found in server'
            : 'Failed to open the report PDF'
        ),
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Failed to open the report PDF',
        type: ToastType.error,
      );
    } finally {
      _viewingPdf = false;
      notifyListeners();
    }
  }

  Future<void> downloadExcel() async {
    final companyId = _companyId;
    if (companyId == null ||
        _downloadingExcel ||
        missingRequiredFilters.isNotEmpty) {
      return;
    }
    _downloadingExcel = true;
    notifyListeners();
    try {
      final result = await _repository.downloadExcel(
        endpoint: excelEndpoint,
        backend: backend,
        companyId: companyId,
        fileName: _preview?.fileName ?? reportDefinition.slug,
        search: _search,
        filters: queryFilters,
      );
      CustomToast.showToast(
        '${result.fileName} downloaded successfully',
        type: ToastType.success,
      );
    } on ApiException catch (error) {
      CustomToast.showToast(
        error.message ?? 'Failed to download the report spreadsheet',
        type: ToastType.error,
      );
    } catch (_) {
      // DownloadManager already reports transport and file-system failures.
    } finally {
      _downloadingExcel = false;
      notifyListeners();
    }
  }

  void resetDataAndState() {
    _permissionStatus = DataUiStatus.initial;
    _permissionError = null;
    _hasViewPermission = false;
    _hasExportPermission = false;
    _utilsStatus = DataUiStatus.initial;
    _utilsError = null;
    _utils = null;
    _previewStatus = DataUiStatus.initial;
    _previewError = null;
    _preview = null;
    _companyId = null;
    _search = null;
    _selectedFilters.clear();
    _resetLookups();
    _optionsToken++;
    _reloadingOptions = false;
    _page = 1;
    _pageSize = PaginationUtils.defaultPageSize;
    _viewingPdf = false;
    _downloadingExcel = false;
  }
}
