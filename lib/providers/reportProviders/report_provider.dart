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
import '../permissions_provider.dart';

class ReportProvider extends ChangeNotifier {
  // Downloads and PDFs finish after the page may have closed; by then the
  // provider is disposed and must not notify.
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  final ReportCatalogueRepository _repository;
  final ReportCatalogueItem reportDefinition;
  final String permissionFeature;
  final String utilsEndpoint;
  final String previewEndpoint;
  final String pdfEndpoint;
  final String excelEndpoint;
  final BackendSource backend;

  ReportProvider({
    required ReportCatalogueRepository repository,
    required this.reportDefinition,
    required this.permissionFeature,
    required this.utilsEndpoint,
    required this.previewEndpoint,
    required this.pdfEndpoint,
    required this.excelEndpoint,
    required this.backend,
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

  int? _companyId;
  String? _search;
  final Map<String, dynamic> _selectedFilters = {};
  int _page = 1;
  int _pageSize = PaginationUtils.defaultPageSize;

  int? get companyId => _companyId;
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

  Future<void> initialize({
    required BuildContext context,
    required int companyId,
  }) async {
    resetDataAndState();
    _companyId = companyId;
    await checkActionPermissions(context: context, forceRefresh: true);
    if (!_hasViewPermission) return;
    await Future.wait([fetchUtils(), fetchPreview()]);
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
          PermissionCheckRequest(permissionFeature, PermissionAction.export),
        ],
        userId:
            permissions.loadedUserId ??
            context.read<AuthProvider>().currentUser!.username,
        forceRefresh: forceRefresh,
      );
      _hasViewPermission = false;
      _hasExportPermission = false;
      for (final result in results) {
        switch (result.action) {
          case PermissionAction.view:
            _hasViewPermission = result.allowed;
            break;
          case PermissionAction.export:
            _hasExportPermission = result.allowed;
            break;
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
        filters: _selectedFilters,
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
    final companyId = value is int
        ? value
        : int.tryParse(value?.toString() ?? '');
    if (companyId == null || companyId == _companyId) return;

    _companyId = companyId;
    _search = null;
    _selectedFilters.clear();
    _page = 1;
    _preview = null;
    notifyListeners();

    await Future.wait([
      fetchUtils(force: true),
      fetchPreview(page: 1, force: true),
    ]);
  }

  Future<void> setFilter(String key, dynamic value) async {
    if (value == null || value.toString().trim().isEmpty) {
      _selectedFilters.remove(key);
    } else {
      _selectedFilters[key] = value;
    }
    notifyListeners();
    await fetchPreview(page: 1, force: true);
  }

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
        filters: _selectedFilters,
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
        filters: _selectedFilters,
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
    _page = 1;
    _pageSize = PaginationUtils.defaultPageSize;
    _viewingPdf = false;
    _downloadingExcel = false;
  }
}
