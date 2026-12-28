
import '../../models/businessCompany/employee_id_settings_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/businessCompanyRepositories/employee_id_settings_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/general/show_toast_message.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The tools that try one company's ID settings out: pick a location (and
/// department), then preview or generate the next ID, or read how the existing
/// employee IDs are spread over the combinations.
///
/// Owned by the sheet or panel that shows the tools (created when it opens,
/// disposed when it closes), so the same tools work from a list card and from
/// the details page. Each host gets its own instance, hence its own pickers.
class EmployeeIdToolsProvider extends SafeChangeNotifier {
  final EmployeeIdSettingsRepository _repository;

  /// The settings the tools run against.
  final int settingId;

  /// The company whose locations and departments are offered.
  final int companyId;

  /// The settings' starting number, for the next number of a combination the
  /// server only reports the highest number of.
  final int startingNumber;

  EmployeeIdToolsProvider({
    required EmployeeIdSettingsRepository repository,
    required this.settingId,
    required this.companyId,
    this.startingNumber = 1,
  }) : _repository = repository;

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  bool _disposed = false;

  @override
  void notifyListeners() {
    // A sheet can close while a call is still in flight.
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  // ── Location and department pickers ───────────────────────────────────────

  DataUiStatus _optionsStatus = DataUiStatus.initial;
  String? _optionsError;
  final _locations = PagedOptionList<EmployeeIdLocationOption>();
  final _departments = PagedOptionList<EmployeeIdDepartmentOption>();
  int? _locationId;
  int? _departmentId;

  /// `loading` while the first call runs, `error` if it failed (the host offers
  /// a retry), `loaded` once the lists are in.
  DataUiStatus get optionsStatus => _optionsStatus;
  String? get optionsError => _optionsError;

  List<EmployeeIdLocationOption> get locations => _locations.items;
  bool get locationsHasMore => _locations.hasMore;
  bool get locationsLoadingMore => _locations.isLoadingMore;

  List<EmployeeIdDepartmentOption> get departments => _departments.items;
  bool get departmentsHasMore => _departments.hasMore;
  bool get departmentsLoadingMore => _departments.isLoadingMore;

  int? get locationId => _locationId;
  int? get departmentId => _departmentId;

  /// Loads both pickers in one call and selects the first location, as the web
  /// does, so the tools are ready to run.
  Future<void> loadOptions() async {
    if (_optionsStatus == DataUiStatus.loading) return;
    _optionsStatus = DataUiStatus.loading;
    _optionsError = null;
    notifyListeners();

    try {
      final options = await _repository.fetchScopeOptions(
        companyId: companyId,
        locations: true,
        departments: true,
      );
      _locations.setPage(options.locations);
      _departments.setPage(options.departments);
      _locationId ??= _locations.items.firstOrNull?.id;
      _optionsStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _optionsStatus = DataUiStatus.error;
      _optionsError = e.message ?? 'Failed to load the locations';
    } catch (_) {
      _optionsStatus = DataUiStatus.error;
      _optionsError = _networkError;
    } finally {
      notifyListeners();
    }
  }

  Future<UtilsPaginatedList<EmployeeIdLocationOption>?> _fetchLocations(
    String? search,
    Map<String, dynamic>? pageParams,
  ) => _repository.fetchLocationOptions(
    companyId: companyId,
    search: search,
    pageParams: pageParams,
  );

  Future<UtilsPaginatedList<EmployeeIdDepartmentOption>?> _fetchDepartments(
    String? search,
    Map<String, dynamic>? pageParams,
  ) => _repository.fetchDepartmentOptions(
    companyId: companyId,
    search: search,
    pageParams: pageParams,
  );

  Future<void> searchLocations(String query) =>
      _locations.search(query, _fetchLocations, notifyListeners);

  Future<void> loadMoreLocations() =>
      _locations.loadMore(_fetchLocations, notifyListeners);

  Future<void> searchDepartments(String query) =>
      _departments.search(query, _fetchDepartments, notifyListeners);

  Future<void> loadMoreDepartments() =>
      _departments.loadMore(_fetchDepartments, notifyListeners);

  /// A location is required, so clearing it keeps the current one. Changing the
  /// selection drops the results, which belonged to the old one.
  void selectLocation(int? id) {
    if (id == null || id == _locationId) return;
    _locationId = id;
    _clearResults();
    notifyListeners();
  }

  /// The department is optional: `null` means "no department".
  void selectDepartment(int? id) {
    if (id == _departmentId) return;
    _departmentId = id;
    _clearResults();
    notifyListeners();
  }

  void _clearResults() {
    _previewStatus = DataUiStatus.initial;
    _generateStatus = DataUiStatus.initial;
    _specificStatus = DataUiStatus.initial;
    _preview = null;
    _generated = null;
    _specific = null;
  }

  // ── Preview / generate ────────────────────────────────────────────────────

  DataUiStatus _previewStatus = DataUiStatus.initial;
  DataUiStatus _generateStatus = DataUiStatus.initial;
  EmployeeIdPreviewResult? _preview;
  EmployeeIdGenerateResult? _generated;

  DataUiStatus get previewStatus => _previewStatus;
  DataUiStatus get generateStatus => _generateStatus;

  /// The last preview; dropped when an ID is generated or the selection changes.
  EmployeeIdPreviewResult? get preview => _preview;

  /// The last generated ID; dropped when a preview is run or the selection
  /// changes.
  EmployeeIdGenerateResult? get generated => _generated;

  bool get isBusy =>
      _previewStatus == DataUiStatus.loading ||
      _generateStatus == DataUiStatus.loading;

  /// The next ID for the picked location and department, without taking it.
  Future<void> runPreview() async {
    final location = _locationId;
    if (location == null || isBusy) return;
    _previewStatus = DataUiStatus.loading;
    _generated = null;
    _generateStatus = DataUiStatus.initial;
    notifyListeners();

    try {
      _preview = await _repository.preview(
        locationId: location,
        departmentId: _departmentId,
        companyId: companyId,
        settingId: settingId,
      );
      _previewStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _previewStatus = DataUiStatus.error;
      CustomToast.showToast(
        e.message ?? 'Failed to preview the employee ID',
        type: ToastType.error,
      );
    } catch (_) {
      _previewStatus = DataUiStatus.error;
      CustomToast.showToast(_networkError, type: ToastType.error);
    } finally {
      notifyListeners();
    }
  }

  /// The next free ID for the picked location and department. Nothing is
  /// reserved: the ID is only taken once an employee is saved with it, so there
  /// is nothing for the settings to refresh afterwards.
  Future<void> runGenerate() async {
    final location = _locationId;
    if (location == null || isBusy) return;
    _generateStatus = DataUiStatus.loading;
    _preview = null;
    _previewStatus = DataUiStatus.initial;
    notifyListeners();

    try {
      _generated = await _repository.generate(
        locationId: location,
        departmentId: _departmentId,
      );
      _generateStatus = DataUiStatus.loaded;
      CustomToast.showToast(
        "Employee ID '${_generated!.employeeId}' generated successfully",
        type: ToastType.success,
      );
    } on ApiException catch (e) {
      _generateStatus = DataUiStatus.error;
      CustomToast.showToast(
        e.message ?? 'Failed to generate the employee ID',
        type: ToastType.error,
      );
    } catch (_) {
      _generateStatus = DataUiStatus.error;
      CustomToast.showToast(_networkError, type: ToastType.error);
    } finally {
      notifyListeners();
    }
  }

  // ── Analysis ──────────────────────────────────────────────────────────────

  DataUiStatus _analysisStatus = DataUiStatus.initial;
  String? _analysisError;
  EmployeeIdAnalysisResult? _analysis;
  DataUiStatus _specificStatus = DataUiStatus.initial;
  EmployeeIdSpecificAnalysis? _specific;

  DataUiStatus get analysisStatus => _analysisStatus;
  String? get analysisError => _analysisError;
  EmployeeIdAnalysisResult? get analysis => _analysis;

  DataUiStatus get specificStatus => _specificStatus;
  EmployeeIdSpecificAnalysis? get specific => _specific;

  /// The next number of the analyzed combination.
  int? get specificNextNumber => _specific?.nextNumber(startingNumber);

  /// Every location / department combination's sequence.
  Future<void> loadAnalysis() async {
    if (_analysisStatus == DataUiStatus.loading) return;
    _analysisStatus = DataUiStatus.loading;
    _analysisError = null;
    notifyListeners();

    try {
      _analysis = await _repository.analyze(settingId);
      _analysisStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _analysisStatus = DataUiStatus.error;
      _analysisError = e.message ?? 'Failed to analyze the employee IDs';
    } catch (_) {
      _analysisStatus = DataUiStatus.error;
      _analysisError = _networkError;
    } finally {
      notifyListeners();
    }
  }

  /// One combination's sequence, for the picked location and department.
  Future<void> analyzeSpecific() async {
    final location = _locationId;
    if (location == null || _specificStatus == DataUiStatus.loading) return;
    _specificStatus = DataUiStatus.loading;
    notifyListeners();

    try {
      _specific = await _repository.analyzeSpecific(
        locationId: location,
        departmentId: _departmentId,
      );
      _specificStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _specificStatus = DataUiStatus.error;
      CustomToast.showToast(
        e.message ?? 'Failed to analyze the combination',
        type: ToastType.error,
      );
    } catch (_) {
      _specificStatus = DataUiStatus.error;
      CustomToast.showToast(_networkError, type: ToastType.error);
    } finally {
      notifyListeners();
    }
  }
}
