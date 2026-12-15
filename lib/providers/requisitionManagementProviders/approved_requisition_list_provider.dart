import 'dart:developer';

import 'package:dio/dio.dart' show CancelToken;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:intl/intl.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/permission_models.dart';
import 'package:nexora/models/requisitionManagement/requisition_list_models.dart';
import 'package:nexora/repositories/requisitionManagementRepositories/requisition_list_repository.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:nexora/utils/permission_registry.dart';
import 'package:provider/provider.dart';

import '../../models/utils_company_model.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../../routes/navigation_restorable.dart';
import '../common/paged_list.dart';

String _isoNow() => DateFormat("yyyy-MM-dd'T'HH:mm:ss").format(DateTime.now());

class ApprovedRequisitionListProvider extends ChangeNotifier
    implements NavigationRestorable {
  final RequisitionListRepository _repository;

  ApprovedRequisitionListProvider({
    required RequisitionListRepository repository,
  }) : _repository = repository,
       _approvalDateTo = _isoNow();

  // ── Permissions ───────────────────────────────────────────────────────────

  bool _hasViewPermission = false;
  bool _hasAuditViewPermission = false;
  bool _hasAuditViewModelPermission = false;
  bool _hasDeletePermission = false;
  bool _hasRaiseRequisitionForPoPermission = false;

  bool get hasViewPermission => _hasViewPermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;
  bool get hasAuditViewModelPermission => _hasAuditViewModelPermission;
  bool get hasDeletePermission => _hasDeletePermission;
  bool get hasRaiseRequisitionForPoPermission =>
      _hasRaiseRequisitionForPoPermission;

  Future<void> checkActionPermissions({
    bool? forceRefresh,
    required BuildContext context,
  }) async {
    final permissionProvider = context.read<PermissionsProvider>();
    final results = await permissionProvider.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(
          PermissionFeature.requisitionList,
          PermissionAction.view,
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
          PermissionFeature.requisitionList,
          PermissionAction.delete,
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
          case PermissionAction.auditView:
            _hasAuditViewPermission = result.allowed;
            break;
          case PermissionAction.auditViewModel:
            _hasAuditViewModelPermission = result.allowed;
            break;
          case PermissionAction.delete:
            _hasDeletePermission = result.allowed;
            break;

          default:
            break;
        }
      }
      if (result.feature == PermissionFeature.raisedRequisitionsForPurchase) {
        _hasRaiseRequisitionForPoPermission = result.allowed;
      }
    }
    notifyListeners();
  }

  // ── Statuses ──────────────────────────────────────────────────────────────

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  DataUiStatus _historyByIdStatus = DataUiStatus.initial;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get listStatus => list.status;
  DataUiStatus get historyByIdStatus => _historyByIdStatus;

  // ── Errors ────────────────────────────────────────────────────────────────

  String? _utilsError;
  String? _historyByIdError;

  String? get utilsError => _utilsError;
  String? get listError => list.error;
  String? get historyByIdError => _historyByIdError;

  // ── Utils data ────────────────────────────────────────────────────────────

  RequisitionInfoUtils? _infoUtils;
  List<UtilsCompanyModel> _filterCompanies = const [];
  Map<String, String> _priorityMap = {};
  List<RequisitionProjectModel> _filterProjects = const [];

  RequisitionInfoUtils? get infoUtils => _infoUtils;
  List<UtilsCompanyModel> get filterCompanies => _filterCompanies;
  Map<String, String> get priorityMap => _priorityMap;
  List<RequisitionProjectModel> get filterProjects => _filterProjects;

  // ── Filter selections ─────────────────────────────────────────────────────

  String? _selectedCompanyId;
  String? _selectedProjectCode;
  String? _selectedPriority;
  bool? _selectedRaisedForPo;
  String? _approvalDateFrom;
  String _approvalDateTo;

  String? get selectedCompanyId => _selectedCompanyId;
  String? get selectedProjectCode => _selectedProjectCode;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedProjectCode != null ? 1 : 0) +
      (_selectedPriority != null ? 1 : 0) +
      (_selectedRaisedForPo != null ? 1 : 0);
  String? get selectedPriority => _selectedPriority;
  bool? get selectedRaisedForPo => _selectedRaisedForPo;
  String? get approvalDateFrom => _approvalDateFrom;
  String get approvalDateTo => _approvalDateTo;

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

  late final list = PagedList<RequisitionListItemModel>(
    fetch: _fetchPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load requisitions',
  );
  String? _searchQuery;
  List<RequisitionListItemModel> get requisitions => list.items;

  RequisitionStatisticsModel? _statistics;
  RequisitionStatisticsModel? get statistics => _statistics;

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
      final infoUtils = await _repository.fetchInformationUtils(
        companyId: _selectedCompanyId,
      );

      _infoUtils = infoUtils;
      _filterCompanies = infoUtils.companies;
      _priorityMap = infoUtils.requisitionPriority;
      _filterProjects = infoUtils.projects;

      if (_selectedCompanyId == null && _filterCompanies.isNotEmpty) {
        _selectedCompanyId = _filterCompanies.first.id;
      }

      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(
        e.message ?? 'Failed to load utils',
        name: 'ApprovedRequisitionListProvider.fetchUtils',
      );
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load filter data';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'ApprovedRequisitionListProvider.fetchUtils');
      _utilsStatus = DataUiStatus.error;
      _utilsError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
    }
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

  Future<void> selectPriority(String? key) async {
    if (key == _selectedPriority) return;
    _selectedPriority = key;
    notifyListeners();
    await fetchRequisitions();
  }

  Future<void> selectRaisedForPo(bool? value) async {
    if (value == _selectedRaisedForPo) return;
    _selectedRaisedForPo = value;
    notifyListeners();
    await fetchRequisitions();
  }

  Future<void> selectApprovalDateFrom(String? dateTime) async {
    if (dateTime == _approvalDateFrom) return;
    _approvalDateFrom = dateTime;
    notifyListeners();
    await fetchRequisitions();
  }

  Future<void> selectApprovalDateTo(String dateTime) async {
    if (dateTime == _approvalDateTo) return;
    _approvalDateTo = dateTime;
    notifyListeners();
    await fetchRequisitions();
  }

  Future<void> resetFilters() async {
    _selectedCompanyId = null;
    _selectedProjectCode = null;
    _selectedPriority = null;
    _selectedRaisedForPo = null;
    _approvalDateFrom = null;
    _approvalDateTo = _isoNow();

    final firstCompany = _filterCompanies.firstOrNull;
    if (firstCompany != null) {
      _selectedCompanyId = firstCompany.id;
    }

    notifyListeners();
    await fetchRequisitions();
  }

  // ── Search ────────────────────────────────────────────────────────────────

  Future<void> handleSearch(String query) async {
    _searchQuery = query.trim().isEmpty ? null : query.trim();
    await fetchRequisitions();
  }

  void clearSearch() => handleSearch('');

  // ── Fetch ─────────────────────────────────────────────────────────────────

  /// Reads the list from the start, with the filters in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetchRequisitions({bool silent = false}) async {
    await list.refresh(silent: silent);
  }

  Future<PageResult<RequisitionListItemModel>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final response = await _repository.fetchRequisitions(
      company: _selectedCompanyId,
      project: _selectedProjectCode,
      status: 'Approved',
      priority: _selectedPriority,
      raisedForPo: _selectedRaisedForPo,
      approvalDateFrom: _approvalDateFrom,
      approvalDateTo: _approvalDateTo,
      search: _searchQuery,
      page: page,
      pageSize: pageSize,
      cancelToken: cancel,
    );
    if (!cancel.isCancelled) {
      _statistics = response.statistics;
    }
    return (
      items: response.results,
      count: response.pagination.totalCount,
      totalPages: response.pagination.totalPages,
    );
  }

  Future<void> deleteRequisition(String id) async {
    list.isSaving = true;

    try {
      final message = await _repository.deleteRequisition(id);
      CustomToast.showToast(message, type: ToastType.success);
      list.isSaving = false;
      await fetchRequisitions(silent: true);
    } on ApiException catch (e) {
      log(
        e.message ?? 'Failed to delete requisition',
        name: 'RequisitionListProvider.deleteRequisition',
      );
      list.isSaving = false;
      CustomToast.showToast(
        e.message ?? 'Failed to delete requisition',
        type: ToastType.error,
      );
    } catch (e) {
      log(e.toString(), name: 'RequisitionListProvider.deleteRequisition');
      list.isSaving = false;
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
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
        name: 'ApprovedRequisitionListProvider.fetchHistoryById',
      );
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (e) {
      log(
        e.toString(),
        name: 'ApprovedRequisitionListProvider.fetchHistoryById',
      );
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }
  // ── Back navigation ───────────────────────────────────────────────────────

  @override
  Map<String, Object?>? captureNavigationState() {
    return {
      'company': _selectedCompanyId,
      'project': _selectedProjectCode,
      'priority': _selectedPriority,
      'raisedForPo': _selectedRaisedForPo,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as String?;
    _selectedProjectCode = state['project'] as String?;
    _selectedPriority = state['priority'] as String?;
    _selectedRaisedForPo = state['raisedForPo'] as bool?;
    notifyListeners();
  }

  void resetDataAndState() {
    list.reset();
    _searchQuery = null;
    _statistics = null;
    _selectedCompanyId = null;
    _selectedProjectCode = null;
    _selectedPriority = null;
    _selectedRaisedForPo = null;
    _approvalDateFrom = null;
    _approvalDateTo = _isoNow();
    _filterCompanies = const [];
    _filterProjects = const [];
    _priorityMap = {};
    _infoUtils = null;
    _utilsStatus = DataUiStatus.initial;
    _utilsError = null;
    _historyById = null;
    _historyByIdStatus = DataUiStatus.initial;
    _historyByIdError = null;
    _lastHistoryByIdId = null;
    _hasViewPermission = false;
    _hasAuditViewPermission = false;
    _hasAuditViewModelPermission = false;
    _hasDeletePermission = false;
    _hasRaiseRequisitionForPoPermission = false;
    notifyListeners();
  }
}
