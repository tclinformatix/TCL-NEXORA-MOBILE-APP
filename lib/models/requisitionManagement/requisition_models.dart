import '../signatory_details_model.dart';

part 'requisition_linked_models.dart';

// Requisition Management models. The ERP serializes decimals as strings and
// leaves optional relations null, so every field is parsed leniently.

String _text(dynamic value) => value?.toString() ?? '';

String? _optional(dynamic value) {
  final text = value?.toString();
  return (text == null || text.isEmpty) ? null : text;
}

double _number(dynamic value) => _optionalNumber(value) ?? 0;

double? _optionalNumber(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '');
}

int _integer(dynamic value) => value is int ? value : _number(value).round();

DateTime? _date(dynamic value) => DateTime.tryParse(value?.toString() ?? '');

Map<String, dynamic> _map(dynamic value) =>
    value is Map ? Map<String, dynamic>.from(value) : const {};

List<T> _list<T>(dynamic value, T Function(Map<String, dynamic>) parse) {
  if (value is! List) return const [];
  return value
      .whereType<Map>()
      .map((e) => parse(Map<String, dynamic>.from(e)))
      .toList(growable: false);
}

// ── List ────────────────────────────────────────────────────────────────────

/// Whether an approved requisition still has lines that can be raised for a
/// purchase order, and why not when it can't.
class CanRaiseForPoModel {
  final bool can;
  final String? reason;

  const CanRaiseForPoModel({required this.can, this.reason});

  factory CanRaiseForPoModel.fromJson(Map<String, dynamic> json) =>
      CanRaiseForPoModel(
        can: json['can'] == true,
        reason: _optional(json['reason']),
      );
}

class RequisitionListItem {
  final String id;
  final String requisitionNo;
  final String? description;
  final String projectCode;
  final String projectName;
  final String? costCenterName;
  final String? fromStoreName;
  final String? toStoreName;
  final String priority;
  final String priorityDisplay;
  final String status;
  final String statusDisplay;
  final DateTime? requiredByDate;
  final String? requestedByName;
  final String? createdByName;
  final DateTime? createdAt;
  final double totalAmount;
  final bool raisedForPo;
  final List<String> purchaseOrderNos;
  final int lineItemCount;
  final CanRaiseForPoModel canRaiseForPo;

  /// NOT_STARTED / PARTIALLY_FULFILLED / FULLY_FULFILLED.
  final String fulfilmentStatus;

  const RequisitionListItem({
    required this.id,
    required this.requisitionNo,
    this.description,
    required this.projectCode,
    required this.projectName,
    this.costCenterName,
    this.fromStoreName,
    this.toStoreName,
    required this.priority,
    required this.priorityDisplay,
    required this.status,
    required this.statusDisplay,
    this.requiredByDate,
    this.requestedByName,
    this.createdByName,
    this.createdAt,
    required this.totalAmount,
    required this.raisedForPo,
    this.purchaseOrderNos = const [],
    required this.lineItemCount,
    required this.canRaiseForPo,
    this.fulfilmentStatus = 'NOT_STARTED',
  });

  bool get isDraft => status == 'DRAFT';

  factory RequisitionListItem.fromJson(Map<String, dynamic> json) =>
      RequisitionListItem(
        id: _text(json['id']),
        requisitionNo: _text(json['requisition_no']),
        description: _optional(json['description']),
        projectCode: _text(json['project_code']),
        projectName: _text(json['project_name']),
        costCenterName: _optional(json['cost_center_name']),
        fromStoreName: _optional(json['from_store_name']),
        toStoreName: _optional(json['to_store_name']),
        priority: _text(json['priority']),
        priorityDisplay: _text(json['priority_display']),
        status: _text(json['requisition_status']),
        statusDisplay: _text(json['status_display']),
        requiredByDate: _date(json['required_by_date']),
        requestedByName: _optional(json['requested_by_name']),
        createdByName: _optional(json['created_by_name']),
        createdAt: _date(json['created_at']),
        totalAmount: _number(json['total_amount']),
        raisedForPo: json['raised_for_purchase_order'] == true,
        purchaseOrderNos: (json['purchase_order_nos'] as List? ?? const [])
            .map(_optional)
            .nonNulls
            .toList(growable: false),
        lineItemCount: _integer(json['line_item_count']),
        canRaiseForPo: CanRaiseForPoModel.fromJson(
          _map(json['can_raise_for_po']),
        ),
        fulfilmentStatus: _optional(json['fulfilment_status']) ?? 'NOT_STARTED',
      );
}

// ── Statistics (sent with every list page, over all matched records) ────────

class StatusPriorityBreakdownModel {
  final String key;
  final String label;
  final int count;
  final double totalAmount;

  const StatusPriorityBreakdownModel({
    required this.key,
    required this.label,
    required this.count,
    required this.totalAmount,
  });

  static List<StatusPriorityBreakdownModel> fromBreakdown(dynamic json) => [
    for (final entry in _map(json).entries)
      StatusPriorityBreakdownModel(
        key: entry.key,
        label: _text(_map(entry.value)['label']),
        count: _integer(_map(entry.value)['count']),
        totalAmount: _number(_map(entry.value)['total_amount']),
      ),
  ];
}

class PoStatModel {
  final int count;
  final double totalAmount;

  const PoStatModel({required this.count, required this.totalAmount});

  factory PoStatModel.fromJson(Map<String, dynamic> json) => PoStatModel(
    count: _integer(json['count']),
    totalAmount: _number(json['total_amount']),
  );
}

class PoStatsModel {
  final PoStatModel raisedForPo;
  final PoStatModel notRaisedForPo;

  const PoStatsModel({required this.raisedForPo, required this.notRaisedForPo});

  factory PoStatsModel.fromJson(Map<String, dynamic> json) => PoStatsModel(
    raisedForPo: PoStatModel.fromJson(_map(json['raised_for_po'])),
    notRaisedForPo: PoStatModel.fromJson(_map(json['not_raised_for_po'])),
  );
}

class ProjectBreakdownModel {
  final String projectCode;
  final String projectName;
  final int count;
  final double totalAmount;

  const ProjectBreakdownModel({
    required this.projectCode,
    required this.projectName,
    required this.count,
    required this.totalAmount,
  });

  factory ProjectBreakdownModel.fromJson(Map<String, dynamic> json) =>
      ProjectBreakdownModel(
        projectCode: _text(json['project_code']),
        projectName: _text(json['project_name']),
        count: _integer(json['count']),
        totalAmount: _number(json['total_amount']),
      );
}

class OverdueStatsModel {
  final int count;
  final double totalAmount;
  final List<ProjectBreakdownModel> projectBreakdowns;

  const OverdueStatsModel({
    required this.count,
    required this.totalAmount,
    required this.projectBreakdowns,
  });

  factory OverdueStatsModel.fromJson(Map<String, dynamic> json) =>
      OverdueStatsModel(
        count: _integer(json['count']),
        totalAmount: _number(json['total_amount']),
        projectBreakdowns: _list(
          json['project_breakdown'],
          ProjectBreakdownModel.fromJson,
        ),
      );
}

class RequisitionStatisticsModel {
  final int totalCount;
  final double totalAmount;
  final List<StatusPriorityBreakdownModel> statusBreakdown;
  final List<StatusPriorityBreakdownModel> priorityBreakdown;
  final PoStatsModel poStats;
  final List<ProjectBreakdownModel> projectBreakdowns;
  final OverdueStatsModel overdueStats;

  const RequisitionStatisticsModel({
    required this.totalCount,
    required this.totalAmount,
    required this.statusBreakdown,
    required this.priorityBreakdown,
    required this.poStats,
    required this.projectBreakdowns,
    required this.overdueStats,
  });

  factory RequisitionStatisticsModel.fromJson(Map<String, dynamic> json) =>
      RequisitionStatisticsModel(
        totalCount: _integer(json['total_count']),
        totalAmount: _number(json['total_amount']),
        statusBreakdown: StatusPriorityBreakdownModel.fromBreakdown(
          json['status_breakdown'],
        ),
        priorityBreakdown: StatusPriorityBreakdownModel.fromBreakdown(
          json['priority_breakdown'],
        ),
        poStats: PoStatsModel.fromJson(_map(json['po_stats'])),
        projectBreakdowns: _list(
          json['project_breakdown'],
          ProjectBreakdownModel.fromJson,
        ),
        overdueStats: OverdueStatsModel.fromJson(_map(json['overdue_stats'])),
      );
}

class RequisitionListResponse {
  final List<RequisitionListItem> results;
  final int currentPage;
  final int totalPages;
  final RequisitionStatisticsModel? statistics;

  const RequisitionListResponse({
    required this.results,
    required this.currentPage,
    required this.totalPages,
    this.statistics,
  });

  factory RequisitionListResponse.fromJson(Map<String, dynamic> json) {
    final pagination = _map(json['pagination']);
    return RequisitionListResponse(
      results: _list(json['results'], RequisitionListItem.fromJson),
      currentPage: pagination.isEmpty
          ? 1
          : _integer(pagination['current_page']),
      totalPages: pagination.isEmpty ? 1 : _integer(pagination['total_pages']),
      statistics: json['statistics'] is Map
          ? RequisitionStatisticsModel.fromJson(_map(json['statistics']))
          : null,
    );
  }
}

// ── Details ─────────────────────────────────────────────────────────────────

class RequisitionBudgetSummary {
  final int totalLineItems;
  final int itemsWithBudget;
  final int itemsWithoutBudget;
  final int overBudgetCount;
  final double totalRequestedValue;
  final double totalBudgetValue;

  const RequisitionBudgetSummary({
    required this.totalLineItems,
    required this.itemsWithBudget,
    required this.itemsWithoutBudget,
    required this.overBudgetCount,
    required this.totalRequestedValue,
    required this.totalBudgetValue,
  });

  bool get hasWarnings => overBudgetCount > 0 || itemsWithoutBudget > 0;

  factory RequisitionBudgetSummary.fromJson(Map<String, dynamic> json) =>
      RequisitionBudgetSummary(
        totalLineItems: _integer(json['total_line_items']),
        itemsWithBudget: _integer(json['items_with_budget']),
        itemsWithoutBudget: _integer(json['items_without_budget']),
        overBudgetCount: _integer(json['over_budget_items_count']),
        totalRequestedValue: _number(json['total_requested_value']),
        totalBudgetValue: _number(json['total_budget_value']),
      );
}

class RequisitionDetail {
  final String id;
  final String companyId;
  final String requisitionNo;
  final String projectId;
  final String projectCode;
  final String projectName;
  final String? projectShortName;
  final String? costCenterId;
  final String? costCenterName;
  final String? costCenterShortName;
  final String? fromStoreId;
  final String? fromStoreCode;
  final String? fromStoreName;
  final String? fromStoreType;
  final String? toStoreId;
  final String? toStoreCode;
  final String? toStoreName;
  final String? toStoreType;
  final String priority;
  final String priorityDisplay;
  final String? description;
  final String? remarks;
  final DateTime? requiredByDate;
  final DateTime? expectedDeliveryDate;
  final String? requestedById;
  final String? requestedByName;
  final String? createdByName;
  final DateTime? createdAt;
  final String? lastUpdatedByName;
  final DateTime? lastUpdatedAt;
  final String status;
  final String statusDisplay;
  final String? submittedByName;
  final DateTime? submittedAt;
  final DateTime? approvalDate;
  final String? rejectedByName;
  final DateTime? rejectedAt;
  final String? rejectionReason;
  final bool raisedForPo;
  final List<String> purchaseOrderNos;
  final double totalAmount;
  final int lineItemCount;
  final double totalQuantity;
  final String fulfilmentStatus;
  final bool canEdit;
  final bool canDelete;
  final bool canSubmit;
  final bool canReopen;

  /// The viewer is a signatory who may lower line quantities now.
  final bool canAdjustQuantities;
  final int quantityAdjustmentCount;
  final CanRaiseForPoModel canRaiseForPo;
  final RequisitionBudgetSummary? budgetSummary;
  final Map<int, List<SignatoryDetailModel>> signatoryDetails;
  final SignatoryHistory? signatoryHistory;

  const RequisitionDetail({
    required this.id,
    required this.companyId,
    required this.requisitionNo,
    required this.projectId,
    required this.projectCode,
    required this.projectName,
    this.projectShortName,
    this.costCenterId,
    this.costCenterName,
    this.costCenterShortName,
    this.fromStoreId,
    this.fromStoreCode,
    this.fromStoreName,
    this.fromStoreType,
    this.toStoreId,
    this.toStoreCode,
    this.toStoreName,
    this.toStoreType,
    required this.priority,
    required this.priorityDisplay,
    this.description,
    this.remarks,
    this.requiredByDate,
    this.expectedDeliveryDate,
    this.requestedById,
    this.requestedByName,
    this.createdByName,
    this.createdAt,
    this.lastUpdatedByName,
    this.lastUpdatedAt,
    required this.status,
    required this.statusDisplay,
    this.submittedByName,
    this.submittedAt,
    this.approvalDate,
    this.rejectedByName,
    this.rejectedAt,
    this.rejectionReason,
    required this.raisedForPo,
    this.purchaseOrderNos = const [],
    required this.totalAmount,
    required this.lineItemCount,
    required this.totalQuantity,
    required this.fulfilmentStatus,
    required this.canEdit,
    required this.canDelete,
    required this.canSubmit,
    required this.canReopen,
    required this.canAdjustQuantities,
    required this.quantityAdjustmentCount,
    required this.canRaiseForPo,
    this.budgetSummary,
    this.signatoryDetails = const {},
    this.signatoryHistory,
  });

  bool get isDraft => status == 'DRAFT';

  factory RequisitionDetail.fromJson(Map<String, dynamic> json) {
    final signatories = <int, List<SignatoryDetailModel>>{};
    for (final entry in _map(json['signatory_details']).entries) {
      final layer = int.tryParse(entry.key);
      if (layer == null || entry.value is! List) continue;
      signatories[layer] = _list(entry.value, SignatoryDetailModel.fromJson);
    }

    return RequisitionDetail(
      id: _text(json['id']),
      companyId: _text(json['company_id']),
      requisitionNo: _text(json['requisition_no']),
      projectId: _text(json['project']),
      projectCode: _text(json['project_code']),
      projectName: _text(json['project_name']),
      projectShortName: _optional(json['project_short_name']),
      costCenterId: _optional(json['cost_center']),
      costCenterName: _optional(json['cost_center_name']),
      costCenterShortName: _optional(json['cost_center_short_name']),
      fromStoreId: _optional(json['from_store']),
      fromStoreCode: _optional(json['from_store_code']),
      fromStoreName: _optional(json['from_store_name']),
      fromStoreType: _optional(json['from_store_type']),
      toStoreId: _optional(json['to_store']),
      toStoreCode: _optional(json['to_store_code']),
      toStoreName: _optional(json['to_store_name']),
      toStoreType: _optional(json['to_store_type']),
      priority: _text(json['priority']),
      priorityDisplay: _text(json['priority_display']),
      description: _optional(json['description']),
      remarks: _optional(json['remarks']),
      requiredByDate: _date(json['required_by_date']),
      expectedDeliveryDate: _date(json['expected_delivery_date']),
      requestedById: _optional(json['requested_by_id']),
      requestedByName: _optional(json['requested_by_name']),
      createdByName: _optional(json['created_by_name']),
      createdAt: _date(json['created_at']),
      lastUpdatedByName: _optional(json['last_updated_by_name']),
      lastUpdatedAt: _date(json['last_updated_at']),
      status: _text(json['requisition_status']),
      statusDisplay: _text(json['status_display']),
      submittedByName: _optional(json['submitted_by_name']),
      submittedAt: _date(json['submitted_at']),
      approvalDate: _date(json['requisition_approval_date']),
      rejectedByName: _optional(json['rejected_by_name']),
      rejectedAt: _date(json['rejected_at']),
      rejectionReason: _optional(json['rejection_reason']),
      raisedForPo: json['raised_for_purchase_order'] == true,
      purchaseOrderNos: (json['purchase_order_nos'] as List? ?? const [])
          .map(_optional)
          .nonNulls
          .toList(growable: false),
      totalAmount: _number(json['total_amount']),
      lineItemCount: _integer(json['line_item_count']),
      totalQuantity: _number(json['total_quantity']),
      fulfilmentStatus: _optional(json['fulfilment_status']) ?? 'NOT_STARTED',
      canEdit: json['can_edit'] == true,
      canDelete: json['can_delete'] == true,
      canSubmit: json['can_submit'] == true,
      canReopen: json['can_reopen'] == true,
      canAdjustQuantities: json['can_adjust_quantities'] == true,
      quantityAdjustmentCount: _integer(json['quantity_adjustment_count']),
      canRaiseForPo: CanRaiseForPoModel.fromJson(
        _map(json['can_raise_for_po']),
      ),
      budgetSummary: json['budget_summary'] is Map
          ? RequisitionBudgetSummary.fromJson(_map(json['budget_summary']))
          : null,
      signatoryDetails: signatories,
      signatoryHistory: SignatoryHistory.tryParse(json['signatory_history']),
    );
  }
}

// ── Line items ──────────────────────────────────────────────────────────────

class RequisitionLine {
  final String id;
  final int lineNo;
  final String itemId;
  final String itemName;
  final String itemSku;
  final String? category;
  final String? subCategory;
  final String itemType;
  final String itemTypeDisplay;
  final String? projectWorkId;
  final String? projectWorkName;
  final double quantity;

  /// What was asked for, set only once a signatory lowered [quantity].
  final double? requestedQuantity;
  final String unitId;
  final String unitSymbol;
  final double unitPrice;
  final double lineTotal;
  final double? committedOnRequisitionDate;
  final double? remainingOnRequisitionDate;
  final double? boqPlannedQuantity;
  final String? boqItemName;
  final bool isOverBudget;
  final double? overBudgetBy;
  final double orderedQuantity;
  final double receivedQuantity;
  final double issuedQuantity;
  final double transferredQuantity;
  final String? orderStatusDisplay;
  final String? receiveStatusDisplay;
  final String? issueStatusDisplay;
  final String? transferStatusDisplay;
  final String? remarks;
  final String? specification;

  /// False once the line is on today's daily site requisition.
  final bool canAddToSummary;

  const RequisitionLine({
    required this.id,
    required this.lineNo,
    required this.itemId,
    required this.itemName,
    required this.itemSku,
    this.category,
    this.subCategory,
    required this.itemType,
    required this.itemTypeDisplay,
    this.projectWorkId,
    this.projectWorkName,
    required this.quantity,
    this.requestedQuantity,
    required this.unitId,
    required this.unitSymbol,
    required this.unitPrice,
    required this.lineTotal,
    this.committedOnRequisitionDate,
    this.remainingOnRequisitionDate,
    this.boqPlannedQuantity,
    this.boqItemName,
    this.isOverBudget = false,
    this.overBudgetBy,
    this.orderedQuantity = 0,
    this.receivedQuantity = 0,
    this.issuedQuantity = 0,
    this.transferredQuantity = 0,
    this.orderStatusDisplay,
    this.receiveStatusDisplay,
    this.issueStatusDisplay,
    this.transferStatusDisplay,
    this.remarks,
    this.specification,
    this.canAddToSummary = true,
  });

  bool get isBudgeted => itemType == 'BUDGETED_BOQ_ITEMS';

  factory RequisitionLine.fromJson(Map<String, dynamic> json) =>
      RequisitionLine(
        id: _text(json['id']),
        lineNo: _integer(json['line_no']),
        itemId: _text(json['requisition_item']),
        itemName: _text(json['item_name']),
        itemSku: _text(json['item_sku']),
        category: _optional(json['item_category']),
        subCategory: _optional(json['item_sub_category']),
        itemType: _text(json['requisition_item_type']),
        itemTypeDisplay: _text(json['item_type_display']),
        projectWorkId: _optional(json['project_work']),
        projectWorkName: _optional(json['project_work_name']),
        quantity: _number(json['requisition_quantity']),
        requestedQuantity: _optionalNumber(json['requested_quantity']),
        unitId: _text(json['unit']),
        unitSymbol: _text(json['unit_symbol']),
        unitPrice: _number(json['unit_price']),
        lineTotal: _number(json['line_total']),
        committedOnRequisitionDate: _optionalNumber(
          json['total_committed_quantity_on_requisition_date'],
        ),
        remainingOnRequisitionDate: _optionalNumber(
          json['remaining_quantity_on_requisition_date'],
        ),
        boqPlannedQuantity: _optionalNumber(json['boq_planned_quantity']),
        boqItemName: _optional(json['boq_item_name']),
        isOverBudget: json['is_over_budget'] == true,
        overBudgetBy: _optionalNumber(json['over_budget_by']),
        orderedQuantity: _number(json['ordered_quantity']),
        receivedQuantity: _number(json['received_quantity']),
        issuedQuantity: _number(json['issued_quantity']),
        transferredQuantity: _number(json['transferred_quantity']),
        orderStatusDisplay: _optional(json['order_status_display']),
        receiveStatusDisplay: _optional(json['receive_status_display']),
        issueStatusDisplay: _optional(json['issue_status_display']),
        transferStatusDisplay: _optional(json['transfer_status_display']),
        remarks: _optional(json['requisition_remarks']),
        specification: _optional(json['specification']),
        canAddToSummary: json['can_add_to_summary'] != false,
      );
}

class RequisitionLines {
  final List<RequisitionLine> items;
  final double totalAmount;

  const RequisitionLines({required this.items, required this.totalAmount});

  factory RequisitionLines.fromJson(Map<String, dynamic> json) =>
      RequisitionLines(
        items: _list(json['line_items'], RequisitionLine.fromJson),
        totalAmount: _number(json['total_amount']),
      );
}

/// One signatory quantity change during approval.
class RequisitionQuantityAdjustment {
  final String id;
  final int lineNo;
  final String itemName;
  final String unitSymbol;
  final int round;
  final double requestedQuantity;
  final double previousQuantity;
  final double newQuantity;
  final String reason;
  final String? adjustedById;
  final String adjustedByName;
  final DateTime? adjustedAt;

  const RequisitionQuantityAdjustment({
    required this.id,
    required this.lineNo,
    required this.itemName,
    required this.unitSymbol,
    required this.round,
    required this.requestedQuantity,
    required this.previousQuantity,
    required this.newQuantity,
    required this.reason,
    this.adjustedById,
    required this.adjustedByName,
    this.adjustedAt,
  });

  factory RequisitionQuantityAdjustment.fromJson(Map<String, dynamic> json) =>
      RequisitionQuantityAdjustment(
        id: _text(json['id']),
        lineNo: _integer(json['line_no']),
        itemName: _text(json['item_name']),
        unitSymbol: _text(json['unit_symbol']),
        round: _integer(json['submission_round']),
        requestedQuantity: _number(json['requested_quantity']),
        previousQuantity: _number(json['previous_quantity']),
        newQuantity: _number(json['new_quantity']),
        reason: _text(json['reason']),
        adjustedById: _optional(json['adjusted_by_id']),
        adjustedByName: _text(json['adjusted_by_name']),
        adjustedAt: _date(json['adjusted_at']),
      );
}

// ── Audit history headers ───────────────────────────────────────────────────

class RequisitionHistoryByIdData {
  final String? requisitionNo;
  final String? projectName;

  const RequisitionHistoryByIdData({this.requisitionNo, this.projectName});

  factory RequisitionHistoryByIdData.fromJson(Map<String, dynamic> json) =>
      RequisitionHistoryByIdData(
        requisitionNo: _optional(json['requisition_no']),
        projectName: _optional(json['project_name']),
      );
}

class RequisitionLineHistoryByIdData {
  final String? itemName;
  final int lineNo;
  final String? requisitionNo;

  const RequisitionLineHistoryByIdData({
    this.itemName,
    required this.lineNo,
    this.requisitionNo,
  });

  factory RequisitionLineHistoryByIdData.fromJson(Map<String, dynamic> json) =>
      RequisitionLineHistoryByIdData(
        itemName: _optional(json['item_name']),
        lineNo: _integer(json['line_no']),
        requisitionNo: _optional(json['requisition_no']),
      );
}
