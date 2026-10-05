import 'dart:developer';
import 'package:file_saver/file_saver.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/requisitionManagement/requisition_list_models.dart';
import 'package:nexora/repositories/requisitionManagementRepositories/requisition_list_repository.dart';
import 'package:nexora/services/download_manager.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:provider/provider.dart';
import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';

class RequisitionDetailsProvider extends ChangeNotifier {
  final RequisitionListRepository _repository;
  final DownloadManager _downloadManager;

  RequisitionDetailsProvider({
    required RequisitionListRepository repository,
    required DownloadManager downloadManager,
  }) : _repository = repository,
       _downloadManager = downloadManager;

  RequisitionDetailModel? _requisitionDetails;
  RequisitionLinesByRequisitionResponse? _lineItemsData;
  AuditHistoryByIdResponse<RequisitionHistoryByIdData>? _historyData;
  AuditHistoryByIdResponse<RequisitionLineHistoryByIdData>? _lineHistoryData;

  DataUiStatus _detailsStatus = DataUiStatus.initial;
  DataUiStatus _linesUtilsStatus = DataUiStatus.initial;
  DataUiStatus _linesStatus = DataUiStatus.initial;
  DataUiStatus _historyStatus = DataUiStatus.initial;
  DataUiStatus _lineHistoryStatus = DataUiStatus.initial;
  DataUiStatus _actionStatus = DataUiStatus.initial;

  String? _detailsError;
  String? _linesUtilsError;
  String? _linesError;
  String? _historyError;
  String? _lineHistoryError;
  String? _actionError;
  List<dynamic> _submitWarnings = [];

  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;
  bool _hasEditPermission = false;
  bool _hasDeletePermission = false;
  bool _hasAuditViewPermission = false;
  bool _hasAuditViewModelPermission = false;
  bool _hasApprovePermission = false;
  bool _hasRejectPermission = false;
  bool _hasOverridePermission = false;
  bool _hasSubmitPermission = false;
  bool _hasExportPermission = false;
  bool _hasExcelExportPermission = false;
  bool _hasRequisitionListViewPermission = false;
  bool _hasCreateRaisedRequisitionPermission = false;

  RequisitionDetailModel? get requisitionDetails => _requisitionDetails;
  RequisitionLinesByRequisitionResponse? get lineItemsData => _lineItemsData;
  AuditHistoryByIdResponse<RequisitionHistoryByIdData>? get historyData =>
      _historyData;
  AuditHistoryByIdResponse<RequisitionLineHistoryByIdData>?
  get lineHistoryData => _lineHistoryData;

  DataUiStatus get detailsStatus => _detailsStatus;
  DataUiStatus get linesUtilsStatus => _linesUtilsStatus;
  DataUiStatus get linesStatus => _linesStatus;
  DataUiStatus get historyStatus => _historyStatus;
  DataUiStatus get lineHistoryStatus => _lineHistoryStatus;
  DataUiStatus get actionStatus => _actionStatus;

  String? get detailsError => _detailsError;
  String? get linesUtilsError => _linesUtilsError;
  String? get linesError => _linesError;
  String? get historyError => _historyError;
  String? get lineHistoryError => _lineHistoryError;
  String? get actionError => _actionError;
  List<dynamic> get submitWarnings => _submitWarnings;

  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;
  bool get hasEditPermission => _hasEditPermission;
  bool get hasDeletePermission => _hasDeletePermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;
  bool get hasAuditViewModelPermission => _hasAuditViewModelPermission;
  bool get hasApprovePermission => _hasApprovePermission;
  bool get hasRejectPermission => _hasRejectPermission;
  bool get hasOverridePermission => _hasOverridePermission;
  bool get hasSubmitPermission => _hasSubmitPermission;
  bool get hasExportPermission => _hasExportPermission;
  bool get hasExcelExportPermission => _hasExcelExportPermission;
  bool get hasRequisitionListViewPermission =>
      _hasRequisitionListViewPermission;
  bool get hasCreateRaisedRequisitionPermission =>
      _hasCreateRaisedRequisitionPermission;

  Future<void> checkPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    final permissionProvider = context.read<PermissionsProvider>();
    final userId =
        permissionProvider.loadedUserId ??
        context.read<AuthProvider>().currentUser?.username;

    if (userId == null) return;

    final requests = [
      PermissionCheckRequest(
        PermissionFeature.requisitionDetails,
        PermissionAction.view,
      ),
      PermissionCheckRequest(
        PermissionFeature.requisitionDetails,
        PermissionAction.create,
      ),
      PermissionCheckRequest(
        PermissionFeature.requisitionDetails,
        PermissionAction.update,
      ),
      PermissionCheckRequest(
        PermissionFeature.requisitionDetails,
        PermissionAction.delete,
      ),
      PermissionCheckRequest(
        PermissionFeature.requisitionDetails,
        PermissionAction.auditView,
      ),
      PermissionCheckRequest(
        PermissionFeature.requisitionDetails,
        PermissionAction.auditViewModel,
      ),
      PermissionCheckRequest(
        PermissionFeature.requisitionDetails,
        PermissionAction.approve,
      ),
      PermissionCheckRequest(
        PermissionFeature.requisitionDetails,
        PermissionAction.reject,
      ),
      PermissionCheckRequest(
        PermissionFeature.requisitionDetails,
        PermissionAction.override,
      ),
      PermissionCheckRequest(
        PermissionFeature.requisitionDetails,
        PermissionAction.submit,
      ),
      PermissionCheckRequest(
        PermissionFeature.requisitionDetails,
        PermissionAction.export,
      ),
      PermissionCheckRequest(
        PermissionFeature.requisitionDetails,
        PermissionAction.excelExport,
      ),
      PermissionCheckRequest(
        PermissionFeature.requisitionList,
        PermissionAction.view,
      ),
      PermissionCheckRequest(
        PermissionFeature.raisedRequisitionsForPurchase,
        PermissionAction.create,
      ),
    ];

    final results = await permissionProvider.bulkCheckPermissions(
      requests: requests,
      userId: userId,
      forceRefresh: forceRefresh,
    );

    for (final res in results) {
      if (res.feature == PermissionFeature.requisitionDetails) {
        switch (res.action) {
          case PermissionAction.view:
            _hasViewPermission = res.allowed;
            break;
          case PermissionAction.create:
            _hasCreatePermission = res.allowed;
            break;
          case PermissionAction.update:
            _hasEditPermission = res.allowed;
            break;
          case PermissionAction.delete:
            _hasDeletePermission = res.allowed;
            break;
          case PermissionAction.auditView:
            _hasAuditViewPermission = res.allowed;
            break;
          case PermissionAction.auditViewModel:
            _hasAuditViewModelPermission = res.allowed;
            break;
          case PermissionAction.approve:
            _hasApprovePermission = res.allowed;
            break;
          case PermissionAction.reject:
            _hasRejectPermission = res.allowed;
            break;
          case PermissionAction.override:
            _hasOverridePermission = res.allowed;
            break;
          case PermissionAction.submit:
            _hasSubmitPermission = res.allowed;
            break;
          case PermissionAction.export:
            _hasExportPermission = res.allowed;
            break;
          case PermissionAction.excelExport:
            _hasExcelExportPermission = res.allowed;
            break;
        }
      } else if (res.feature == PermissionFeature.requisitionList) {
        if (res.action == PermissionAction.view) {
          _hasRequisitionListViewPermission = res.allowed;
        }
      } else if (res.feature ==
          PermissionFeature.raisedRequisitionsForPurchase) {
        if (res.action == PermissionAction.create) {
          _hasCreateRaisedRequisitionPermission = res.allowed;
        }
      }
    }
    notifyListeners();
  }

  Future<void> fetchRequisitionById(String id) async {
    _detailsStatus = DataUiStatus.loading;
    _detailsError = null;
    notifyListeners();

    try {
      _requisitionDetails = await _repository.fetchRequisitionById(id);
      _detailsStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _detailsStatus = DataUiStatus.error;
      _detailsError = e.message;
    } catch (e) {
      log(
        e.toString(),
        name: 'RequisitionDetailsProvider.fetchRequisitionById',
      );
      _detailsStatus = DataUiStatus.error;
      _detailsError = 'An unexpected error occurred.';
    } finally {
      notifyListeners();
    }
  }

  Future<void> fetchLineItems(String id) async {
    _linesStatus = DataUiStatus.loading;
    _linesError = null;
    notifyListeners();

    try {
      _lineItemsData = await _repository.fetchRequisitionLinesByRequisition(id);
      _linesStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _linesStatus = DataUiStatus.error;
      _linesError = e.message;
    } catch (e) {
      log(e.toString(), name: 'RequisitionDetailsProvider.fetchLineItems');
      _linesStatus = DataUiStatus.error;
      _linesError = 'An unexpected error occurred.';
    } finally {
      notifyListeners();
    }
  }

  Future<void> fetchAuditHistory(String id) async {
    _historyStatus = DataUiStatus.loading;
    _historyError = null;
    notifyListeners();

    try {
      _historyData = await _repository.fetchRequisitionHistoryById(id);
      _historyStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _historyStatus = DataUiStatus.error;
      _historyError = e.message;
    } catch (e) {
      log(e.toString(), name: 'RequisitionDetailsProvider.fetchAuditHistory');
      _historyStatus = DataUiStatus.error;
      _historyError = 'An unexpected error occurred.';
    } finally {
      notifyListeners();
    }
  }

  Future<void> fetchLineAuditHistory(String id) async {
    _lineHistoryStatus = DataUiStatus.loading;
    _lineHistoryError = null;
    notifyListeners();

    try {
      _lineHistoryData = await _repository.fetchRequisitionLineHistoryById(id);
      _lineHistoryStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _lineHistoryStatus = DataUiStatus.error;
      _lineHistoryError = e.message;
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'RequisitionDetailsProvider.fetchLineHistory');
      _lineHistoryStatus = DataUiStatus.error;
      _lineHistoryError = 'An unexpected error occurred.';
      notifyListeners();
    }
  }

  Future<void> updateRequisition(String id, Map<String, dynamic> data) async {
    _actionStatus = DataUiStatus.loading;
    _actionError = null;
    notifyListeners();

    try {
      _requisitionDetails = await _repository.updateRequisition(id, data);
      _actionStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _actionStatus = DataUiStatus.error;
      _actionError = e.message;
    } catch (e) {
      log(e.toString(), name: 'RequisitionDetailsProvider.updateRequisition');
      _actionStatus = DataUiStatus.error;
      _actionError = 'An unexpected error occurred.';
    } finally {
      notifyListeners();
    }
  }

  Future<void> deleteRequisition(String id) async {
    _actionStatus = DataUiStatus.loading;
    _actionError = null;
    notifyListeners();

    try {
      final response = await _repository.deleteRequisition(id);
      CustomToast.showToast(response, type: ToastType.success);
      _actionStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _actionStatus = DataUiStatus.error;
      _actionError = e.message;
      CustomToast.showToast(
        _actionError ?? 'Failed to delete requisition',
        type: ToastType.error,
      );
    } catch (e) {
      log(e.toString(), name: 'RequisitionDetailsProvider.deleteRequisition');
      _actionStatus = DataUiStatus.error;
      _actionError = 'An unexpected error occurred.';
      CustomToast.showToast(_actionError!, type: ToastType.error);
    } finally {
      notifyListeners();
    }
  }

  Future<void> submitRequisition(String id) async {
    _actionStatus = DataUiStatus.loading;
    _actionError = null;
    _submitWarnings = [];
    notifyListeners();

    try {
      final response = await _repository.submitRequisition(id);
      _requisitionDetails = response.data;
      _submitWarnings = response.warnings;
      CustomToast.showToast(response.message, type: ToastType.success);
      if (_submitWarnings.isNotEmpty) {
        CustomToast.showToast(
          '${_submitWarnings.length} warning(s) returned while submitting.',
          type: ToastType.warning,
        );
      }
      _actionStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      _actionStatus = DataUiStatus.error;
      _actionError = e.message;
      CustomToast.showToast(
        _actionError ?? 'Failed to submit requisition',
        type: ToastType.error,
      );
    } catch (e) {
      log(e.toString(), name: 'RequisitionDetailsProvider.submitRequisition');
      _actionStatus = DataUiStatus.error;
      _actionError = 'An unexpected error occurred.';
      CustomToast.showToast(_actionError!, type: ToastType.error);
    } finally {
      notifyListeners();
    }
  }

  Future<DownloadResult?> exportRequisitionPdf({
    required String requisitionId,
    required String requisitionNumber,
  }) async {
    try {
      final url = _repository.buildRequisitionExportPdfUrl(
        requisitionId: requisitionId,
      );
      final ts = DateTime.now().millisecondsSinceEpoch;
      return await _downloadManager.downloadToDownloads(
        url: url,
        fileName: 'Requisition_${requisitionNumber}_$ts.pdf',
        mimeType: MimeType.pdf,
      );
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Export failed',
        type: ToastType.error,
      );
      return null;
    } catch (e) {
      log(
        e.toString(),
        name: 'RequisitionDetailsProvider.exportRequisitionPdf',
      );
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
      return null;
    }
  }

  Future<DownloadResult?> exportRequisitionExcel({
    required String requisitionId,
    required String requisitionNumber,
  }) async {
    try {
      final url = _repository.buildRequisitionExportExcelUrl(
        requisitionId: requisitionId,
      );
      final ts = DateTime.now().millisecondsSinceEpoch;
      return await _downloadManager.downloadToDownloads(
        url: url,
        fileName: 'Requisition_${requisitionNumber}_$ts.xlsx',
        mimeType: MimeType.microsoftExcel,
      );
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Export failed',
        type: ToastType.error,
      );
      return null;
    } catch (e) {
      log(
        e.toString(),
        name: 'RequisitionDetailsProvider.exportRequisitionExcel',
      );
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
      return null;
    }
  }

  Future<RequisitionLinesUtilsModel> fetchRequisitionLinesUtils() async {
    _linesUtilsStatus = DataUiStatus.loading;
    _linesUtilsError = null;
    notifyListeners();

    try {
      final response = await _repository.fetchRequisitionLineUtils();
      _linesUtilsStatus = DataUiStatus.loaded;
      return response;
    }
    on ApiException catch (e) {
      _linesUtilsStatus = DataUiStatus.error;
      _linesUtilsError = e.message;
      rethrow;
    }
    catch (e) {
      _linesUtilsStatus = DataUiStatus.error;
      _linesUtilsError = 'An unexpected error occurred.';
      rethrow;
    }
    finally {
      notifyListeners();
    }
  }

  Future<void> deleteLineItem(String id, String requisitionId) async {
    _actionStatus = DataUiStatus.loading;
    _actionError = null;
    notifyListeners();

    try {
      final response = await _repository.deleteRequisitionLineItem(id);
      CustomToast.showToast(response, type: ToastType.success);
      _actionStatus = DataUiStatus.loaded;
      await fetchLineItems(requisitionId);
      await fetchRequisitionById(requisitionId);
    } on ApiException catch (e) {
      _actionStatus = DataUiStatus.error;
      _actionError = e.message;
      CustomToast.showToast(_actionError!, type: ToastType.error);
    } catch (e) {
      log(e.toString(), name: 'RequisitionDetailsProvider.deleteLineItem');
      _actionStatus = DataUiStatus.error;
      _actionError = 'An unexpected error occurred.';
      CustomToast.showToast(_actionError!, type: ToastType.error);
    } finally {
      notifyListeners();
    }
  }

  DataUiStatus _boqHeadersStatus = DataUiStatus.initial;
  DataUiStatus _boqLineItemsStatus = DataUiStatus.initial;
  DataUiStatus _itemsByTypeStatus = DataUiStatus.initial;

  List<dynamic> _boqHeaders = [];
  List<dynamic> _boqLineItems = [];
  List<dynamic> _itemsByType = [];

  DataUiStatus get boqHeadersStatus => _boqHeadersStatus;
  DataUiStatus get boqLineItemsStatus => _boqLineItemsStatus;
  DataUiStatus get itemsByTypeStatus => _itemsByTypeStatus;

  List<dynamic> get boqHeaders => _boqHeaders;
  List<dynamic> get boqLineItems => _boqLineItems;
  List<dynamic> get itemsByType => _itemsByType;

  Future<void> fetchBoqHeaders({
    required String projectWorkId,
    required String companyId,
  }) async {
    _boqHeadersStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      _boqHeaders = await _repository.fetchBoqHeaders(
        projectWorkId: projectWorkId,
        companyId: companyId,
      );
      _boqHeadersStatus = DataUiStatus.loaded;
    } catch (e) {
      _boqHeadersStatus = DataUiStatus.error;
    } finally {
      notifyListeners();
    }
  }

  Future<void> fetchBoqLineItems({
    required String boqHeaderId,
    required String companyId,
  }) async {
    _boqLineItemsStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      _boqLineItems = await _repository.fetchBoqLineItems(
        boqHeaderId: boqHeaderId,
        companyId: companyId,
      );
      _boqLineItemsStatus = DataUiStatus.loaded;
    } catch (e) {
      _boqLineItemsStatus = DataUiStatus.error;
    } finally {
      notifyListeners();
    }
  }

  Future<void> fetchItemsByType({
    required String itemType,
    required String projectCode,
    required String boqHeaderLineItem,
    required String companyId,
  }) async {
    _itemsByTypeStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      _itemsByType = await _repository.fetchItemsByType(
        itemType: itemType,
        projectCode: projectCode,
        boqHeaderLineItem: boqHeaderLineItem,
        companyId: companyId,
      );
      _itemsByTypeStatus = DataUiStatus.loaded;
    } catch (e) {
      _itemsByTypeStatus = DataUiStatus.error;
    } finally {
      notifyListeners();
    }
  }

  Future<void> addLineItem(
    String requisitionId,
    Map<String, dynamic> data,
  ) async {
    _actionStatus = DataUiStatus.loading;
    _actionError = null;
    notifyListeners();

    try {
      await _repository.addRequisitionLineItem(requisitionId, data);
      CustomToast.showToast(
        'Line item added successfully',
        type: ToastType.success,
      );
      _actionStatus = DataUiStatus.loaded;
      await fetchLineItems(requisitionId);
      await fetchRequisitionById(requisitionId);
    } on ApiException catch (e) {
      _actionStatus = DataUiStatus.error;
      _actionError = e.message;
      CustomToast.showToast(_actionError!, type: ToastType.error);
    } catch (e) {
      _actionStatus = DataUiStatus.error;
      _actionError = 'An unexpected error occurred.';
      CustomToast.showToast(_actionError!, type: ToastType.error);
    } finally {
      notifyListeners();
    }
  }

  Future<void> updateLineItem(
    String pk,
    String requisitionId,
    Map<String, dynamic> data,
  ) async {
    _actionStatus = DataUiStatus.loading;
    _actionError = null;
    notifyListeners();

    try {
      await _repository.updateRequisitionLineItem(pk, data);
      CustomToast.showToast(
        'Line item updated successfully',
        type: ToastType.success,
      );
      _actionStatus = DataUiStatus.loaded;
      await fetchLineItems(requisitionId);
      await fetchRequisitionById(requisitionId);
    } on ApiException catch (e) {
      _actionStatus = DataUiStatus.error;
      _actionError = e.message;
      CustomToast.showToast(_actionError!, type: ToastType.error);
    } catch (e) {
      _actionStatus = DataUiStatus.error;
      _actionError = 'An unexpected error occurred.';
      CustomToast.showToast(_actionError!, type: ToastType.error);
    } finally {
      notifyListeners();
    }
  }

  void resetState() {
    _requisitionDetails = null;
    _lineItemsData = null;
    _historyData = null;
    _lineHistoryData = null;
    _detailsStatus = DataUiStatus.initial;
    _linesUtilsStatus = DataUiStatus.initial;
    _linesStatus = DataUiStatus.initial;
    _historyStatus = DataUiStatus.initial;
    _lineHistoryStatus = DataUiStatus.initial;
    _actionStatus = DataUiStatus.initial;
    _detailsError = null;
    _linesUtilsError = null;
    _linesError = null;
    _historyError = null;
    _lineHistoryError = null;
    _actionError = null;
    _submitWarnings = [];
    notifyListeners();
  }
}
