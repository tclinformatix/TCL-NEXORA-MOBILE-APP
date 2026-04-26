import 'dart:developer';

import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/projectManagementRepositories/boq_management_and_items_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';

enum BoqLineItemsStatus { initial, loading, loaded, empty, error }

class BoqHeaderLineItemsProvider extends ChangeNotifier {
  final BoqManagementRepository _repository;

  BoqHeaderLineItemsProvider({required BoqManagementRepository repository})
      : _repository = repository;

  // BOQ header context
  int? _selectedBoqHeaderId;
  int? _selectedBoqHeaderIdForModal;
  String? _selectedCompanyId;

  List<BoqCompany> _companies = const [];
  List<BoqCompany> get companies => _companies;

  int? get selectedBoqHeaderId => _selectedBoqHeaderId;
  int? get selectedBoqHeaderIdForModal => _selectedBoqHeaderIdForModal;

  BoqLineItemBoqHeader? get selectedBoqHeader {
    if (_selectedBoqHeaderId == null) {
      return null;
    }
    return _boqHeaders.where((h) => h.pk == _selectedBoqHeaderId).firstOrNull;
  }
  BoqLineItemBoqHeader? get selectedBoqHeaderForModal {
    if (_selectedBoqHeaderIdForModal == null) {
      return null;
    }
    return _boqHeadersForModal.where((h) => h.pk == _selectedBoqHeaderIdForModal).firstOrNull;
  }

  String? get selectedCompanyId => _selectedCompanyId;
  BoqCompany? get selectedCompany {
    final id = _selectedCompanyId;
    if (id == null) return null;
    try {
      return _companies.firstWhere((c) => c.id == id);
    } catch (_) {
      return null;
    }
  }

  bool _isCompanyItemsPage = false;
  bool get isCompanyItemsPage => _isCompanyItemsPage;

  // Permissions (boq-items)
  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;
  bool _hasEditPermission = false;
  bool _hasDeletePermission = false;
  bool _hasAuditViewPermission = false;
  bool _hasAuditViewModelPermission = false;

  // Permissions (boq-management header)
  bool _hasHeaderViewPermission = false;
  bool _hasHeaderEditPermission = false;

  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;
  bool get hasEditPermission => _hasEditPermission;
  bool get hasDeletePermission => _hasDeletePermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;
  bool get hasAuditViewModelPermission => _hasAuditViewModelPermission;
  bool get hasHeaderViewPermission => _hasHeaderViewPermission;
  bool get hasHeaderEditPermission => _hasHeaderEditPermission;

  // Status
  BoqLineItemsStatus _utilsStatus = BoqLineItemsStatus.initial;
  BoqLineItemsStatus _headerStatus = BoqLineItemsStatus.initial;
  BoqLineItemsStatus _listStatus = BoqLineItemsStatus.initial;
  BoqLineItemsStatus _modelHistoryStatus = BoqLineItemsStatus.initial;
  BoqLineItemsStatus _historyByIdStatus = BoqLineItemsStatus.initial;

  BoqLineItemsStatus get utilsStatus => _utilsStatus;
  BoqLineItemsStatus get headerStatus => _headerStatus;
  BoqLineItemsStatus get listStatus => _listStatus;
  BoqLineItemsStatus get modelHistoryStatus => _modelHistoryStatus;
  BoqLineItemsStatus get historyByIdStatus => _historyByIdStatus;

  // Errors
  String? _utilsError;
  String? _headerError;
  String? _listError;
  String? _modelHistoryError;
  String? _historyByIdError;

  String? get utilsError => _utilsError;
  String? get headerError => _headerError;
  String? get listError => _listError;
  String? get modelHistoryError => _modelHistoryError;
  String? get historyByIdError => _historyByIdError;

  // Header
  BoqHeaderDetail? _headerDetail;
  BoqHeaderDetail? get headerDetail => _headerDetail;

  // Utils
  List<String> _headerStatuses = const [];
  List<BoqWorkBreakdownUtils> _workBreakdowns = const [];
  List<BoqWorkBreakdownUtils> _workBreakdownsForModal = const [];
  List<BoqLineItemUnit> _units = const [];
  List<BoqLineItemUnit> _unitsForModal = const [];
  List<BoqLineItemProject> _projects = const [];
  List<BoqLineItemProject> _projectsForModal = const [];
  List<BoqLineItemBoqHeader> _boqHeaders = const [];
  List<BoqLineItemBoqHeader> _boqHeadersForModal = const [];

  String? _selectedProjectCode;
  String? _selectedProjectCodeForModal;
  int? _selectedWorkBreakdownId;
  int? _selectedWorkBreakdownIdForModal;
  String? _selectedUnitId;
  String? _selectedUnitIdForModal;

  String? get selectedProjectCode => _selectedProjectCode;
  String? get selectedProjectCodeForModal => _selectedProjectCodeForModal;

  BoqLineItemProject? get selectedProject {
    final code = _selectedProjectCode;
    if (code == null) return null;
    return _projects.where((p) => p.code == code).firstOrNull;
  }
  BoqLineItemProject? get selectedProjectForModal {
    final code = _selectedProjectCodeForModal;
    if (code == null) return null;
    return _projectsForModal.where((p) => p.code == code).firstOrNull;
  }

  int? get selectedWorkBreakdownId => _selectedWorkBreakdownId;
  int? get selectedWorkBreakdownIdForModal => _selectedWorkBreakdownIdForModal;

  BoqWorkBreakdownUtils? get selectedWorkBreakdown {
    if (_selectedWorkBreakdownId == null) return null;
    return _workBreakdowns.where((e) => e.pk == _selectedWorkBreakdownId).firstOrNull;
  }
  BoqWorkBreakdownUtils? get selectedWorkBreakdownForModal {
    if (_selectedWorkBreakdownIdForModal == null) return null;
    return _workBreakdownsForModal.where((e) => e.pk == _selectedWorkBreakdownIdForModal).firstOrNull;
  }

  String? get selectedUnitId => _selectedUnitId;
  String? get selectedUnitIdForModal => _selectedUnitIdForModal;

  BoqLineItemUnit? get selectedUnit {
    if (_selectedUnitId == null) return null;
    return _units.where((e) => e.pk == _selectedUnitId).firstOrNull;
  }
  BoqLineItemUnit? get selectedUnitForModal {
    if (_selectedUnitIdForModal == null) return null;
    return _unitsForModal
        .where((e) => e.pk == _selectedUnitIdForModal)
        .firstOrNull;
  }

  List<String> get headerStatuses => _headerStatuses;
  List<BoqWorkBreakdownUtils> get workBreakdowns => _workBreakdowns;
  List<BoqLineItemUnit> get units => _units;
  List<BoqLineItemProject> get projects => _projects;
  List<BoqLineItemBoqHeader> get boqHeaders => _boqHeaders;
  List<BoqWorkBreakdownUtils> get workBreakdownsForModal => _workBreakdownsForModal;
  List<BoqLineItemUnit> get unitsForModal => _unitsForModal;
  List<BoqLineItemProject> get projectsForModal => _projectsForModal;
  List<BoqLineItemBoqHeader> get boqHeadersForModal => _boqHeadersForModal;

  // Pagination
  int? _currentPage;
  int? _totalPages;

  int? get currentPage => _currentPage;
  int? get totalPages => _totalPages;

  bool get canGoPrevious => _currentPage != null && _currentPage! > 1;
  bool get canGoNext =>
      _currentPage != null && _totalPages != null && _currentPage! < _totalPages!;

  // List
  List<BoqLineItemListItem> _items = const [];
  List<BoqLineItemListItem>? _localSearchResults;
  String? _currentSearchQuery;

  List<BoqLineItemListItem> get items => _localSearchResults ?? _items;
  String? get currentSearchQuery => _currentSearchQuery;

  // History
  AuditHistoryResponse? _modelHistory;
  AuditHistoryByIdResponse<BoqLineItemHistoryByIdData>? _historyById;
  String? _lastHistoryByIdId;

  AuditHistoryResponse? get modelHistory => _modelHistory;
  AuditHistoryByIdResponse<BoqLineItemHistoryByIdData>? get historyById => _historyById;

  // ─── Initialize ────────────────────────────────────────────────────────────

  Future<void> initialize({
    required bool isCompanyItemsPage,
    required int? boqHeaderId,
    required String? companyId,
    required BuildContext context,
  }) async {
    _isCompanyItemsPage = isCompanyItemsPage;

    _selectedCompanyId = companyId;
    _selectedBoqHeaderId = boqHeaderId;

    _items = const [];
    _localSearchResults = null;
    _currentSearchQuery = null;
    _headerDetail = null;
    _utilsStatus = BoqLineItemsStatus.initial;
    _headerStatus = BoqLineItemsStatus.initial;
    _listStatus = BoqLineItemsStatus.initial;

    await checkActionPermissions(context: context);

    if (hasViewPermission) {
      await fetchUtils();
      await Future.wait([
        fetchHeaderDetail(),
        fetchLineItems(),
      ]);
    }
  }

  // ─── Permissions ───────────────────────────────────────────────────────────

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    final permissionProvider = context.read<PermissionsProvider>();
    final userId =
        permissionProvider.loadedUserId ?? context.read<AuthProvider>().currentUser!.username;

    final results = await permissionProvider.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(PermissionFeature.boqItems, PermissionAction.view),
        PermissionCheckRequest(PermissionFeature.boqItems, PermissionAction.create),
        PermissionCheckRequest(PermissionFeature.boqItems, PermissionAction.update),
        PermissionCheckRequest(PermissionFeature.boqItems, PermissionAction.delete),
        PermissionCheckRequest(PermissionFeature.boqItems, PermissionAction.auditView),
        PermissionCheckRequest(PermissionFeature.boqItems, PermissionAction.auditViewModel),
        if (!_isCompanyItemsPage)...[
          PermissionCheckRequest(PermissionFeature.boqManagement, PermissionAction.view),
          PermissionCheckRequest(PermissionFeature.boqManagement, PermissionAction.update),
        ],
      ],
      userId: userId,
      forceRefresh: forceRefresh,
    );

    for (final result in results) {
      if (result.feature == PermissionFeature.boqItems) {
        switch (result.action) {
          case PermissionAction.view:
            _hasViewPermission = result.allowed;
          case PermissionAction.create:
            _hasCreatePermission = result.allowed;
          case PermissionAction.update:
            _hasEditPermission = result.allowed;
          case PermissionAction.delete:
            _hasDeletePermission = result.allowed;
          case PermissionAction.auditView:
            _hasAuditViewPermission = result.allowed;
          case PermissionAction.auditViewModel:
            _hasAuditViewModelPermission = result.allowed;
        }
      } else if (result.feature == PermissionFeature.boqManagement) {
        switch (result.action) {
          case PermissionAction.view:
            _hasHeaderViewPermission = result.allowed;
          case PermissionAction.update:
            _hasHeaderEditPermission = result.allowed;
        }
      }
    }
    notifyListeners();
  }

  // ─── Header ────────────────────────────────────────────────────────────────

  Future<void> fetchHeaderDetail() async {
    final id = _selectedBoqHeaderId;
    if (id == null) return;

    _headerStatus = BoqLineItemsStatus.loading;
    _headerError = null;
    notifyListeners();

    try {
      final detail = await _repository.fetchBoqHeaderById(id);
      _headerDetail = detail;
      _headerStatus = BoqLineItemsStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load BOQ header', name: 'BoqHeaderLineItemsProvider.fetchHeaderDetail');
      _headerStatus = BoqLineItemsStatus.error;
      _headerError = e.message ?? 'Failed to load BOQ header';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'BoqHeaderLineItemsProvider.fetchHeaderDetail.Exception');
      _headerStatus = BoqLineItemsStatus.error;
      _headerError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> updateBoqHeader({required Map<String, dynamic> data}) async {
    final id = _selectedBoqHeaderId;
    if (id == null) return;

    _headerStatus = BoqLineItemsStatus.loading;
    notifyListeners();

    try {
      final updated = await _repository.updateBoqHeader(id: id, data: data);
      _headerDetail = updated;
      CustomToast.showToast('BOQ header updated successfully', type: ToastType.success);
      _headerStatus = BoqLineItemsStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to update BOQ header', name: 'BoqHeaderLineItemsProvider.updateBoqHeader');
      CustomToast.showToast(e.message ?? 'Failed to update BOQ header', type: ToastType.error);
      _headerStatus = BoqLineItemsStatus.loaded;
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'BoqHeaderLineItemsProvider.updateBoqHeader.Exception');
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      _headerStatus = BoqLineItemsStatus.loaded;
      notifyListeners();
    }
  }

  // ─── Utils ─────────────────────────────────────────────────────────────────

  Future<void> fetchUtils() async {
    if (!_isCompanyItemsPage && _selectedCompanyId == null) return;
    if (_utilsStatus == BoqLineItemsStatus.loading) return;

    _utilsStatus = BoqLineItemsStatus.loading;
    _utilsError = null;
    notifyListeners();

    if (!_isCompanyItemsPage) {
      try {
        final headerUtils = await _repository.fetchBoqHeaderUtils(
            companyId: _selectedCompanyId);
        _headerStatuses = headerUtils.statuses;

      } on ApiException catch (e) {
        log(e.message ?? 'Failed to fetch header utils',
            name: 'BoqHeaderLineItemsProvider.fetchUtils.header');
        _utilsStatus = BoqLineItemsStatus.error;
        notifyListeners();
      } catch (e) {
        log(e.toString(),
            name: 'BoqHeaderLineItemsProvider.fetchUtils.header.Exception');
        _utilsStatus = BoqLineItemsStatus.error;
        notifyListeners();
      }
    }

    try {
      BoqLineItemUtils lineUtils = await _repository.fetchBoqLineItemUtils(companyId: _selectedCompanyId, projectCode: _selectedProjectCode);
      _companies = lineUtils.companies;
      if (_selectedCompanyId == null && _companies.isNotEmpty) {
        _selectedCompanyId = _companies.firstOrNull?.id;
        lineUtils = await _repository.fetchBoqLineItemUtils(companyId: _selectedCompanyId, projectCode: _selectedProjectCode);
      }
      _projects = lineUtils.projects ?? const [];
      _boqHeaders = lineUtils.boqHeaders ?? const [];
      log(_boqHeaders.length.toString(), name: 'BoqHeaderLineItemsProvider.fetchUtils.boqHeadersLength');
      _workBreakdowns = lineUtils.workBreakdown;
      _units = lineUtils.units;
      _utilsStatus = BoqLineItemsStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to fetch line item utils', name: 'BoqHeaderLineItemsProvider.fetchUtils.lineItem');
      _utilsStatus = BoqLineItemsStatus.error;
      _utilsError = e.message ?? 'Failed to fetch filter data';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'BoqHeaderLineItemsProvider.fetchUtils.lineItem.Exception');
    }
  }

  String? _modalUtilsError;
  String? get modalError => _modalUtilsError;

  bool _isModalBoqHeadersLoading = false;
  bool get isModalBoqHeadersLoading => _isModalBoqHeadersLoading;

  Future<void> fetchUtilsForModal() async {
    if (!_isCompanyItemsPage && _selectedCompanyId == null) return;

    _isModalBoqHeadersLoading = true;
    _modalUtilsError = null;
    notifyListeners();

    try {
      BoqLineItemUtils lineUtils = await _repository.fetchBoqLineItemUtils(companyId: _selectedCompanyId, projectCode: _selectedProjectCodeForModal);
      _companies = lineUtils.companies;
      if (_selectedCompanyId == null && _companies.isNotEmpty) {
        _selectedCompanyId = _companies.firstOrNull?.id;
        lineUtils = await _repository.fetchBoqLineItemUtils(companyId: _selectedCompanyId, projectCode: _selectedProjectCodeForModal);
      }
      _projectsForModal = lineUtils.projects ?? const [];
      _boqHeadersForModal = lineUtils.boqHeaders ?? const [];
      _workBreakdownsForModal = lineUtils.workBreakdown;
      _unitsForModal = lineUtils.units;
      _isModalBoqHeadersLoading = false;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to fetch line item utils', name: 'BoqHeaderLineItemsProvider.fetchUtils.lineItem');
      _isModalBoqHeadersLoading = false;
      _modalUtilsError = e.message ?? 'Failed to fetch filter data';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'BoqHeaderLineItemsProvider.fetchUtils.lineItem.Exception');
      _isModalBoqHeadersLoading = false;
      _modalUtilsError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  // Filters selection
  Future<void> selectCompany(String? id) async {
    _selectedCompanyId = id;
    _selectedBoqHeaderId = null;
    _selectedProjectCode = null;
    _selectedWorkBreakdownId = null;

    _localSearchResults = null;
    _currentSearchQuery = null;
    _headerDetail = null;
    _items = const [];
    _currentPage = null;
    _totalPages = null;

    if (id == null) {
      _items = const [];
      _listStatus = BoqLineItemsStatus.empty;
      notifyListeners();
      return;
    }

    await Future.wait([
      fetchUtils(),
      fetchLineItems(),
    ]);
  }

  Future<void> selectProject(String? code) async {
    _selectedProjectCode = code;
    _selectedBoqHeaderId = null;

    _localSearchResults = null;
    _currentSearchQuery = null;
    _headerDetail = null;
    _items = const [];
    _currentPage = null;
    _totalPages = null;

    await Future.wait([
      fetchUtils(),
      fetchLineItems(),
    ]);
  }

  Future<void> selectBoqHeader(int? id) async {
    _selectedBoqHeaderId = id;

    _localSearchResults = null;
    _currentSearchQuery = null;
    _headerDetail = null;
    _items = const [];
    _currentPage = null;
    _totalPages = null;

    await Future.wait([
      fetchLineItems(),
    ]);
  }

  Future<void> selectWorkBreakdown(int? id) async {
    _selectedWorkBreakdownId = id;

    _localSearchResults = null;
    _currentSearchQuery = null;
    _headerDetail = null;
    _items = const [];
    _currentPage = null;
    _totalPages = null;

    await Future.wait([
      fetchLineItems(),
    ]);
  }

  Future<void> clearFilters() async {
    _selectedBoqHeaderId = null;
    _selectedProjectCode = null;
    _selectedWorkBreakdownId = null;

    _localSearchResults = null;
    _currentSearchQuery = null;
    _headerDetail = null;
    _items = const [];
    _currentPage = null;
    _totalPages = null;

    await Future.wait([
      fetchUtils(),
      fetchLineItems(),
    ]);
  }

  Future<void> selectProjectForModal(String? code) async {
    _selectedProjectCodeForModal = code;
    _selectedBoqHeaderIdForModal = null;
    _boqHeadersForModal = const [];

    await fetchUtilsForModal();
    notifyListeners();
  }

  Future<void> selectBoqHeaderForModal(int? id) async {
    _selectedBoqHeaderIdForModal = id;

    notifyListeners();
  }

  selectWorkBreakdownForModal(int? id) {
    _selectedWorkBreakdownIdForModal = id;
    notifyListeners();
  }

  selectUnitForModal(String? id) {
    _selectedUnitIdForModal = id;
    notifyListeners();
  }

  resetModalSelections() {
    _selectedProjectCodeForModal = null;
    _selectedBoqHeaderIdForModal = null;
    _selectedWorkBreakdownIdForModal = null;
    _selectedUnitIdForModal = null;
    _boqHeadersForModal = const [];
    _workBreakdownsForModal = const [];
    _unitsForModal = const [];
    _projectsForModal = const [];
    _isModalBoqHeadersLoading = false;
    _modalUtilsError = null;
    notifyListeners();
  }

  // ─── Line Items CRUD ───────────────────────────────────────────────────────

  Future<void> fetchLineItems({int? page}) async {
    final id = _selectedBoqHeaderId;
    if (!_isCompanyItemsPage && id == null) return;

    if (_listStatus == BoqLineItemsStatus.loading) return;

    _listStatus = BoqLineItemsStatus.loading;
    _listError = null;
    notifyListeners();

    try {
      final response = !_isCompanyItemsPage
          ? await _repository.fetchBoqLineItems(
              boqHeaderPk: id!,
              searchText: _currentSearchQuery,
              page: page
          )
          : await _repository.fetchBoqCompanyLineItems(
              companyId: _selectedCompanyId!,
              projectCode: _selectedProjectCode,
              boqHeaderPk: id,
              workBreakdownId: _selectedWorkBreakdownId,
              searchText: _currentSearchQuery,
              page: page
          );
      _items = response.results;
      _currentPage = response.currentPage;
      _totalPages = response.totalPages;
      _listStatus =
          response.results.isEmpty ? BoqLineItemsStatus.empty : BoqLineItemsStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load BOQ line items', name: 'BoqHeaderLineItemsProvider.fetchLineItems');
      _listStatus = BoqLineItemsStatus.error;
      _listError = e.message ?? 'Failed to load BOQ line items';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'BoqHeaderLineItemsProvider.fetchLineItems.Exception');
      _listStatus = BoqLineItemsStatus.error;
      _listError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> goToFirstPage() async {
    if (_currentPage == 1) return;
    await fetchLineItems(page: 1);
  }

  Future<void> goToPreviousPage() async {
    if (!canGoPrevious) return;
    await fetchLineItems(page: _currentPage! - 1);
  }

  Future<void> goToNextPage() async {
    if (!canGoNext) return;
    await fetchLineItems(page: _currentPage! + 1);
  }

  Future<void> goToLastPage() async {
    if (_currentPage == _totalPages) return;
    await fetchLineItems(page: _totalPages);
  }

  Future<void> jumpToPage(int page) async {
    if (_totalPages == null || page < 1 || page > _totalPages!) return;
    await fetchLineItems(page: page);
  }

  Future<BoqLineItemDetail?> fetchLineItemById(int id) async {
    try {
      return await _repository.fetchBoqLineItemById(id);
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load BOQ line item', name: 'BoqHeaderLineItemsProvider.fetchLineItemById');
      CustomToast.showToast(e.message ?? 'Failed to load BOQ item', type: ToastType.error);
      return null;
    } catch (e) {
      log(e.toString(), name: 'BoqHeaderLineItemsProvider.fetchLineItemById.Exception');
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      return null;
    }
  }

  Future<void> createLineItem({required Map<String, dynamic> data}) async {
    _listStatus = BoqLineItemsStatus.loading;
    notifyListeners();

    try {
      await _repository.createBoqLineItem(data: data);
      CustomToast.showToast('BOQ item created successfully', type: ToastType.success);
      _listStatus = BoqLineItemsStatus.loaded;
      await fetchLineItems();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to create BOQ line item', name: 'BoqHeaderLineItemsProvider.createLineItem');
      CustomToast.showToast(e.message ?? 'Failed to create BOQ item', type: ToastType.error);
      _listStatus = BoqLineItemsStatus.loaded;
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'BoqHeaderLineItemsProvider.createLineItem.Exception');
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      _listStatus = BoqLineItemsStatus.loaded;
      notifyListeners();
    }
  }

  Future<void> updateLineItem({required int id, required Map<String, dynamic> data}) async {
    _listStatus = BoqLineItemsStatus.loading;
    notifyListeners();

    try {
      await _repository.updateBoqLineItem(id: id, data: data);
      CustomToast.showToast('BOQ item updated successfully', type: ToastType.success);
      _listStatus = BoqLineItemsStatus.loaded;
      await fetchLineItems();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to update BOQ line item', name: 'BoqHeaderLineItemsProvider.updateLineItem');
      CustomToast.showToast(e.message ?? 'Failed to update BOQ item', type: ToastType.error);
      _listStatus = BoqLineItemsStatus.loaded;
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'BoqHeaderLineItemsProvider.updateLineItem.Exception');
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      _listStatus = BoqLineItemsStatus.loaded;
      notifyListeners();
    }
  }

  Future<void> deleteLineItem(int id) async {
    _listStatus = BoqLineItemsStatus.loading;
    notifyListeners();

    try {
      final message = await _repository.deleteBoqLineItem(id);
      CustomToast.showToast(message ?? 'BOQ item deleted successfully', type: ToastType.success);
      _listStatus = BoqLineItemsStatus.loaded;
      await fetchLineItems();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to delete BOQ line item', name: 'BoqHeaderLineItemsProvider.deleteLineItem');
      CustomToast.showToast(e.message ?? 'Failed to delete BOQ item', type: ToastType.error);
      _listStatus = BoqLineItemsStatus.loaded;
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'BoqHeaderLineItemsProvider.deleteLineItem.Exception');
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      _listStatus = BoqLineItemsStatus.loaded;
      notifyListeners();
    }
  }

  // ─── Search ────────────────────────────────────────────────────────────────

  Future<void> handleSearch(String query) async {
    if (query.isEmpty) {
      _localSearchResults = null;
      _currentSearchQuery = null;
      notifyListeners();
      await fetchLineItems();
      return;
    }

    final lower = query.toLowerCase();
    final local = _items.where((item) =>
        item.workBreakdownName.toLowerCase().contains(lower) ||
        item.workBreakdownCode.toLowerCase().contains(lower) ||
        item.workType.toLowerCase().contains(lower) ||
        item.boqHeaderTitle.toLowerCase().contains(lower)).toList();

    if (local.isNotEmpty) {
      _localSearchResults = local;
      _currentSearchQuery = query;
      notifyListeners();
      return;
    }

    _localSearchResults = null;
    _currentSearchQuery = query;
    notifyListeners();
    await fetchLineItems();
  }

  void clearSearch() async {
    _localSearchResults = null;
    _currentSearchQuery = null;
    notifyListeners();
    await fetchLineItems();
  }

  // ─── Model History ─────────────────────────────────────────────────────────

  Future<void> fetchModelHistory({bool force = false}) async {
    if (!force &&
        (_modelHistoryStatus == BoqLineItemsStatus.loading ||
            _modelHistoryStatus == BoqLineItemsStatus.loaded)) {
      return;
    }

    _modelHistoryStatus = BoqLineItemsStatus.loading;
    _modelHistoryError = null;
    notifyListeners();

    try {
      final history = await _repository.fetchBoqLineItemModelHistory();
      _modelHistory = history;
      _modelHistoryStatus =
          history.history.isNotEmpty ? BoqLineItemsStatus.loaded : BoqLineItemsStatus.empty;
      notifyListeners();
    } on ApiException catch (e) {
      _modelHistory = null;
      _modelHistoryStatus = BoqLineItemsStatus.error;
      _modelHistoryError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (_) {
      _modelHistory = null;
      _modelHistoryStatus = BoqLineItemsStatus.error;
      _modelHistoryError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  List<String> historyYears() {
    final h = _modelHistory;
    if (h == null) return const [];
    return h.history.map((y) => y.year).toList(growable: false);
  }

  int historyCountForYear(String year) {
    try {
      return _modelHistory!.history.firstWhere((y) => y.year == year).totalEntries;
    } catch (_) {
      return 0;
    }
  }

  List<String> historyMonths(String year) {
    try {
      return _modelHistory!.history
          .firstWhere((y) => y.year == year)
          .months
          .map((m) => m.month)
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  int historyCountForMonth({required String year, required String month}) {
    try {
      final y = _modelHistory!.history.firstWhere((yy) => yy.year == year);
      return y.months.firstWhere((m) => m.month == month).totalEntries;
    } catch (_) {
      return 0;
    }
  }

  List<String> historyDates({required String year, required String month}) {
    try {
      final y = _modelHistory!.history.firstWhere((yy) => yy.year == year);
      final m = y.months.firstWhere((mm) => mm.month == month);
      return m.dates.map((d) => d.date).toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  int historyCountForDate({required String year, required String month, required String date}) {
    try {
      final y = _modelHistory!.history.firstWhere((yy) => yy.year == year);
      final m = y.months.firstWhere((mm) => mm.month == month);
      return m.dates.firstWhere((dd) => dd.date == date).entries.length;
    } catch (_) {
      return 0;
    }
  }

  List<AuditHistoryEntry> historyEntries({required String year, required String month, required String date}) {
    try {
      final y = _modelHistory!.history.firstWhere((yy) => yy.year == year);
      final m = y.months.firstWhere((mm) => mm.month == month);
      return m.dates.firstWhere((dd) => dd.date == date).entries;
    } catch (_) {
      return const [];
    }
  }

  // ─── History By ID ─────────────────────────────────────────────────────────

  Future<void> fetchHistoryById({required String id, bool force = false}) async {
    if (!force &&
        (_historyByIdStatus == BoqLineItemsStatus.loading ||
            (_historyByIdStatus == BoqLineItemsStatus.loaded && _lastHistoryByIdId == id))) {
      return;
    }

    _lastHistoryByIdId = id;
    _historyByIdStatus = BoqLineItemsStatus.loading;
    _historyByIdError = null;
    notifyListeners();

    try {
      final result = await _repository.fetchBoqLineItemHistoryById(int.parse(id));
      _historyById = result;
      _historyByIdStatus =
          result.history.isEmpty ? BoqLineItemsStatus.empty : BoqLineItemsStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _historyById = null;
      _historyByIdStatus = BoqLineItemsStatus.error;
      _historyByIdError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (_) {
      _historyById = null;
      _historyByIdStatus = BoqLineItemsStatus.error;
      _historyByIdError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }
}
