import 'dart:developer';

import 'package:dio/dio.dart' show CancelToken;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../models/projectManagement/boq/boq_management_and_items_models.dart';
import '../../models/projectManagement/boq/boq_utils_models.dart';
import '../../models/utils_company_model.dart';
import '../../repositories/projectManagementRepositories/boq_management_and_items_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../common/paged_list.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

class BoqManagementProvider extends SafeChangeNotifier {
  final BoqManagementRepository _repository;

  BoqManagementProvider({required BoqManagementRepository repository})
    : _repository = repository;

  // Permissions
  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;
  bool _hasEditPermission = false;
  bool _hasDeletePermission = false;
  bool _hasAuditViewPermission = false;
  bool _hasAuditViewModelPermission = false;

  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;
  bool get hasEditPermission => _hasEditPermission;
  bool get hasDeletePermission => _hasDeletePermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;
  bool get hasAuditViewModelPermission => _hasAuditViewModelPermission;

  // Status
  DataUiStatus _utilsStatus = DataUiStatus.initial;
  DataUiStatus _historyByIdStatus = DataUiStatus.initial;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get listStatus => list.status;
  DataUiStatus get historyByIdStatus => _historyByIdStatus;

  // Errors
  String? _utilsError;
  String? _historyByIdError;

  String? get utilsError => _utilsError;
  String? get listError => list.error;
  String? get historyByIdError => _historyByIdError;

  // Utils / filter data
  List<UtilsCompanyModel> _companies = const [];
  List<String> _statuses = const [];
  List<BoqUtilsProjectModel> _filterProjects = const [];
  List<BoqUtilsProjectWorkModel> _filterProjectWorks = const [];

  List<UtilsCompanyModel> get companies => _companies;
  List<String> get statuses => _statuses;
  List<BoqUtilsProjectModel> get filterProjects => _filterProjects;
  List<BoqUtilsProjectWorkModel> get filterProjectWorks => _filterProjectWorks;

  // Filter selections
  String? _selectedCompanyId;
  String? _selectedProjectCode;
  String? _selectedProjectWorkId;
  String? _selectedStatus;

  String? get selectedCompanyId => _selectedCompanyId;
  String? get selectedProjectCode => _selectedProjectCode;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedProjectCode != null ? 1 : 0) +
      (_selectedProjectWorkId != null ? 1 : 0) +
      (_selectedStatus != null ? 1 : 0);
  String? get selectedProjectWorkId => _selectedProjectWorkId;
  String? get selectedStatus => _selectedStatus;

  UtilsCompanyModel? get selectedCompany {
    final id = _selectedCompanyId;
    if (id == null) return null;
    try {
      return _companies.firstWhere((c) => c.id == id);
    } catch (_) {
      return null;
    }
  }

  BoqUtilsProjectModel? get selectedProject {
    final code = _selectedProjectCode;
    if (code == null) return null;
    try {
      return _filterProjects.firstWhere((p) => p.projectCode == code);
    } catch (_) {
      return null;
    }
  }

  BoqUtilsProjectWorkModel? get selectedProjectWork {
    final id = _selectedProjectWorkId;
    if (id == null) return null;
    try {
      return _filterProjectWorks.firstWhere((w) => w.projectWorkId == id);
    } catch (_) {
      return null;
    }
  }

  late final list = PagedList<BoqHeaderListItem>(
    fetch: _fetchPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load BOQ headers',
  );
  String? _currentSearchQuery;

  List<BoqHeaderListItem> get items => list.items;
  String? get currentSearchQuery => _currentSearchQuery;

  // History
  AuditHistoryByIdResponse<BoqHeaderHistoryByIdData>? _historyById;
  String? _lastHistoryByIdId;

  AuditHistoryByIdResponse<BoqHeaderHistoryByIdData>? get historyById =>
      _historyById;

  // ─── Permissions ───────────────────────────────────────────────────────────

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    final permissionProvider = context.read<PermissionsProvider>();

    final results = await permissionProvider.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(
          PermissionFeature.boqManagement,
          PermissionAction.view,
        ),
        PermissionCheckRequest(
          PermissionFeature.boqManagement,
          PermissionAction.create,
        ),
        PermissionCheckRequest(
          PermissionFeature.boqManagement,
          PermissionAction.update,
        ),
        PermissionCheckRequest(
          PermissionFeature.boqManagement,
          PermissionAction.delete,
        ),
        PermissionCheckRequest(
          PermissionFeature.boqManagement,
          PermissionAction.auditView,
        ),
        PermissionCheckRequest(
          PermissionFeature.boqManagement,
          PermissionAction.auditViewModel,
        ),
      ],
      userId:
          permissionProvider.loadedUserId ??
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
    notifyListeners();
  }

  // ─── Utils ─────────────────────────────────────────────────────────────────

  Future<void> fetchUtils({bool force = false}) async {
    if (!force &&
        (_utilsStatus == DataUiStatus.loading ||
            _utilsStatus == DataUiStatus.loaded)) {
      return;
    }

    _utilsStatus = DataUiStatus.loading;
    _utilsError = null;
    notifyListeners();

    try {
      final utils = await _repository.fetchBoqHeaderUtils();
      _companies = utils.companies;
      _statuses = utils.statuses;
      if (_selectedCompanyId == null && _companies.isNotEmpty) {
        _selectedCompanyId = _companies.first.id;
      }
      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(
        e.message ?? 'Failed to load utils',
        name: 'BoqManagementProvider.fetchUtils',
      );
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load companies';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'BoqManagementProvider.fetchUtils.Exception');
      _utilsStatus = DataUiStatus.error;
      _utilsError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> fetchUtilsForCompany(String companyId) async {
    try {
      final utils = await _repository.fetchBoqHeaderUtils(companyId: companyId);
      _filterProjects = utils.projects;
      _filterProjectWorks = const [];
      notifyListeners();
    } on ApiException catch (e) {
      log(
        e.message ?? 'Failed to load company filter data',
        name: 'BoqManagementProvider.fetchUtilsForCompany',
      );
    } catch (e) {
      log(
        e.toString(),
        name: 'BoqManagementProvider.fetchUtilsForCompany.Exception',
      );
    }
  }

  Future<void> fetchUtilsForProject(
    String companyId,
    String projectCode,
  ) async {
    try {
      final utils = await _repository.fetchBoqHeaderUtils(
        companyId: companyId,
        projectCode: projectCode,
      );
      _filterProjectWorks = utils.projectWorks;
      notifyListeners();
    } on ApiException catch (e) {
      log(
        e.message ?? 'Failed to load project works',
        name: 'BoqManagementProvider.fetchUtilsForProject',
      );
    } catch (e) {
      log(
        e.toString(),
        name: 'BoqManagementProvider.fetchUtilsForProject.Exception',
      );
    }
  }

  // For modal use: fetch projects and project works for a company
  Future<List<BoqUtilsProjectModel>> fetchProjectsForCompany(
    String companyId,
  ) async {
    try {
      final utils = await _repository.fetchBoqHeaderUtils(companyId: companyId);
      return utils.projects;
    } catch (_) {
      return const [];
    }
  }

  Future<List<BoqUtilsProjectWorkModel>> fetchProjectWorksForProject(
    String companyId,
    String projectCode,
  ) async {
    try {
      final utils = await _repository.fetchBoqHeaderUtils(
        companyId: companyId,
        projectCode: projectCode,
      );
      return utils.projectWorks;
    } catch (_) {
      return const [];
    }
  }

  // ─── Filter selection ──────────────────────────────────────────────────────

  Future<void> selectCompany(String? id) async {
    _selectedCompanyId = id;
    _selectedProjectCode = null;
    _selectedProjectWorkId = null;
    _filterProjects = const [];
    _filterProjectWorks = const [];
    _currentSearchQuery = null;
    notifyListeners();

    if (id == null) {
      list.reset();
      notifyListeners();
      return;
    }

    await Future.wait([fetchUtilsForCompany(id), fetchBoqHeaders()]);
  }

  Future<void> selectProject(String? code) async {
    _selectedProjectCode = code;
    _selectedProjectWorkId = null;
    _filterProjectWorks = const [];
    _currentSearchQuery = null;
    notifyListeners();

    if (code != null && _selectedCompanyId != null) {
      await fetchUtilsForProject(_selectedCompanyId!, code);
    }
    await fetchBoqHeaders();
  }

  Future<void> selectProjectWork(String? id) async {
    _selectedProjectWorkId = id;
    _currentSearchQuery = null;
    notifyListeners();
    await fetchBoqHeaders();
  }

  Future<void> selectStatus(String? status) async {
    _selectedStatus = status;
    _currentSearchQuery = null;
    notifyListeners();
    await fetchBoqHeaders();
  }

  Future<void> resetFilters() async {
    _selectedProjectCode = null;
    _selectedProjectWorkId = null;
    _selectedStatus = null;
    _filterProjectWorks = const [];
    _currentSearchQuery = null;
    await fetchBoqHeaders();
  }

  // ─── Search ────────────────────────────────────────────────────────────────

  Future<void> handleSearch(String query) async {
    _currentSearchQuery = query.trim().isEmpty ? null : query.trim();
    await fetchBoqHeaders();
  }

  void clearSearch() => handleSearch('');

  // ─── BOQ Headers CRUD ──────────────────────────────────────────────────────

  /// Reads the list from the start, with the filters in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetchBoqHeaders({bool silent = false}) async {
    await list.refresh(silent: silent);
  }

  Future<PageResult<BoqHeaderListItem>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final response = await _repository.fetchBoqHeaders(
      companyId: _selectedCompanyId ?? '',
      projectCode: _selectedProjectCode,
      projectWorkId: _selectedProjectWorkId,
      status: _selectedStatus,
      search: _currentSearchQuery,
      page: page,
      pageSize: pageSize,
      cancelToken: cancel,
    );
    return (
      items: response.results,
      count: response.count,
      totalPages: response.totalPages,
    );
  }

  Future<BoqHeaderDetail?> fetchBoqHeaderById(int id) async {
    try {
      return await _repository.fetchBoqHeaderById(id);
    } on ApiException catch (e) {
      log(
        e.message ?? 'Failed to load BOQ header',
        name: 'BoqManagementProvider.fetchBoqHeaderById',
      );
      CustomToast.showToast(
        e.message ?? 'Failed to load BOQ header details',
        type: ToastType.error,
      );
      return null;
    } catch (e) {
      log(
        e.toString(),
        name: 'BoqManagementProvider.fetchBoqHeaderById.Exception',
      );
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
      return null;
    }
  }

  Future<String?> previewBoqHeaderCode({
    required Map<String, dynamic> data,
  }) async {
    try {
      return await _repository.previewBoqHeaderCode(data: data);
    } on ApiException catch (e) {
      log(
        e.message ?? 'Failed to preview BOQ code',
        name: 'BoqManagementProvider.previewBoqHeaderCode',
      );
      CustomToast.showToast(
        e.message ?? 'Failed to preview BOQ code',
        type: ToastType.error,
      );
      return null;
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
      return null;
    }
  }

  Future<void> createBoqHeader({required Map<String, dynamic> data}) async {
    list.isSaving = true;

    try {
      await _repository.createBoqHeader(data: data);
      CustomToast.showToast(
        'BOQ header created successfully',
        type: ToastType.success,
      );
      list.isSaving = false;
      await fetchBoqHeaders();
    } on ApiException catch (e) {
      log(
        e.message ?? 'Failed to create BOQ header',
        name: 'BoqManagementProvider.createBoqHeader',
      );
      CustomToast.showToast(
        e.message ?? 'Failed to create BOQ header',
        type: ToastType.error,
      );
      list.isSaving = false;
      notifyListeners();
    } catch (e) {
      log(
        e.toString(),
        name: 'BoqManagementProvider.createBoqHeader.Exception',
      );
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
      list.isSaving = false;
      notifyListeners();
    }
  }

  Future<void> updateBoqHeader({
    required int id,
    required Map<String, dynamic> data,
  }) async {
    list.isSaving = true;

    try {
      await _repository.updateBoqHeader(id: id, data: data);
      CustomToast.showToast(
        'BOQ header updated successfully',
        type: ToastType.success,
      );
      list.isSaving = false;
      await fetchBoqHeaders(silent: true);
    } on ApiException catch (e) {
      log(
        e.message ?? 'Failed to update BOQ header',
        name: 'BoqManagementProvider.updateBoqHeader',
      );
      CustomToast.showToast(
        e.message ?? 'Failed to update BOQ header',
        type: ToastType.error,
      );
      list.isSaving = false;
      notifyListeners();
    } catch (e) {
      log(
        e.toString(),
        name: 'BoqManagementProvider.updateBoqHeader.Exception',
      );
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
      list.isSaving = false;
      notifyListeners();
    }
  }

  Future<void> deleteBoqHeader(int id) async {
    list.isSaving = true;

    try {
      final message = await _repository.deleteBoqHeader(id);
      CustomToast.showToast(
        message ?? 'BOQ header deleted successfully',
        type: ToastType.success,
      );
      list.isSaving = false;
      await fetchBoqHeaders(silent: true);
    } on ApiException catch (e) {
      log(
        e.message ?? 'Failed to delete BOQ header',
        name: 'BoqManagementProvider.deleteBoqHeader',
      );
      CustomToast.showToast(
        e.message ?? 'Failed to delete BOQ header',
        type: ToastType.error,
      );
      list.isSaving = false;
      notifyListeners();
    } catch (e) {
      log(
        e.toString(),
        name: 'BoqManagementProvider.deleteBoqHeader.Exception',
      );
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
      list.isSaving = false;
      notifyListeners();
    }
  }

  // ─── History By ID ─────────────────────────────────────────────────────────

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
      final result = await _repository.fetchBoqHeaderHistoryById(int.parse(id));
      _historyById = result;
      _historyByIdStatus = result.history.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (_) {
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }
}
