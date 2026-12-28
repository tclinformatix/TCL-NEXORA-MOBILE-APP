import 'package:file_saver/file_saver.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../models/requisitionManagement/requisition_models.dart';
import '../../repositories/requisitionManagementRepositories/requisition_repository.dart';
import '../../services/download_manager.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../selection_mode_mixin.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// One of the lists that hang off a requisition, with its own load state so a
/// failure there never blanks the page.
class RequisitionSection<T> {
  DataUiStatus status = DataUiStatus.initial;
  String? error;
  T? data;
}

/// One requisition, its line items and the records raised against it. Scoped to
/// the details route. The selection is the line items ticked for a bulk action.
class RequisitionDetailsProvider extends SafeChangeNotifier
    with SelectionModeMixin<String> {
  final RequisitionRepository repository;
  final DownloadManager _downloadManager;
  final String id;

  RequisitionDetailsProvider({
    required this.repository,
    required DownloadManager downloadManager,
    required this.id,
  }) : _downloadManager = downloadManager;

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  bool _disposed = false;

  // ── Permissions ───────────────────────────────────────────────────────────

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  Set<String> _allowed = const {};
  bool _hasRaiseForPoPermission = false;
  bool _hasAddToSummaryPermission = false;
  bool _hasOpenRaisedPermission = false;
  bool _hasOpenPurchaseOrderPermission = false;

  /// The raised requisition the last successful raise made, if the server
  /// said which.
  String? lastRaisedId;

  DataUiStatus get permissionStatus => _permissionStatus;
  bool get hasViewPermission => _allowed.contains(PermissionAction.view);
  bool get hasCreatePermission => _allowed.contains(PermissionAction.create);
  bool get hasUpdatePermission => _allowed.contains(PermissionAction.update);
  bool get hasDeletePermission => _allowed.contains(PermissionAction.delete);
  bool get hasSubmitPermission => _allowed.contains(PermissionAction.submit);
  bool get hasExportPermission => _allowed.contains(PermissionAction.export);
  bool get hasAuditViewPermission =>
      _allowed.contains(PermissionAction.auditView);
  bool get hasRaiseForPoPermission => _hasRaiseForPoPermission;
  bool get hasOpenRaisedPermission => _hasOpenRaisedPermission;
  bool get hasOpenPurchaseOrderPermission => _hasOpenPurchaseOrderPermission;
  bool get hasAddToSummaryPermission => _hasAddToSummaryPermission;

  Future<void> checkPermissions(BuildContext context) async {
    _permissionStatus = DataUiStatus.loading;
    _notify();

    final permissions = context.read<PermissionsProvider>();
    final results = await permissions.bulkCheckPermissions(
      requests: [
        for (final action in [
          PermissionAction.view,
          PermissionAction.create,
          PermissionAction.update,
          PermissionAction.delete,
          PermissionAction.submit,
          PermissionAction.export,
          PermissionAction.auditView,
        ])
          PermissionCheckRequest(PermissionFeature.requisitionList, action),
        PermissionCheckRequest(
          PermissionFeature.raisedRequisitionsForPurchase,
          PermissionAction.create,
        ),
        PermissionCheckRequest(
          PermissionFeature.dailySiteRequisitions,
          PermissionAction.create,
        ),
        PermissionCheckRequest(
          PermissionFeature.raisedRequisitionsForPurchase,
          PermissionAction.view,
        ),
        PermissionCheckRequest(
          PermissionFeature.purchaseOrder,
          PermissionAction.view,
        ),
      ],
      userId:
          permissions.loadedUserId ??
          context.read<AuthProvider>().currentUser!.username,
      forceRefresh: true,
    );

    _allowed = {
      for (final r in results)
        if (r.allowed && r.feature == PermissionFeature.requisitionList)
          r.action,
    };
    bool may(String feature, String action) => results.any(
      (r) => r.allowed && r.feature == feature && r.action == action,
    );
    bool mayCreate(String feature) => may(feature, PermissionAction.create);
    _hasRaiseForPoPermission = mayCreate(
      PermissionFeature.raisedRequisitionsForPurchase,
    );
    _hasAddToSummaryPermission = mayCreate(
      PermissionFeature.dailySiteRequisitions,
    );
    _hasOpenRaisedPermission = may(
      PermissionFeature.raisedRequisitionsForPurchase,
      PermissionAction.view,
    );
    _hasOpenPurchaseOrderPermission = may(
      PermissionFeature.purchaseOrder,
      PermissionAction.view,
    );
    _permissionStatus = DataUiStatus.loaded;
    _notify();
  }

  // ── Record and lines ──────────────────────────────────────────────────────

  DataUiStatus _detailsStatus = DataUiStatus.initial;
  String? _detailsError;
  RequisitionDetail? _details;

  DataUiStatus _linesStatus = DataUiStatus.initial;
  String? _linesError;
  List<RequisitionLine> _lines = const [];

  DataUiStatus get detailsStatus => _detailsStatus;
  String? get detailsError => _detailsError;
  RequisitionDetail? get details => _details;
  DataUiStatus get linesStatus => _linesStatus;
  String? get linesError => _linesError;
  List<RequisitionLine> get lines => _lines;

  Future<void> load() => Future.wait([
    fetchDetails(),
    fetchLines(),
    fetchPurchaseOrders(),
    fetchMaterialIssues(),
    fetchStockTransfers(),
  ]);

  /// Re-fetching an already shown record keeps it on screen meanwhile.
  Future<void> fetchDetails() async {
    if (_details == null) {
      _detailsStatus = DataUiStatus.loading;
      _notify();
    }
    try {
      _details = await repository.fetchRequisition(id);
      _detailsStatus = DataUiStatus.loaded;
      _detailsError = null;
      _pruneSelection();
    } catch (e) {
      _detailsError = _message(e, 'Failed to load the requisition');
      if (_details == null) _detailsStatus = DataUiStatus.error;
    }
    _notify();
  }

  Future<void> fetchLines() async {
    if (_lines.isEmpty) {
      _linesStatus = DataUiStatus.loading;
      _notify();
    }
    try {
      _lines = (await repository.fetchLines(id)).items;
      _linesStatus = _lines.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      _linesError = null;
      _pruneSelection();
    } catch (e) {
      _linesError = _message(e, 'Failed to load line items');
      _linesStatus = DataUiStatus.error;
    }
    _notify();
  }

  // ── Linked records ────────────────────────────────────────────────────────

  final purchaseOrders = RequisitionSection<RequisitionPurchaseOrders>();
  final materialIssues = RequisitionSection<RequisitionMaterialIssues>();
  final stockTransfers = RequisitionSection<RequisitionStockTransfers>();

  Future<void> fetchPurchaseOrders() => _fetchSection(
    purchaseOrders,
    () => repository.fetchPurchaseOrders(id),
    'Failed to load purchase orders',
  );

  Future<void> fetchMaterialIssues() => _fetchSection(
    materialIssues,
    () => repository.fetchMaterialIssues(id),
    'Failed to load material issues',
  );

  Future<void> fetchStockTransfers() => _fetchSection(
    stockTransfers,
    () => repository.fetchStockTransfers(id),
    'Failed to load stock transfers',
  );

  Future<void> _fetchSection<T>(
    RequisitionSection<T> section,
    Future<T> Function() fetch,
    String failure,
  ) async {
    if (section.data == null) {
      section.status = DataUiStatus.loading;
      _notify();
    }
    try {
      section.data = await fetch();
      section.status = DataUiStatus.loaded;
      section.error = null;
    } catch (e) {
      section.error = _message(e, failure);
      section.status = DataUiStatus.error;
    }
    _notify();
  }

  // ── Line search and selection ─────────────────────────────────────────────

  String _lineQuery = '';
  String get lineQuery => _lineQuery;

  void searchLines(String query) {
    _lineQuery = query.trim().toLowerCase();
    _notify();
  }

  /// The lines matching the search box.
  List<RequisitionLine> get visibleLines {
    if (_lineQuery.isEmpty) return _lines;
    bool matches(RequisitionLine line) => [
      line.itemName,
      line.itemSku,
      line.itemTypeDisplay,
      line.projectWorkName,
      line.boqItemName,
      line.remarks,
      line.lineTotal.toString(),
    ].any((value) => value?.toLowerCase().contains(_lineQuery) ?? false);
    return _lines.where(matches).toList(growable: false);
  }

  /// Today's summary takes lines of a submitted or approved requisition.
  bool get canAddLinesToSummary =>
      _hasAddToSummaryPermission &&
      const {'SUBMITTED', 'APPROVED'}.contains(_details?.status);

  /// Whether there is anything left to raise is the server's call.
  bool get canRaiseLines =>
      _hasRaiseForPoPermission && (_details?.canRaiseForPo.can ?? false);

  bool isLineSelectable(RequisitionLine line) =>
      canRaiseLines || (canAddLinesToSummary && line.canAddToSummary);

  bool get canSelectLines => _lines.any(isLineSelectable);

  List<RequisitionLine> get selectedLines =>
      _lines.where((l) => isSelected(l.id)).toList(growable: false);

  /// The ticked lines that aren't on today's summary yet.
  List<RequisitionLine> get selectedForSummary => canAddLinesToSummary
      ? selectedLines.where((l) => l.canAddToSummary).toList(growable: false)
      : const [];

  List<String> get _visibleSelectableIds => [
    for (final line in visibleLines)
      if (isLineSelectable(line)) line.id,
  ];

  bool get allVisibleSelected {
    final ids = _visibleSelectableIds;
    return ids.isNotEmpty && ids.every(isSelected);
  }

  int get visibleSelectableCount => _visibleSelectableIds.length;

  /// Ticks every line on screen, or unticks them if they all are.
  void toggleSelectAllLines() {
    final ids = _visibleSelectableIds;
    selectAll(
      allVisibleSelected
          ? selectedIds.difference(ids.toSet()).toList()
          : {...selectedIds, ...ids}.toList(),
    );
  }

  void toggleLine(RequisitionLine line) {
    if (isLineSelectable(line)) toggleSelection(line.id);
  }

  void startSelectingAll() {
    enterSelectionMode();
    selectAll([
      for (final line in _lines)
        if (isLineSelectable(line)) line.id,
    ]);
  }

  /// Drops ticks that a reload made stale.
  void _pruneSelection() {
    if (!isSelectionMode || _details == null) return;
    final eligible = {
      for (final line in _lines)
        if (isLineSelectable(line)) line.id,
    };
    selectedIds.retainAll(eligible);
    if (eligible.isEmpty) resetSelectionMode();
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  bool _busy = false;
  bool get isBusy => _busy;

  bool _changed = false;

  /// True once anything was changed, so the lists behind need a refresh.
  bool get hasChanges => _changed;

  /// Runs one write; on success re-reads the record (and lines) unless
  /// [reload] is false. Budget warnings it returns are shown, not blocking.
  Future<bool> _run(
    Future<List<String>?> Function() action, {
    required String success,
    required String failure,
    bool reload = true,
  }) async {
    if (_busy) return false;
    _busy = true;
    _notify();
    var done = false;
    try {
      final warnings = await action() ?? const [];
      done = true;
      _changed = true;
      CustomToast.showToast(
        warnings.isEmpty ? success : '$success\n${warnings.join('\n')}',
        type: warnings.isEmpty ? ToastType.success : ToastType.warning,
      );
    } catch (e) {
      CustomToast.showToast(_message(e, failure), type: ToastType.error);
    }
    if (done && reload) await load();
    _busy = false;
    _notify();
    return done;
  }

  Future<bool> update(Map<String, dynamic> data) => _run(
    () async {
      await repository.updateRequisition(id, data);
      return null;
    },
    success: 'Requisition updated',
    failure: 'Failed to update requisition',
  );

  Future<bool> delete() => _run(
    () async {
      await repository.deleteRequisition(id);
      return null;
    },
    success: 'Requisition deleted',
    failure: 'Failed to delete requisition',
    reload: false,
  );

  Future<bool> submit() => _run(
    () => repository.submitRequisition(id),
    success: 'Requisition submitted for approval',
    failure: 'Failed to submit requisition',
  );

  Future<bool> reopen() => _run(
    () async {
      await repository.reopenRequisition(id);
      return null;
    },
    success: 'Requisition reopened as a draft',
    failure: 'Failed to reopen requisition',
  );

  Future<bool> adjustQuantities(
    Map<String, double> quantities,
    String reason,
  ) => _run(
    () => repository.adjustQuantities(
      id: id,
      quantities: quantities,
      reason: reason,
    ),
    success: 'Quantities adjusted',
    failure: 'Failed to adjust quantities',
  );

  /// Raises the ticked lines; the whole requisition when all are ticked.
  Future<bool> raiseSelectedForPo(String remarks) async {
    final lines = selectedLines;
    if (lines.isEmpty) return false;
    String? raisedId;
    final done = await _run(
      () async {
        raisedId = await repository.raiseForPo(
          requisitionId: id,
          lineItemIds: lines.length == _lines.length
              ? null
              : [for (final line in lines) line.id],
          remarks: remarks,
        );
        return null;
      },
      success: 'Raised for purchase order',
      failure: 'Failed to raise for purchase order',
    );
    lastRaisedId = done ? raisedId : null;
    // The page may have been left while this was in flight.
    if (done && !_disposed) exitSelectionMode();
    return done;
  }

  Future<bool> addSelectedToSummary(String headerType) async {
    final lines = selectedForSummary;
    if (lines.isEmpty) return false;
    final done = await _run(
      () async {
        await repository.addToSummary(
          lineIds: [for (final line in lines) line.id],
          headerType: headerType,
        );
        return null;
      },
      success: "Added to today's summary",
      failure: "Failed to add to today's summary",
    );
    // The page may have been left while this was in flight.
    if (done && !_disposed) exitSelectionMode();
    return done;
  }

  Future<bool> refreshBudget() => _run(
    () async {
      await repository.refreshBudget(id);
      return null;
    },
    success: 'Budget figures refreshed',
    failure: 'Failed to refresh budget figures',
  );

  /// Creates a line, or updates [lineId].
  Future<bool> saveLine(Map<String, dynamic> data, {String? lineId}) => _run(
    () => lineId == null
        ? repository.createLine({...data, 'requisition': id})
        : repository.updateLine(lineId, data),
    success: lineId == null ? 'Line item added' : 'Line item updated',
    failure: 'Failed to save the line item',
  );

  Future<bool> deleteLine(String lineId) => _run(
    () async {
      await repository.deleteLine(lineId);
      return null;
    },
    success: 'Line item removed',
    failure: 'Failed to remove the line item',
  );

  /// A signatory decided on the record from the signatory modal.
  Future<void> refreshAfterDecision() {
    _changed = true;
    return load();
  }

  // ── Export ────────────────────────────────────────────────────────────────

  bool _exporting = false;
  bool get isExporting => _exporting;

  Future<void> export({required bool excel}) async {
    final number = _details?.requisitionNo;
    if (_exporting || number == null) return;
    _exporting = true;
    _notify();
    try {
      final result = await _downloadManager.downloadToDownloads(
        url: repository.exportUrl(requisitionId: id, excel: excel),
        fileName:
            'Requisition_${number.replaceAll('/', '-')}_'
            '${DateTime.now().millisecondsSinceEpoch}.${excel ? 'xlsx' : 'pdf'}',
        mimeType: excel ? MimeType.microsoftExcel : MimeType.pdf,
      );
      CustomToast.showToast(
        'Exported: ${result.fileName}',
        type: ToastType.success,
      );
    } catch (e) {
      CustomToast.showToast(
        _message(e, 'Export failed'),
        type: ToastType.error,
      );
    }
    _exporting = false;
    _notify();
  }

  // ── History ───────────────────────────────────────────────────────────────

  DataUiStatus _historyStatus = DataUiStatus.initial;
  String? _historyError;
  AuditHistoryByIdResponse<RequisitionHistoryByIdData>? _history;

  DataUiStatus get historyStatus => _historyStatus;
  String? get historyError => _historyError;
  AuditHistoryByIdResponse<RequisitionHistoryByIdData>? get history => _history;

  Future<void> fetchHistory() async {
    _historyStatus = DataUiStatus.loading;
    _historyError = null;
    _notify();
    try {
      _history = await repository.fetchHistoryById(id);
      _historyStatus = _history!.history.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } catch (e) {
      _historyStatus = DataUiStatus.error;
      _historyError = _message(e, 'Failed to load history');
    }
    _notify();
  }

  DataUiStatus _lineHistoryStatus = DataUiStatus.initial;
  String? _lineHistoryError;
  AuditHistoryByIdResponse<RequisitionLineHistoryByIdData>? _lineHistory;

  DataUiStatus get lineHistoryStatus => _lineHistoryStatus;
  String? get lineHistoryError => _lineHistoryError;
  AuditHistoryByIdResponse<RequisitionLineHistoryByIdData>? get lineHistory =>
      _lineHistory;

  Future<void> fetchLineHistory(String lineId) async {
    _lineHistory = null;
    _lineHistoryStatus = DataUiStatus.loading;
    _lineHistoryError = null;
    _notify();
    try {
      _lineHistory = await repository.fetchLineHistoryById(lineId);
      _lineHistoryStatus = _lineHistory!.history.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } catch (e) {
      _lineHistoryStatus = DataUiStatus.error;
      _lineHistoryError = _message(e, 'Failed to load history');
    }
    _notify();
  }

  String _message(Object e, String fallback) =>
      e is ApiException ? e.message ?? fallback : _networkError;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
