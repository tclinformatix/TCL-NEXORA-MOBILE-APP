import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/leaveManagement/signatory_layer_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/leaveManagementRepositories/signatory_layer_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/pagination_utils.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import 'paged_option_list.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// State of the step-by-step Signatory Layers screen.
///
/// The layer list endpoint needs a company, a location and a leave type, so
/// the screen walks through Company → Location → Leave Type → Signatory
/// Layers. Only one step is on screen at a time, so a single status /
/// pagination / search state is shared by all four lists and reset whenever
/// the step changes.
class SignatoryLayersProvider extends SafeChangeNotifier {
  final SignatoryLayerRepository _repository;

  SignatoryLayersProvider({required SignatoryLayerRepository repository})
    : _repository = repository;

  // ── Permissions ─────────────────────────────────────────────────────────

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;
  bool _hasUpdatePermission = false;
  bool _hasDeletePermission = false;
  bool _hasAuditViewPermission = false;
  bool _hasAuditViewModelPermission = false;

  DataUiStatus get permissionStatus => _permissionStatus;
  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;
  bool get hasUpdatePermission => _hasUpdatePermission;
  bool get hasDeletePermission => _hasDeletePermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;
  bool get hasAuditViewModelPermission => _hasAuditViewModelPermission;

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();
    final permissions = context.read<PermissionsProvider>();
    final results = await permissions.bulkCheckPermissions(
      requests: [
        for (final action in [
          PermissionAction.view,
          PermissionAction.create,
          PermissionAction.update,
          PermissionAction.delete,
          PermissionAction.auditView,
          PermissionAction.auditViewModel,
        ])
          PermissionCheckRequest(PermissionFeature.signatoryLayers, action),
      ],
      userId:
          permissions.loadedUserId ??
          context.read<AuthProvider>().currentUser!.username,
      forceRefresh: forceRefresh,
    );
    for (final result in results) {
      switch (result.action) {
        case PermissionAction.view:
          _hasViewPermission = result.allowed;
          break;
        case PermissionAction.create:
          _hasCreatePermission = result.allowed;
          break;
        case PermissionAction.update:
          _hasUpdatePermission = result.allowed;
          break;
        case PermissionAction.delete:
          _hasDeletePermission = result.allowed;
          break;
        case PermissionAction.auditView:
          _hasAuditViewPermission = result.allowed;
          break;
        case PermissionAction.auditViewModel:
          _hasAuditViewModelPermission = result.allowed;
          break;
      }
    }
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  // ── Steps ───────────────────────────────────────────────────────────────

  SignatoryLayerStep _step = SignatoryLayerStep.company;
  SignatoryLayerCompanyModel? _selectedCompany;
  SignatoryLayerLocationModel? _selectedLocation;
  SignatoryLayerLeaveTypeModel? _selectedLeaveType;

  SignatoryLayerStep get step => _step;
  SignatoryLayerCompanyModel? get selectedCompany => _selectedCompany;
  SignatoryLayerLocationModel? get selectedLocation => _selectedLocation;
  SignatoryLayerLeaveTypeModel? get selectedLeaveType => _selectedLeaveType;

  /// Breadcrumb text: the step's own name until something is picked in it,
  /// then the picked item's name.
  String labelFor(SignatoryLayerStep step) {
    return switch (step) {
      SignatoryLayerStep.company =>
        _selectedCompany?.name ?? SignatoryLayerStep.company.label,
      SignatoryLayerStep.location =>
        _selectedLocation?.name ?? SignatoryLayerStep.location.label,
      SignatoryLayerStep.leaveType =>
        _selectedLeaveType?.leaveType ?? SignatoryLayerStep.leaveType.label,
      SignatoryLayerStep.layers => SignatoryLayerStep.layers.label,
    };
  }

  Future<void> selectCompany(SignatoryLayerCompanyModel company) {
    _selectedCompany = company;
    _selectedLocation = null;
    _selectedLeaveType = null;
    return _enterStep(SignatoryLayerStep.location);
  }

  Future<void> selectLocation(SignatoryLayerLocationModel location) {
    _selectedLocation = location;
    _selectedLeaveType = null;
    return _enterStep(SignatoryLayerStep.leaveType);
  }

  Future<void> selectLeaveType(SignatoryLayerLeaveTypeModel leaveType) {
    _selectedLeaveType = leaveType;
    return _enterStep(SignatoryLayerStep.layers);
  }

  /// Jumps back to an earlier step, forgetting the selections made from it
  /// onwards (they would be stale once an earlier choice can change).
  Future<void> goToStep(SignatoryLayerStep target) {
    if (target.index >= _step.index) return Future.value();
    if (target.index <= SignatoryLayerStep.company.index) {
      _selectedCompany = null;
    }
    if (target.index <= SignatoryLayerStep.location.index) {
      _selectedLocation = null;
    }
    if (target.index <= SignatoryLayerStep.leaveType.index) {
      _selectedLeaveType = null;
    }
    return _enterStep(target);
  }

  Future<void> _enterStep(SignatoryLayerStep step) async {
    _step = step;
    _searchQuery = null;
    _currentPage = null;
    _totalPages = null;
    _selectedDepartmentId = null;
    _selectedDepartment = null;
    _filterDepartments.reset();
    _filterStatus = DataUiStatus.initial;
    _filterError = null;
    clearHistoryById();
    switch (step) {
      case SignatoryLayerStep.company:
        _companies = const [];
        _locations = const [];
        _leaveTypes = const [];
        _layers = const [];
      case SignatoryLayerStep.location:
        _locations = const [];
        _leaveTypes = const [];
        _layers = const [];
      case SignatoryLayerStep.leaveType:
        _leaveTypes = const [];
        _layers = const [];
      case SignatoryLayerStep.layers:
        _layers = const [];
    }
    // Set synchronously so the screen never renders the new step with the
    // previous step's status.
    _listStatus = DataUiStatus.loading;
    _listError = null;
    notifyListeners();
    await Future.wait([
      fetchStep(force: true),
      if (step == SignatoryLayerStep.layers) fetchFilterDepartments(),
    ]);
  }

  // ── Step lists ──────────────────────────────────────────────────────────

  DataUiStatus _listStatus = DataUiStatus.initial;
  String? _listError;
  List<SignatoryLayerCompanyModel> _companies = const [];
  List<SignatoryLayerLocationModel> _locations = const [];
  List<SignatoryLayerLeaveTypeModel> _leaveTypes = const [];
  List<SignatoryLayerListItemModel> _layers = const [];
  String? _searchQuery;
  int? _currentPage;
  int? _totalPages;
  int _pageSize = PaginationUtils.defaultPageSize;
  int _fetchToken = 0;

  DataUiStatus get listStatus => _listStatus;
  String? get listError => _listError;
  List<SignatoryLayerCompanyModel> get companies => _companies;
  List<SignatoryLayerLocationModel> get locations => _locations;
  List<SignatoryLayerLeaveTypeModel> get leaveTypes => _leaveTypes;
  List<SignatoryLayerListItemModel> get layers => _layers;
  String? get searchQuery => _searchQuery;
  int? get currentPage => _currentPage;
  int? get totalPages => _totalPages;
  int get pageSize => _pageSize;
  bool get canGoPrevious => _currentPage != null && _currentPage! > 1;
  bool get canGoNext =>
      _currentPage != null &&
      _totalPages != null &&
      _currentPage! < _totalPages!;

  int get currentItemCount => switch (_step) {
    SignatoryLayerStep.company => _companies.length,
    SignatoryLayerStep.location => _locations.length,
    SignatoryLayerStep.leaveType => _leaveTypes.length,
    SignatoryLayerStep.layers => _layers.length,
  };

  /// Fetches the page for the step currently on screen.
  Future<void> fetchStep({int? page, bool force = false}) async {
    if (!force && _listStatus == DataUiStatus.loading) return;
    final step = _step;
    final company = _selectedCompany;
    final location = _selectedLocation;
    final leaveType = _selectedLeaveType;
    final missingSelection = switch (step) {
      SignatoryLayerStep.company => false,
      SignatoryLayerStep.location => company == null,
      SignatoryLayerStep.leaveType => company == null || location == null,
      SignatoryLayerStep.layers =>
        company == null || location == null || leaveType == null,
    };
    if (missingSelection) {
      _listStatus = DataUiStatus.initial;
      notifyListeners();
      return;
    }

    final token = ++_fetchToken;
    _listStatus = DataUiStatus.loading;
    _listError = null;
    notifyListeners();
    try {
      final ({int currentPage, int totalPages}) meta;
      switch (step) {
        case SignatoryLayerStep.company:
          final result = await _repository.fetchCompanies(
            search: _searchQuery,
            page: page,
            pageSize: _pageSize,
          );
          if (token != _fetchToken) return;
          _companies = result.results;
          meta = (
            currentPage: result.currentPage,
            totalPages: result.totalPages,
          );
        case SignatoryLayerStep.location:
          final result = await _repository.fetchLocations(
            companyId: company!.id,
            search: _searchQuery,
            page: page,
            pageSize: _pageSize,
          );
          if (token != _fetchToken) return;
          _locations = result.results;
          meta = (
            currentPage: result.currentPage,
            totalPages: result.totalPages,
          );
        case SignatoryLayerStep.leaveType:
          final result = await _repository.fetchLeaveTypes(
            companyId: company!.id,
            locationId: location!.id,
            search: _searchQuery,
            page: page,
            pageSize: _pageSize,
          );
          if (token != _fetchToken) return;
          _leaveTypes = result.results;
          meta = (
            currentPage: result.currentPage,
            totalPages: result.totalPages,
          );
        case SignatoryLayerStep.layers:
          final result = await _repository.fetchLayers(
            companyId: company!.id,
            locationId: location!.id,
            policyId: leaveType!.id,
            departmentId: _selectedDepartmentId,
            search: _searchQuery,
            page: page,
            pageSize: _pageSize,
          );
          if (token != _fetchToken) return;
          _layers = result.results;
          meta = (
            currentPage: result.currentPage,
            totalPages: result.totalPages,
          );
      }
      _currentPage = meta.currentPage;
      _totalPages = meta.totalPages;
      _listStatus = currentItemCount == 0
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (error) {
      if (token != _fetchToken) return;
      _listStatus = DataUiStatus.error;
      _listError = error.message ?? 'Failed to load ${step.label}';
    } catch (_) {
      if (token != _fetchToken) return;
      _listStatus = DataUiStatus.error;
      _listError = 'Network error. Please check your connection and try again.';
    }
    notifyListeners();
  }

  Future<void> handleSearch(String value) async {
    _searchQuery = value.trim().isEmpty ? null : value.trim();
    await fetchStep(page: 1, force: true);
  }

  Future<void> clearSearch() async {
    _searchQuery = null;
    await fetchStep(page: 1, force: true);
  }

  Future<void> goToFirstPage() => fetchStep(page: 1, force: true);
  Future<void> goToPreviousPage() =>
      fetchStep(page: (_currentPage ?? 2) - 1, force: true);
  Future<void> goToNextPage() =>
      fetchStep(page: (_currentPage ?? 0) + 1, force: true);
  Future<void> goToLastPage() => fetchStep(page: _totalPages, force: true);
  Future<void> jumpToPage(int page) => fetchStep(page: page, force: true);

  Future<void> changePageSize(int value) async {
    if (_pageSize == value) return;
    _pageSize = value;
    notifyListeners();
    await fetchStep(page: 1, force: true);
  }

  // ── Department filter (layers step only) ────────────────────────────────

  DataUiStatus _filterStatus = DataUiStatus.initial;
  String? _filterError;
  int? _selectedDepartmentId;
  SignatoryLayerDepartmentModel? _selectedDepartment;
  final _filterDepartments = PagedOptionList<SignatoryLayerDepartmentModel>();

  DataUiStatus get filterStatus => _filterStatus;
  String? get filterError => _filterError;
  int? get selectedDepartmentId => _selectedDepartmentId;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount => (_selectedDepartmentId != null ? 1 : 0);

  /// Loaded departments, plus the selected one when a search has pushed it
  /// out of the loaded pages (so the dropdown can still display it).
  List<SignatoryLayerDepartmentModel> get filterDepartments {
    final items = _filterDepartments.items;
    final selected = _selectedDepartment;
    if (selected == null || items.any((d) => d.id == selected.id)) return items;
    return [selected, ...items];
  }

  bool get filterDepartmentsHasMore => _filterDepartments.hasMore;
  bool get filterDepartmentsLoadingMore => _filterDepartments.isLoadingMore;

  Future<void> fetchFilterDepartments() async {
    final company = _selectedCompany;
    final location = _selectedLocation;
    if (company == null || location == null) return;
    _filterStatus = DataUiStatus.loading;
    _filterError = null;
    notifyListeners();
    try {
      final result = await _repository.fetchUtils(
        companyId: company.id,
        locationId: location.id,
        department: true,
      );
      _filterDepartments.setPage(result.departments);
      _filterStatus = DataUiStatus.loaded;
    } on ApiException catch (error) {
      _filterStatus = DataUiStatus.error;
      _filterError = error.message ?? 'Failed to load filters';
    } catch (_) {
      _filterStatus = DataUiStatus.error;
      _filterError =
          'Network error. Please check your connection and try again.';
    }
    notifyListeners();
  }

  PagedOptionFetcher<SignatoryLayerDepartmentModel> get _departmentFetcher {
    return (search, pageParams) async {
      final company = _selectedCompany;
      final location = _selectedLocation;
      if (company == null || location == null) return null;
      try {
        final result = await _repository.fetchUtils(
          companyId: company.id,
          locationId: location.id,
          department: true,
          departmentSearch: search,
          pageParams: pageParams,
        );
        return result.departments;
      } catch (_) {
        return null;
      }
    };
  }

  Future<void> searchFilterDepartments(String query) =>
      _filterDepartments.search(query, _departmentFetcher, notifyListeners);

  Future<void> loadMoreFilterDepartments() =>
      _filterDepartments.loadMore(_departmentFetcher, notifyListeners);

  Future<void> selectDepartment(int? id) async {
    if (id == _selectedDepartmentId) return;
    _selectedDepartmentId = id;
    _selectedDepartment = id == null
        ? null
        : filterDepartments.where((d) => d.id == id).firstOrNull;
    notifyListeners();
    await fetchStep(page: 1, force: true);
  }

  Future<void> resetFilters() async {
    _selectedDepartmentId = null;
    _selectedDepartment = null;
    _searchQuery = null;
    notifyListeners();
    await fetchStep(page: 1, force: true);
  }

  // ── Mutations ───────────────────────────────────────────────────────────

  Future<bool> createLayer(Map<String, dynamic> data) {
    return _mutate(
      () => _repository.create(data),
      success: 'Signatory layer created successfully',
      failure: 'Failed to create signatory layer',
    );
  }

  Future<bool> bulkCreateLayers(Map<String, dynamic> data) {
    return _mutate(
      () => _repository.bulkCreate(data),
      success: 'Signatory layers created successfully',
      failure: 'Failed to create signatory layers',
    );
  }

  Future<bool> updateLayer(int id, Map<String, dynamic> data) {
    return _mutate(
      () => _repository.update(id, data),
      success: 'Signatory layer updated successfully',
      failure: 'Failed to update signatory layer',
    );
  }

  Future<bool> deleteLayer(int id) {
    return _mutate(
      () => _repository.delete(id),
      success: 'Signatory layer deleted successfully',
      failure: 'Failed to delete signatory layer',
    );
  }

  /// Runs a write, toasts the outcome and re-fetches the list on success so
  /// the UI never has to guess what the server did.
  Future<bool> _mutate(
    Future<void> Function() action, {
    required String success,
    required String failure,
  }) async {
    try {
      await action();
      CustomToast.showToast(success, type: ToastType.success);
      if (_step == SignatoryLayerStep.layers) await fetchStep(force: true);
      return true;
    } on ApiException catch (error) {
      CustomToast.showToast(error.message ?? failure, type: ToastType.error);
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    return false;
  }

  // ── Audit history ───────────────────────────────────────────────────────

  DataUiStatus _historyStatus = DataUiStatus.initial;
  String? _historyError;
  AuditHistoryByIdResponse<SignatoryLayerHistoryByIdData>? _historyById;
  int? _historyLayerId;

  DataUiStatus get historyStatus => _historyStatus;
  String? get historyError => _historyError;
  AuditHistoryByIdResponse<SignatoryLayerHistoryByIdData>? get historyById =>
      _historyById;

  Future<void> fetchHistoryById(int id, {bool force = false}) async {
    if (!force &&
        (_historyStatus == DataUiStatus.loading ||
            (_historyStatus == DataUiStatus.loaded && _historyLayerId == id))) {
      return;
    }
    _historyLayerId = id;
    _historyStatus = DataUiStatus.loading;
    _historyError = null;
    notifyListeners();
    try {
      _historyById = await _repository.fetchHistoryById(id);
      _historyStatus = _historyById!.history.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (error) {
      _historyById = null;
      _historyStatus = DataUiStatus.error;
      _historyError = error.message ?? 'Failed to load history';
    } catch (_) {
      _historyById = null;
      _historyStatus = DataUiStatus.error;
      _historyError =
          'Network error. Please check your connection and try again.';
    } finally {
      notifyListeners();
    }
  }

  void clearHistoryById() {
    _historyStatus = DataUiStatus.initial;
    _historyError = null;
    _historyById = null;
    _historyLayerId = null;
  }

  void resetDataAndState() {
    _fetchToken++;
    _permissionStatus = DataUiStatus.initial;
    _hasViewPermission = false;
    _hasCreatePermission = false;
    _hasUpdatePermission = false;
    _hasDeletePermission = false;
    _hasAuditViewPermission = false;
    _hasAuditViewModelPermission = false;
    _step = SignatoryLayerStep.company;
    _selectedCompany = null;
    _selectedLocation = null;
    _selectedLeaveType = null;
    _listStatus = DataUiStatus.initial;
    _listError = null;
    _companies = const [];
    _locations = const [];
    _leaveTypes = const [];
    _layers = const [];
    _searchQuery = null;
    _currentPage = null;
    _totalPages = null;
    _pageSize = PaginationUtils.defaultPageSize;
    _filterStatus = DataUiStatus.initial;
    _filterError = null;
    _selectedDepartmentId = null;
    _selectedDepartment = null;
    _filterDepartments.reset();
    clearHistoryById();
    notifyListeners();
  }
}
