import 'dart:developer';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/permission_models.dart';
import 'package:nexora/models/requisitionManagement/requisition_list_models.dart';
import 'package:nexora/repositories/requisitionManagementRepositories/requisition_list_repository.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:nexora/utils/permission_registry.dart';
import 'package:nexora/widgets/general/show_toast_message.dart';
import 'package:provider/provider.dart';

import '../../models/utils_company_model.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../../routes/navigation_restorable.dart';

class RequisitionListProvider extends ChangeNotifier
    implements NavigationRestorable {
  final RequisitionListRepository _repository;

  RequisitionListProvider({required RequisitionListRepository repository})
    : _repository = repository;

  // ── Permissions ───────────────────────────────────────────────────────────

  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;
  bool _hasEditPermission = false;
  bool _hasDeletePermission = false;
  bool _hasAuditViewPermission = false;
  bool _hasAuditViewModelPermission = false;
  bool _hasRaiseRequisitionForPoPermission = false;

  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;
  bool get hasEditPermission => _hasEditPermission;
  bool get hasDeletePermission => _hasDeletePermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;
  bool get hasAuditViewModelPermission => _hasAuditViewModelPermission;
  bool get hasRaiseRequisitionForPoPermission =>
      _hasRaiseRequisitionForPoPermission;

  Future<void> checkActionPermissions({
    bool? forceRefresh,
    required BuildContext context,
  }) async {
    _listStatus = DataUiStatus.loading;
    notifyListeners();

    final permissionProvider = context.read<PermissionsProvider>();
    final results = await permissionProvider.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(
          PermissionFeature.requisitionList,
          PermissionAction.view,
        ),
        PermissionCheckRequest(
          PermissionFeature.requisitionList,
          PermissionAction.create,
        ),
        PermissionCheckRequest(
          PermissionFeature.requisitionList,
          PermissionAction.update,
        ),
        PermissionCheckRequest(
          PermissionFeature.requisitionList,
          PermissionAction.delete,
        ),
        PermissionCheckRequest(
          PermissionFeature.requisitionList,
          PermissionAction.auditView,
        ),
        PermissionCheckRequest(
          PermissionFeature.requisitionList,
          PermissionAction.auditViewModel,
        ),
        PermissionCheckRequest(
          PermissionFeature.raisedRequisitionsForPurchase,
          PermissionAction.create,
        ),
      ],
      userId:
          permissionProvider.loadedUserId ??
          context.read<AuthProvider>().currentUser!.username,
      forceRefresh: forceRefresh ?? false,
    );

    for (var result in results) {
      if (result.feature == PermissionFeature.requisitionList) {
        switch (result.action) {
          case PermissionAction.view:
            _hasViewPermission = result.allowed;
            break;
          case PermissionAction.create:
            _hasCreatePermission = result.allowed;
            break;
          case PermissionAction.update:
            _hasEditPermission = result.allowed;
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
      if (result.feature == PermissionFeature.raisedRequisitionsForPurchase) {
        _hasRaiseRequisitionForPoPermission = result.allowed;
      }
    }

    _listStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  // ── Statuses ──────────────────────────────────────────────────────────────

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  DataUiStatus _listStatus = DataUiStatus.initial;
  DataUiStatus _historyByIdStatus = DataUiStatus.initial;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get listStatus => _listStatus;
  DataUiStatus get historyByIdStatus => _historyByIdStatus;

  // ── Errors ────────────────────────────────────────────────────────────────

  String? _utilsError;
  String? _listError;
  String? _historyByIdError;

  String? get utilsError => _utilsError;
  String? get listError => _listError;
  String? get historyByIdError => _historyByIdError;

  // ── Utils data ────────────────────────────────────────────────────────────

  RequisitionInfoUtils? _infoUtils;
  List<UtilsCompanyModel> _filterCompanies = const [];
  Map<String, String> _statusMap = {};
  Map<String, String> _priorityMap = {};
  List<RequisitionProjectModel> _filterProjects = const [];
  List<RequisitionUtilsEmployeeModel> _filterEmployees = const [];

  RequisitionInfoUtils? get infoUtils => _infoUtils;
  List<UtilsCompanyModel> get filterCompanies => _filterCompanies;
  Map<String, String> get statusMap => _statusMap;
  Map<String, String> get priorityMap => _priorityMap;
  List<RequisitionProjectModel> get filterProjects => _filterProjects;
  List<RequisitionUtilsEmployeeModel> get filterEmployees => _filterEmployees;

  // ── Filter selections ─────────────────────────────────────────────────────

  String? _selectedCompanyId;
  String? _selectedProjectCode;
  String? _selectedStatus;
  String? _selectedPriority;
  String? _selectedCreatedById;
  String? _dateFrom;
  String? _dateTo;

  String? get selectedCompanyId => _selectedCompanyId;
  String? get selectedProjectCode => _selectedProjectCode;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedProjectCode != null ? 1 : 0) +
      (_selectedPriority != null ? 1 : 0) +
      (_selectedCreatedById != null ? 1 : 0) +
      (_selectedStatus != null ? 1 : 0) +
      (_dateFrom != null ? 1 : 0) +
      (_dateTo != null ? 1 : 0);
  String? get selectedStatus => _selectedStatus;
  String? get selectedPriority => _selectedPriority;
  String? get selectedCreatedById => _selectedCreatedById;
  String? get dateFrom => _dateFrom;
  String? get dateTo => _dateTo;

  UtilsCompanyModel? get selectedCompany {
    final id = _selectedCompanyId;
    if (id == null) return null;
    try {
      return _filterCompanies.firstWhere((c) => c.id == id);
    } catch (_) {
      return null;
    }
  }

  // ── List data ─────────────────────────────────────────────────────────────

  List<RequisitionListItemModel> _requisitions = const [];
  List<RequisitionListItemModel> get requisitions => _requisitions;

  RequisitionStatisticsModel? _statistics;
  RequisitionStatisticsModel? get statistics => _statistics;

  int? _currentPage;
  int? _totalPages;
  int _pageSize = 20;
  int? get currentPage => _currentPage;
  int? get totalPages => _totalPages;
  int get pageSize => _pageSize;

  bool get canGoPrevious => _currentPage != null && _currentPage! > 1;
  bool get canGoNext =>
      _currentPage != null &&
      _totalPages != null &&
      _currentPage! < _totalPages!;

  // ── History ───────────────────────────────────────────────────────────────

  AuditHistoryByIdResponse<RequisitionHistoryByIdData>? _historyById;
  String? _lastHistoryByIdId;

  AuditHistoryByIdResponse<RequisitionHistoryByIdData>? get historyById =>
      _historyById;

  // ── Utils ─────────────────────────────────────────────────────────────────

  Future<void> fetchUtils() async {
    if (_utilsStatus == DataUiStatus.loading) return;
    _utilsStatus = DataUiStatus.loading;
    _utilsError = null;
    notifyListeners();

    try {
      RequisitionInfoUtils infoUtils = await _repository.fetchInformationUtils(
        companyId: _selectedCompanyId,
      );

      _infoUtils = infoUtils;
      _filterCompanies = infoUtils.companies;
      _statusMap = infoUtils.requisitionStatus;
      _priorityMap = infoUtils.requisitionPriority;
      _filterProjects = infoUtils.projects;
      _filterEmployees = infoUtils.employees;

      if (_selectedCompanyId == null && _filterCompanies.isNotEmpty) {
        _selectedCompanyId = _filterCompanies.first.id;
        infoUtils = await _repository.fetchInformationUtils(
          companyId: _selectedCompanyId,
        );
        _filterCompanies = infoUtils.companies;
        _statusMap = infoUtils.requisitionStatus;
        _priorityMap = infoUtils.requisitionPriority;
        _filterProjects = infoUtils.projects;
        _filterEmployees = infoUtils.employees;
      }

      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(
        e.message ?? 'Failed to load utils',
        name: 'RequisitionListProvider.fetchUtils',
      );
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load filter data';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'RequisitionListProvider.fetchUtils');
      _utilsStatus = DataUiStatus.error;
      _utilsError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<RequisitionInfoUtils> fetchUtilsForModal({
    String? companyId,
    String? projectCode,
  }) async {
    return _repository.fetchInformationUtils(
      companyId: companyId,
      projectCode: projectCode,
    );
  }

  // ── Filter selection methods ───────────────────────────────────────────────

  Future<void> selectCompany(String? id) async {
    if (id == _selectedCompanyId) return;
    _selectedCompanyId = id;
    notifyListeners();
    await fetchRequisitions();
  }

  Future<void> selectProject(String? code) async {
    if (code == _selectedProjectCode) return;
    _selectedProjectCode = code;
    notifyListeners();
    await fetchRequisitions();
  }

  Future<void> selectStatus(String? key) async {
    if (key == _selectedStatus) return;
    _selectedStatus = key;
    notifyListeners();
    await fetchRequisitions();
  }

  Future<void> selectPriority(String? key) async {
    if (key == _selectedPriority) return;
    _selectedPriority = key;
    notifyListeners();
    await fetchRequisitions();
  }

  Future<void> selectCreatedBy(String? id) async {
    if (id == _selectedCreatedById) return;
    _selectedCreatedById = id;
    notifyListeners();
    await fetchRequisitions();
  }

  Future<void> selectDateFrom(String? date) async {
    if (date == _dateFrom) return;
    _dateFrom = date;
    notifyListeners();
    await fetchRequisitions();
  }

  Future<void> selectDateTo(String? date) async {
    if (date == _dateTo) return;
    _dateTo = date;
    notifyListeners();
    await fetchRequisitions();
  }

  Future<void> resetFilters() async {
    _selectedCompanyId = null;
    _selectedProjectCode = null;
    _selectedStatus = null;
    _selectedPriority = null;
    _selectedCreatedById = null;
    _dateFrom = null;
    _dateTo = null;

    final firstCompany = filterCompanies.firstOrNull;
    if (firstCompany != null) {
      _selectedCompanyId = firstCompany.id;
    }

    notifyListeners();
    await fetchRequisitions();
  }

  // ── Search ────────────────────────────────────────────────────────────────

  Future<void> handleSearch(String query) async {
    if (query.isEmpty) {
      await fetchRequisitions();
      return;
    }
    await fetchRequisitions(searchQuery: query);
  }

  void clearSearch() {
    fetchRequisitions();
  }

  // ── Pagination ────────────────────────────────────────────────────────────

  Future<void> goToFirstPage() async {
    if (_currentPage == 1) return;
    await fetchRequisitions(page: 1);
  }

  Future<void> goToPreviousPage() async {
    if (!canGoPrevious) return;
    await fetchRequisitions(page: _currentPage! - 1);
  }

  Future<void> goToNextPage() async {
    if (!canGoNext) return;
    await fetchRequisitions(page: _currentPage! + 1);
  }

  Future<void> goToLastPage() async {
    if (_currentPage == _totalPages) return;
    await fetchRequisitions(page: _totalPages);
  }

  Future<void> jumpToPage(int page) async {
    if (_totalPages == null || page < 1 || page > _totalPages!) return;
    await fetchRequisitions(page: page);
  }

  Future<void> changePageSize(int pageSize) async {
    if (_pageSize == pageSize) return;
    _pageSize = pageSize;
    notifyListeners();
    await fetchRequisitions(page: 1);
  }

  // ── CRUD ──────────────────────────────────────────────────────────────────

  Future<void> fetchRequisitions({String? searchQuery, int? page}) async {
    final restoredPage = _takeRestoredPage();
    if (page == null && restoredPage != null && restoredPage != 1) {
      await fetchRequisitions(searchQuery: searchQuery, page: restoredPage);
      // The data may have shrunk since the page was left.
      if (_listStatus == DataUiStatus.error) {
        await fetchRequisitions(searchQuery: searchQuery, page: 1);
      }
      return;
    }
    if (_listStatus == DataUiStatus.loading) return;
    _listStatus = DataUiStatus.loading;
    _listError = null;

    try {
      final response = await _repository.fetchRequisitions(
        company: _selectedCompanyId,
        project: _selectedProjectCode,
        status: _selectedStatus,
        priority: _selectedPriority,
        createdBy: _selectedCreatedById,
        dateFrom: _dateFrom,
        dateTo: _dateTo,
        search: searchQuery,
        page: page,
        pageSize: _pageSize,
      );
      _requisitions = response.results;
      _statistics = response.statistics;
      _currentPage = response.pagination.currentPage;
      _totalPages = response.pagination.totalPages;
      _listStatus = response.results.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(
        e.message ?? 'Failed to load requisitions',
        name: 'RequisitionListProvider.fetchRequisitions.ApiException',
      );
      _listStatus = DataUiStatus.error;
      _listError = e.message ?? 'Failed to load requisitions';
      notifyListeners();
    } catch (e) {
      log(
        e.toString(),
        name: 'RequisitionListProvider.fetchRequisitions.Exception',
      );
      _listStatus = DataUiStatus.error;
      _listError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> createRequisition(Map<String, dynamic> data) async {
    _listStatus = DataUiStatus.loading;
    notifyListeners();

    try {
      await _repository.createRequisition(data);
      CustomToast.showToast(
        'Requisition created successfully',
        type: ToastType.success,
      );
      _listStatus = DataUiStatus.loaded;
      await fetchRequisitions();
    } on ApiException catch (e) {
      log(
        e.message ?? 'Failed to create requisition',
        name: 'RequisitionListProvider.createRequisition',
      );
      _listStatus = DataUiStatus.loaded;
      CustomToast.showToast(
        e.message ?? 'Failed to create requisition',
        type: ToastType.error,
      );
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'RequisitionListProvider.createRequisition');
      _listStatus = DataUiStatus.loaded;
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
      notifyListeners();
    }
  }

  Future<void> deleteRequisition(String id) async {
    _listStatus = DataUiStatus.loading;
    notifyListeners();

    try {
      final message = await _repository.deleteRequisition(id);
      CustomToast.showToast(message, type: ToastType.success);
      _listStatus = DataUiStatus.loaded;
      await fetchRequisitions();
    } on ApiException catch (e) {
      log(
        e.message ?? 'Failed to delete requisition',
        name: 'RequisitionListProvider.deleteRequisition',
      );
      _listStatus = DataUiStatus.loaded;
      CustomToast.showToast(
        e.message ?? 'Failed to delete requisition',
        type: ToastType.error,
      );
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'RequisitionListProvider.deleteRequisition');
      _listStatus = DataUiStatus.loaded;
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
      notifyListeners();
    }
  }

  // ── History ───────────────────────────────────────────────────────────────

  Future<void> fetchHistoryById({
    required String id,
    bool force = false,
  }) async {
    if (!force &&
        (_historyByIdStatus == DataUiStatus.loading ||
            (_historyByIdStatus == DataUiStatus.loaded &&
                _lastHistoryByIdId == id))) {
      return;
    }

    _lastHistoryByIdId = id;
    _historyByIdStatus = DataUiStatus.loading;
    _historyByIdError = null;
    notifyListeners();

    try {
      final result = await _repository.fetchRequisitionHistoryById(id);
      _historyById = result;
      _historyByIdStatus = result.history.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(
        e.message ?? 'Failed to load history',
        name: 'RequisitionListProvider.fetchHistoryById',
      );
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'RequisitionListProvider.fetchHistoryById');
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<RequisitionLinesByRequisitionResponse> fetchRequisitionLines(
    String id,
  ) {
    return _repository.fetchRequisitionLinesByRequisition(id);
  }

  Future<RaisedForPoResponse> raiseRequisitionForPo({
    required String requisitionId,
    required List<String> lineItemIds,
    required bool raiseEntire,
    required String remarks,
  }) {
    return _repository.raiseRequisitionForPo(
      requisitionId: requisitionId,
      lineItemIds: lineItemIds,
      raiseEntire: raiseEntire,
      remarks: remarks,
    );
  }
  // ── Back navigation ───────────────────────────────────────────────────────

  /// The page the list was on, used once by the first list fetch after a
  /// restore (a page that no longer exists falls back to the first).
  int? _restoredPage;

  int? _takeRestoredPage() {
    final page = _restoredPage;
    _restoredPage = null;
    return page;
  }

  @override
  Map<String, Object?>? captureNavigationState() {
    return {
      'page': _currentPage ?? _restoredPage,
      'company': _selectedCompanyId,
      'project': _selectedProjectCode,
      'status': _selectedStatus,
      'priority': _selectedPriority,
      'createdBy': _selectedCreatedById,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as String?;
    _selectedProjectCode = state['project'] as String?;
    _selectedStatus = state['status'] as String?;
    _selectedPriority = state['priority'] as String?;
    _selectedCreatedById = state['createdBy'] as String?;
    _restoredPage = state['page'] as int?;
    notifyListeners();
  }

  void resetDataAndState() {
    _restoredPage = null;
    _requisitions = const [];
    _statistics = null;
    _listStatus = DataUiStatus.initial;
    _listError = null;
    _currentPage = null;
    _totalPages = null;
    _selectedCompanyId = null;
    _selectedProjectCode = null;
    _selectedStatus = null;
    _selectedPriority = null;
    _selectedCreatedById = null;
    _dateFrom = null;
    _dateTo = null;
    _filterCompanies = const [];
    _filterProjects = const [];
    _filterEmployees = const [];
    _statusMap = {};
    _priorityMap = {};
    _infoUtils = null;
    _utilsStatus = DataUiStatus.initial;
    _utilsError = null;
    _historyById = null;
    _historyByIdStatus = DataUiStatus.initial;
    _historyByIdError = null;
    _lastHistoryByIdId = null;
    _hasViewPermission = false;
    _hasCreatePermission = false;
    _hasEditPermission = false;
    _hasDeletePermission = false;
    _hasAuditViewPermission = false;
    _hasAuditViewModelPermission = false;
    _hasRaiseRequisitionForPoPermission = false;
    notifyListeners();
  }
}
