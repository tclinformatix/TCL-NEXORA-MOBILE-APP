import 'package:file_saver/file_saver.dart';

import '../../models/permission_models.dart';
import '../../models/procurementManagement/comparative_statement_models.dart';
import '../../repositories/procurementManagementRepositories/comparative_statement_repository.dart';
import '../../services/download_manager.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../common/erp_feature_provider.dart';
import '../common/erp_record_company.dart';

class ComparativeStatementDetailsProvider extends ErpFeatureProvider
    with ErpRecordCompany {
  final String id;
  final DownloadManager? _downloadManager;

  ComparativeStatementDetailsProvider({
    required ComparativeStatementRepository repository,
    required this.id,
    String? companyId,
    DownloadManager? downloadManager,
  }) : _downloadManager = downloadManager,
       super(repository) {
    this.companyId = companyId;
  }

  @override
  ComparativeStatementRepository get repository =>
      super.repository as ComparativeStatementRepository;

  @override
  String get companyUtilsEndpoint => ApiEndpoints.comparisonUtils;

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in [
      PermissionAction.view,
      PermissionAction.create,
      PermissionAction.update,
      PermissionAction.submit,
      PermissionAction.cancel,
      PermissionAction.export,
      PermissionAction.auditView,
      PermissionAction.auditViewModel,
    ])
      PermissionCheckRequest(PermissionFeature.comparativeStatement, action),
    PermissionCheckRequest(
      PermissionFeature.requestForQuotation,
      PermissionAction.view,
    ),
    PermissionCheckRequest(
      PermissionFeature.requisitionList,
      PermissionAction.view,
    ),
    PermissionCheckRequest(
      PermissionFeature.purchaseOrder,
      PermissionAction.view,
    ),
  ];

  bool _may(String action) =>
      can(PermissionFeature.comparativeStatement, action);

  bool get canView => _may(PermissionAction.view);
  bool get canViewHistory => _may(PermissionAction.auditView);
  bool get canViewAllHistory => _may(PermissionAction.auditViewModel);
  bool get hasExportPermission => _may(PermissionAction.export);

  /// Who gets each item: one permission covers giving and taking back, and only
  /// a draft takes awards.
  bool get canAward =>
      _may(PermissionAction.update) && (record?.isDraft ?? false);

  // These need the server's go-ahead as well as the permission.
  bool get canSubmit =>
      _may(PermissionAction.submit) && (record?.canSubmit ?? false);

  /// As the server has it, returning a statement to a draft is a create.
  bool get canReDraft =>
      _may(PermissionAction.create) && (record?.canReDraft ?? false);

  bool get canCancel =>
      _may(PermissionAction.cancel) && (record?.isCancellable ?? false);

  bool get canOpenPurchaseOrder =>
      can(PermissionFeature.purchaseOrder, PermissionAction.view);

  bool get canOpenRfq =>
      can(PermissionFeature.requestForQuotation, PermissionAction.view) &&
      (record?.rfqId.isNotEmpty ?? false);

  bool get canOpenRequisition =>
      can(PermissionFeature.requisitionList, PermissionAction.view) &&
      (record?.requisitionId.isNotEmpty ?? false);

  DataUiStatus status = DataUiStatus.initial;
  String? error;
  ComparisonRecord? record;

  Future<void> load() async {
    status = DataUiStatus.loading;
    error = null;
    notifyListeners();
    try {
      record = await repository.fetchRecord(id);
      status = DataUiStatus.loaded;
    } catch (e) {
      status = DataUiStatus.error;
      error = erpErrorText(e, 'Failed to load the comparative statement');
    }
    notifyListeners();
  }

  /// A signatory decided on the statement from the signatory modal.
  Future<void> refreshAfterDecision() => load();

  Future<bool> _change(
    Future<void> Function() write, {
    required String done,
    required String failed,
  }) async {
    final saved = await save(write, done: done, failed: failed);
    if (saved) await load();
    return saved;
  }

  /// Gives an item to the supplier whose price is [quotationLineId], or takes
  /// the award back when that is null.
  Future<bool> awardLine({
    required String rfqLineId,
    required String? quotationLineId,
    String notes = '',
  }) => _change(
    () => repository.awardLine(
      id,
      rfqLineId: rfqLineId,
      quotationLineId: quotationLineId,
      notes: notes,
    ),
    done: quotationLineId == null ? 'Award removed' : 'Item awarded',
    failed: 'Failed to update the award',
  );

  Future<bool> awardAll({required String quotationId, String notes = ''}) =>
      _change(
        () => repository.awardAll(id, quotationId: quotationId, notes: notes),
        done: 'All items awarded',
        failed: 'Failed to award the items',
      );

  Future<bool> submit() => _change(
    () => repository.submit(id),
    done: 'Comparative statement submitted for approval',
    failed: 'Failed to submit the comparative statement',
  );

  Future<bool> redraft() => _change(
    () => repository.redraft(id),
    done: 'Comparative statement returned to draft',
    failed: 'Failed to return the comparative statement to draft',
  );

  Future<bool> cancel() => _change(
    () => repository.cancel(id),
    done: 'Comparative statement cancelled',
    failed: 'Failed to cancel the comparative statement',
  );

  // ── Export ────────────────────────────────────────────────────────────────

  bool _exporting = false;
  bool get isExporting => _exporting;

  Future<void> exportPdf() async {
    final number = record?.comparisonNo;
    final downloads = _downloadManager;
    if (_exporting || number == null || downloads == null) return;
    _exporting = true;
    notifyListeners();
    try {
      final result = await downloads.downloadToDownloads(
        url: repository.exportPdfUrl(id),
        fileName:
            'ComparativeStatement_${number.replaceAll('/', '-')}_'
            '${DateTime.now().millisecondsSinceEpoch}.pdf',
        mimeType: MimeType.pdf,
      );
      CustomToast.showToast(
        'Exported: ${result.fileName}',
        type: ToastType.success,
      );
    } catch (e) {
      CustomToast.showToast(
        // A download that failed is not necessarily the network.
        e is ApiException ? erpErrorText(e, 'Export failed') : 'Export failed',
        type: ToastType.error,
      );
    }
    _exporting = false;
    notifyListeners();
  }
}
