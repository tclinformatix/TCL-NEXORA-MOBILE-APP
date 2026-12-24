import 'dart:async';

import 'package:file_saver/file_saver.dart';

import '../../models/permission_models.dart';
import '../../models/procurementManagement/purchase_order_analytics_models.dart';
import '../../models/procurementManagement/purchase_order_models.dart';
import '../../repositories/procurementManagementRepositories/purchase_order_repository.dart';
import '../../services/download_manager.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../common/erp_feature_provider.dart';
import '../common/erp_record_company.dart';

/// One panel of the analytics tab: what it holds and whether it got there.
class PoPanel<T> {
  DataUiStatus status = DataUiStatus.initial;
  T? data;
  String? error;

  bool get isLoading => status == DataUiStatus.loading;
}

class PurchaseOrderDetailsProvider extends ErpFeatureProvider
    with ErpRecordCompany {
  final String id;
  final DownloadManager? _downloadManager;

  PurchaseOrderDetailsProvider({
    required PurchaseOrderRepository repository,
    required this.id,
    String? companyId,
    DownloadManager? downloadManager,
  }) : _downloadManager = downloadManager,
       super(repository) {
    this.companyId = companyId;
  }

  @override
  PurchaseOrderRepository get repository =>
      super.repository as PurchaseOrderRepository;

  @override
  String get companyUtilsEndpoint => ApiEndpoints.purchaseOrderUtils;

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in [
      PermissionAction.view,
      PermissionAction.update,
      PermissionAction.submit,
      PermissionAction.resubmit,
      PermissionAction.cancel,
      PermissionAction.export,
      PermissionAction.excelExport,
      PermissionAction.auditView,
      PermissionAction.auditViewModel,
    ])
      PermissionCheckRequest(PermissionFeature.purchaseOrder, action),
    PermissionCheckRequest(
      PermissionFeature.requestForQuotation,
      PermissionAction.create,
    ),
    PermissionCheckRequest(
      PermissionFeature.requestForQuotation,
      PermissionAction.view,
    ),
    PermissionCheckRequest(
      PermissionFeature.requisitionList,
      PermissionAction.view,
    ),
    PermissionCheckRequest(PermissionFeature.vendorBill, PermissionAction.view),
    PermissionCheckRequest(
      PermissionFeature.voucherManagement,
      PermissionAction.view,
    ),
  ];

  bool _may(String action) => can(PermissionFeature.purchaseOrder, action);

  bool get canView => _may(PermissionAction.view);
  bool get canViewHistory => _may(PermissionAction.auditView);
  bool get canViewAllHistory => _may(PermissionAction.auditViewModel);
  bool get hasExportPermission => _may(PermissionAction.export);
  bool get hasExcelPermission => _may(PermissionAction.excelExport);

  /// The header: on a draft and on a rejected order.
  bool get canEdit =>
      _may(PermissionAction.update) && (record?.isEditable ?? false);

  /// The lines, as on the web, follow the order's own `update` permission, and
  /// only a draft takes them.
  bool get canEditLines =>
      _may(PermissionAction.update) && (record?.linesEditable ?? false);

  /// New items are typed in for a direct purchase; the other two modes order
  /// their source's items (see [canIncludeLines]).
  bool get canAddLine => canEditLines && (record?.isDirect ?? false);

  bool get canIncludeLines =>
      canEditLines &&
      !(record?.isDirect ?? true) &&
      (record?.excludedLines.isNotEmpty ?? false);

  // These need the server's go-ahead as well as the permission.
  bool get canSubmit =>
      _may(PermissionAction.submit) && (record?.canSubmit ?? false);
  bool get canResubmit =>
      _may(PermissionAction.resubmit) && (record?.canResubmit ?? false);
  bool get canCancel =>
      _may(PermissionAction.cancel) && (record?.canCancel ?? false);

  bool get canAssignSupplier =>
      _may(PermissionAction.update) && (record?.needsSupplier ?? false);

  bool get canRaiseRfq =>
      can(PermissionFeature.requestForQuotation, PermissionAction.create) &&
      (record?.canRaiseRfq ?? false);

  bool get canOpenRfq =>
      can(PermissionFeature.requestForQuotation, PermissionAction.view) &&
      (record?.rfqId.isNotEmpty ?? false);

  bool get canOpenRequisition =>
      can(PermissionFeature.requisitionList, PermissionAction.view) &&
      (record?.requisition?.requisitionId.isNotEmpty ?? false);

  bool get canOpenVendorBill =>
      can(PermissionFeature.vendorBill, PermissionAction.view);

  bool get canOpenVoucher =>
      can(PermissionFeature.voucherManagement, PermissionAction.view);

  DataUiStatus status = DataUiStatus.initial;
  String? error;
  PurchaseOrderRecord? record;

  Future<void> load() async {
    status = DataUiStatus.loading;
    error = null;
    notifyListeners();
    try {
      record = await repository.fetchRecord(id);
      status = DataUiStatus.loaded;
    } catch (e) {
      status = DataUiStatus.error;
      error = erpErrorText(e, 'Failed to load the purchase order');
    }
    notifyListeners();
    // The panels the user has opened follow the order as it is now.
    if (_analyticsOpened && status == DataUiStatus.loaded) {
      unawaited(loadAnalytics());
    }
  }

  // ── Analytics ─────────────────────────────────────────────────────────────

  final budget = PoPanel<PoBudgetComparison>();
  final accounting = PoPanel<PoAccountingSummary>();
  final settlement = PoPanel<PoEmployeeSettlement>();
  final consumption = PoPanel<PoConsumption>();
  final movement = PoPanel<PoMovement>();
  bool _analyticsOpened = false;

  /// Loads the panels once, when the tab is first shown.
  Future<void> openAnalytics() async {
    if (_analyticsOpened) return;
    _analyticsOpened = true;
    await loadAnalytics();
  }

  Future<void> loadAnalytics() => Future.wait([
    _fill(
      budget,
      () => repository.fetchBudgetComparison(id),
      'Failed to load the budget comparison',
    ),
    _fill(
      accounting,
      () => repository.fetchAccountingSummary(id),
      'Failed to load the accounting summary',
    ),
    if (record?.isEmployeeSettled ?? false)
      _fill(
        settlement,
        () => repository.fetchEmployeeSettlement(id),
        'Failed to load the settlement',
      ),
    _fill(
      consumption,
      () => repository.fetchConsumption(id),
      'Failed to load the material issues',
    ),
    _fill(
      movement,
      () => repository.fetchMovement(id),
      'Failed to load the stock transfers',
    ),
  ]);

  Future<void> _fill<T>(
    PoPanel<T> panel,
    Future<T> Function() fetch,
    String failed,
  ) async {
    panel.status = DataUiStatus.loading;
    panel.error = null;
    notifyListeners();
    try {
      panel.data = await fetch();
      panel.status = DataUiStatus.loaded;
    } catch (e) {
      panel.status = DataUiStatus.error;
      panel.error = erpErrorText(e, failed);
    }
    notifyListeners();
  }

  Future<PoPriceHistory> loadPriceHistory(String itemId) =>
      repository.fetchItemPriceHistory(itemId, excludeOrderId: id);

  /// A signatory decided on the order from the signatory modal.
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

  /// Sends a draft, or resubmits a rejected order.
  Future<bool> submit() => _change(
    () => repository.submit(id),
    done: record?.status == PurchaseOrderStatus.rejected
        ? 'Purchase order resubmitted for approval'
        : 'Purchase order submitted for approval',
    failed: 'Failed to submit the purchase order',
  );

  Future<bool> cancel() => _change(
    () => repository.cancel(id),
    done: 'Purchase order cancelled',
    failed: 'Failed to cancel the purchase order',
  );

  Future<bool> assignSupplier(String supplierId) => _change(
    () => repository.assignSupplier(id, supplierId),
    done: 'Supplier assigned',
    failed: 'Failed to assign the supplier',
  );

  /// Saves the header. [applyVat] and [applyAit] also put the new default rate
  /// on the lines of a draft that do not take theirs from a tax code, which the
  /// server would otherwise leave as they are.
  Future<bool> saveHeader(
    PurchaseOrderHeaderInput input, {
    bool applyVat = false,
    bool applyAit = false,
  }) async {
    final lines = record?.isDraft ?? false
        ? (record?.lines ?? const <PoLine>[])
        : const <PoLine>[];
    var applied = 0;
    final failed = <String>[];
    final saved = await save(
      () async {
        await repository.update(id, input);
        for (final line in lines) {
          final vat =
              applyVat &&
                  line.vatCode.isEmpty &&
                  poRound(line.vatPercentage) !=
                      poRound(input.defaultVatPercentage)
              ? input.defaultVatPercentage
              : null;
          final ait =
              applyAit &&
                  line.aitCode.isEmpty &&
                  poRound(line.aitPercentage) !=
                      poRound(input.defaultAitPercentage)
              ? input.defaultAitPercentage
              : null;
          if (vat == null && ait == null) continue;
          try {
            await repository.updateLineRates(
              line.id,
              vatPercentage: vat,
              aitPercentage: ait,
            );
            applied++;
          } catch (_) {
            failed.add(
              line.itemName.isEmpty ? 'line ${line.lineNo}' : line.itemName,
            );
          }
        }
      },
      done: null,
      failed: 'Failed to update the purchase order',
    );
    if (!saved) return false;
    if (failed.isNotEmpty) {
      CustomToast.showToast(
        'Purchase order saved, but the new rate could not be applied to: '
        '${failed.join(', ')}.',
        type: ToastType.warning,
      );
    } else {
      CustomToast.showToast(
        applied == 0
            ? 'Purchase order updated'
            : 'Purchase order updated and rates applied to $applied '
                  'line item${applied == 1 ? '' : 's'}',
        type: ToastType.success,
      );
    }
    await load();
    return true;
  }

  // ── Lines ─────────────────────────────────────────────────────────────────

  Future<bool> addLine(PoLineInput line) => _change(
    () => repository.createLine(id, line),
    done: 'Line item added',
    failed: 'Failed to add the line item',
  );

  Future<bool> updateLine(String lineId, PoLineInput line) => _change(
    () => repository.updateLine(id, lineId, line),
    done: 'Line item updated',
    failed: 'Failed to update the line item',
  );

  Future<bool> deleteLine(String lineId) => _change(
    () => repository.deleteLine(lineId),
    done: 'Line item deleted',
    failed: 'Failed to delete the line item',
  );

  /// Orders more of the source requisition's items.
  Future<bool> includeLines(List<PoLineInput> lines) => _change(
    () => repository.createLines(id, lines),
    done: lines.length == 1
        ? 'Line item included'
        : '${lines.length} line items included',
    failed: 'Failed to include the line items',
  );

  // ── Status log ────────────────────────────────────────────────────────────

  Future<PoStatusLog> loadStatusLog() => repository.fetchStatusLog(id);

  // ── Export ────────────────────────────────────────────────────────────────

  bool _exporting = false;
  bool get isExporting => _exporting;

  Future<void> exportPdf() => _export(
    url: repository.exportPdfUrl(id),
    extension: 'pdf',
    mimeType: MimeType.pdf,
  );

  Future<void> exportExcel() => _export(
    url: repository.exportExcelUrl(id),
    extension: 'xlsx',
    mimeType: MimeType.microsoftExcel,
  );

  Future<void> _export({
    required String url,
    required String extension,
    required MimeType mimeType,
  }) async {
    final number = record?.poNo;
    final downloads = _downloadManager;
    if (_exporting || number == null || downloads == null) return;
    _exporting = true;
    notifyListeners();
    try {
      final result = await downloads.downloadToDownloads(
        url: url,
        fileName:
            'PurchaseOrder_${number.replaceAll('/', '-')}_'
            '${DateTime.now().millisecondsSinceEpoch}.$extension',
        mimeType: mimeType,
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
