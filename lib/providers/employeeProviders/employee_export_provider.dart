import 'package:material_ui/material_ui.dart';

import '../../models/employee/employee_common_models.dart';
import '../../models/employee/employee_export_models.dart';
import '../../models/employee/employee_list_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/employeeRepositories/employee_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/general/show_toast_message.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import 'employee_provider_mixins.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// State of the Export Employee Report sheet: the report types and the custom
/// report's column catalogue, the scope (locations, departments, statuses,
/// hiring dates) and the export itself. Created with the sheet for one company.
///
/// The scope lists are the company's paged, server-searched ones; an empty scope
/// means "all", exactly as the backend reads it.
class EmployeeExportProvider extends SafeChangeNotifier {
  // A download can finish after the page has closed; by then the provider is
  // disposed and must not notify.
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

  final EmployeeRepository _repository;
  final int companyId;

  /// Employment status → label, for the status choices.
  final Map<String, String> statusLabels;

  EmployeeExportProvider({
    required EmployeeRepository repository,
    required this.companyId,
    this.statusLabels = employeeDefaultStatuses,
    List<EmployeeLocationOption> initialLocations = const [],
    List<EmployeeDepartmentOption> initialDepartments = const [],
    List<String> initialStatuses = const [],
  }) : _repository = repository,
       _locations = [...initialLocations],
       _departments = [...initialDepartments],
       _statuses = [...initialStatuses];

  // ── Options ───────────────────────────────────────────────────────────────

  DataUiStatus _optionsStatus = DataUiStatus.initial;
  String? _optionsError;
  EmployeeExportOptions _options = const EmployeeExportOptions(reportTypes: {});

  final PagedOptionList<EmployeeLocationOption> _locationOptions =
      PagedOptionList();
  final PagedOptionList<EmployeeDepartmentOption> _departmentOptions =
      PagedOptionList();

  DataUiStatus get optionsStatus => _optionsStatus;
  String? get optionsError => _optionsError;
  Map<String, String> get reportTypes => _options.reportTypes;
  EmployeeCustomColumnOptions get customColumns => _options.customColumns;

  List<EmployeeLocationOption> get locationOptions => _locationOptions.items;
  bool get locationsHasMore => _locationOptions.hasMore;
  bool get locationsLoadingMore => _locationOptions.isLoadingMore;

  List<EmployeeDepartmentOption> get departmentOptions =>
      _departmentOptions.items;
  bool get departmentsHasMore => _departmentOptions.hasMore;
  bool get departmentsLoadingMore => _departmentOptions.isLoadingMore;

  // ── Selection ─────────────────────────────────────────────────────────────

  String _reportType = employeeDefaultReportType;
  final List<String> _columns = [];
  List<EmployeeLocationOption> _locations;
  List<EmployeeDepartmentOption> _departments;
  final List<String> _statuses;
  DateTime? _hiringStart;
  DateTime? _hiringEnd;

  String get reportType => _reportType;
  bool get isCustom => _reportType == employeeCustomReportType;

  /// The custom report's columns, in the order they were picked.
  List<String> get columns => List.unmodifiable(_columns);
  List<EmployeeLocationOption> get locations => List.unmodifiable(_locations);
  List<EmployeeDepartmentOption> get departments =>
      List.unmodifiable(_departments);
  List<String> get statuses => List.unmodifiable(_statuses);
  DateTime? get hiringStart => _hiringStart;
  DateTime? get hiringEnd => _hiringEnd;

  bool get limitReached => _columns.length >= customColumns.maxColumns;

  /// Whether the report type is fit to export: the custom report needs columns.
  bool get canExport =>
      _optionsStatus == DataUiStatus.loaded &&
      _reportType.isNotEmpty &&
      (!isCustom || _columns.isNotEmpty);

  /// Why [canExport] is false, for a warning toast.
  String? get exportBlocker {
    if (_reportType.isEmpty) return 'Please select a report type';
    if (isCustom && _columns.isEmpty) {
      return 'Please select at least one column for the custom report';
    }
    return null;
  }

  // ── Export ────────────────────────────────────────────────────────────────

  DataUiStatus _exportStatus = DataUiStatus.initial;
  EmployeeExportFormat? _exporting;

  DataUiStatus get exportStatus => _exportStatus;
  bool get isExporting => _exportStatus == DataUiStatus.loading;

  /// The format being built right now, so only its button shows a spinner.
  EmployeeExportFormat? get exportingFormat => _exporting;

  // ── Load ──────────────────────────────────────────────────────────────────

  Future<void> load() async {
    _optionsStatus = DataUiStatus.loading;
    _optionsError = null;
    notifyListeners();
    try {
      _options = await _repository.fetchExportOptions(companyId: companyId);
      if (_options.reportTypes.isNotEmpty &&
          !_options.reportTypes.containsKey(_reportType)) {
        _reportType = _options.reportTypes.keys.first;
      }
      _optionsStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _optionsStatus = DataUiStatus.error;
      _optionsError = e.message ?? 'Failed to load export options';
    } catch (_) {
      _optionsStatus = DataUiStatus.error;
      _optionsError = employeeNetworkError;
    }
    notifyListeners();

    if (_optionsStatus != DataUiStatus.loaded) return;
    // The scope lists are a convenience: without them the report is simply
    // unscoped.
    await Future.wait([
      _locationOptions.search('', _locationFetcher, notifyListeners),
      _departmentOptions.search('', _departmentFetcher, notifyListeners),
    ]);
  }

  Future<UtilsPaginatedList<T>?> _guard<T>(
    Future<UtilsPaginatedList<T>> Function() fetch,
  ) async {
    try {
      return await fetch();
    } catch (_) {
      return null;
    }
  }

  PagedOptionFetcher<EmployeeLocationOption> get _locationFetcher =>
      (search, pageParams) => _guard(
        () => _repository.fetchLocations(
          companyId: companyId,
          search: search,
          pageParams: pageParams,
        ),
      );

  PagedOptionFetcher<EmployeeDepartmentOption> get _departmentFetcher =>
      (search, pageParams) => _guard(
        () => _repository.fetchDepartments(
          companyId: companyId,
          search: search,
          pageParams: pageParams,
        ),
      );

  Future<void> searchLocations(String query) =>
      _locationOptions.search(query, _locationFetcher, notifyListeners);

  Future<void> loadMoreLocations() =>
      _locationOptions.loadMore(_locationFetcher, notifyListeners);

  Future<void> searchDepartments(String query) =>
      _departmentOptions.search(query, _departmentFetcher, notifyListeners);

  Future<void> loadMoreDepartments() =>
      _departmentOptions.loadMore(_departmentFetcher, notifyListeners);

  // ── Edit selection ────────────────────────────────────────────────────────

  void setReportType(String type) {
    if (type == _reportType) return;
    _reportType = type;
    notifyListeners();
  }

  /// Adds [key] to the custom columns, or removes it when already chosen. Past
  /// the limit a new column is refused (the caller warns).
  bool toggleColumn(String key) {
    if (_columns.remove(key)) {
      notifyListeners();
      return true;
    }
    if (limitReached) return false;
    _columns.add(key);
    notifyListeners();
    return true;
  }

  void clearColumns() {
    if (_columns.isEmpty) return;
    _columns.clear();
    notifyListeners();
  }

  void setLocations(List<EmployeeLocationOption> value) {
    _locations = [...value];
    notifyListeners();
  }

  void setDepartments(List<EmployeeDepartmentOption> value) {
    _departments = [...value];
    notifyListeners();
  }

  void toggleStatus(String status) {
    if (!_statuses.remove(status)) _statuses.add(status);
    notifyListeners();
  }

  void clearStatuses() {
    if (_statuses.isEmpty) return;
    _statuses.clear();
    notifyListeners();
  }

  void setHiringStart(DateTime? date) {
    _hiringStart = date;
    notifyListeners();
  }

  void setHiringEnd(DateTime? date) {
    _hiringEnd = date;
    notifyListeners();
  }

  // ── Export ────────────────────────────────────────────────────────────────

  EmployeeExportRequest buildRequest(EmployeeExportFormat format) {
    return EmployeeExportRequest(
      companyId: companyId,
      reportType: _reportType,
      format: format,
      columns: List.of(_columns),
      locationIds: [for (final l in _locations) l.id],
      departmentIds: [for (final d in _departments) d.id],
      statuses: List.of(_statuses),
      hiringStartDate: _hiringStart,
      hiringEndDate: _hiringEnd,
    );
  }

  /// Builds the report as [format] and saves it; true when saved. A refusal is
  /// toasted with the backend's own words.
  Future<bool> export(EmployeeExportFormat format) async {
    final blocker = exportBlocker;
    if (blocker != null) {
      CustomToast.showToast(blocker, type: ToastType.warning);
      return false;
    }
    final start = _hiringStart;
    final end = _hiringEnd;
    if (start != null && end != null && end.isBefore(start)) {
      CustomToast.showToast(
        'The hiring end date cannot be before the start date',
        type: ToastType.warning,
      );
      return false;
    }

    _exportStatus = DataUiStatus.loading;
    _exporting = format;
    notifyListeners();
    var saved = false;
    try {
      await _repository.exportReport(buildRequest(format));
      _exportStatus = DataUiStatus.loaded;
      saved = true;
      CustomToast.showToast(
        'Report exported successfully as ${format.label}',
        type: ToastType.success,
      );
    } on ApiException catch (e) {
      _exportStatus = DataUiStatus.error;
      CustomToast.showToast(
        e.message ?? 'Failed to export the report',
        type: ToastType.error,
      );
    } catch (_) {
      _exportStatus = DataUiStatus.error;
      CustomToast.showToast(employeeNetworkError, type: ToastType.error);
    }
    _exporting = null;
    notifyListeners();
    return saved;
  }
}
