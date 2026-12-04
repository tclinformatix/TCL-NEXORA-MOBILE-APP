// ── Utils Models ──────────────────────────────────────────────────────────────

import 'package:nexora/models/signatory_details_model.dart';

import '../utils_company_model.dart';
import 'package:nexora/utils/json_read.dart';

class RequisitionUnitModel {
  final String id;
  final String name;
  final String symbol;

  RequisitionUnitModel({
    required this.id,
    required this.name,
    required this.symbol,
  });

  factory RequisitionUnitModel.fromJson(Map<String, dynamic> json) {
    return RequisitionUnitModel(
      id: jsonString(json['id']),
      name: jsonString(json['name']),
      symbol: jsonString(json['symbol']),
    );
  }
}

class RequisitionInfoUtils {
  final Map<String, String> requisitionStatus;
  final Map<String, String> requisitionPriority;
  final List<UtilsCompanyModel> companies;
  final List<RequisitionUnitModel> units;
  final List<RequisitionProjectModel> projects;
  final List<RequisitionUtilsEmployeeModel> employees;
  final List<RequisitionCostCenterModel> costCenters;
  final List<RequisitionWarehouseModel> warehouses;
  final List<RequisitionUtilsProjectWorkModel> projectWorks;

  RequisitionInfoUtils({
    required this.requisitionStatus,
    required this.requisitionPriority,
    required this.companies,
    this.units = const [],
    this.projects = const [],
    this.employees = const [],
    this.costCenters = const [],
    this.warehouses = const [],
    this.projectWorks = const [],
  });

  factory RequisitionInfoUtils.fromJson(Map<String, dynamic> json) {
    final statusRaw = json['requisition_status'] as Map<String, dynamic>? ?? {};
    final priorityRaw = json['requisition_priority'] as Map<String, dynamic>? ?? {};
    final companiesRaw = json['companies'] as List<dynamic>? ?? [];
    final unitsRaw = json['unit'] as List<dynamic>? ?? [];
    final projectsRaw = json['projects'] as List<dynamic>? ?? [];
    final employeesRaw = json['employees'] as List<dynamic>? ?? [];
    final costCentersRaw = json['cost_center'] as List<dynamic>? ?? [];
    final warehousesRaw = json['warehouse'] as List<dynamic>? ?? [];
    final projectWorksRaw = json['project_works'] as List<dynamic>? ?? [];

    return RequisitionInfoUtils(
      requisitionStatus: statusRaw.map((k, v) => MapEntry(k, v.toString())),
      requisitionPriority: priorityRaw.map((k, v) => MapEntry(k, v.toString())),
      companies: companiesRaw
          .whereType<Map<String, dynamic>>()
          .map(UtilsCompanyModel.fromJson)
          .toList(growable: false),
      units: unitsRaw
          .whereType<Map<String, dynamic>>()
          .map(RequisitionUnitModel.fromJson)
          .toList(growable: false),
      projects: projectsRaw
          .whereType<Map<String, dynamic>>()
          .map(RequisitionProjectModel.fromJson)
          .toList(growable: false),
      employees: employeesRaw
          .whereType<Map<String, dynamic>>()
          .map(RequisitionUtilsEmployeeModel.fromJson)
          .toList(growable: false),
      costCenters: costCentersRaw
          .whereType<Map<String, dynamic>>()
          .map(RequisitionCostCenterModel.fromJson)
          .toList(growable: false),
      warehouses: warehousesRaw
          .whereType<Map<String, dynamic>>()
          .map(RequisitionWarehouseModel.fromJson)
          .toList(growable: false),
      projectWorks: projectWorksRaw
          .whereType<Map<String, dynamic>>()
          .map(RequisitionUtilsProjectWorkModel.fromJson)
          .toList(growable: false),
    );
  }
}

class RequisitionUtilsProjectWorkModel {
  final String id;
  final String name;

  RequisitionUtilsProjectWorkModel({
    required this.id,
    required this.name,
  });

  factory RequisitionUtilsProjectWorkModel.fromJson(Map<String, dynamic> json) {
    return RequisitionUtilsProjectWorkModel(
      id: jsonString(json['project_work_id']),
      name: jsonString(json['project_work_name']),
    );
  }
}

class RequisitionProjectModel {
  final String projectCode;
  final String projectName;
  final String? shortName;

  RequisitionProjectModel({
    required this.projectCode,
    required this.projectName,
    this.shortName,
  });

  factory RequisitionProjectModel.fromJson(Map<String, dynamic> json) {
    return RequisitionProjectModel(
      projectCode: jsonString(json['project_code']),
      projectName: jsonString(json['project_name']),
      shortName: json['short_name'] as String?,
    );
  }
}

class RequisitionUtilsEmployeeModel {
  final String employeeId;
  final String employeeFullName;
  final String? employeeFirstName;
  final String? employeeLastName;
  final String companyName;
  final String? employeeDesignationTitle;
  final String? employeeDepartmentName;

  RequisitionUtilsEmployeeModel({
    required this.employeeId,
    required this.employeeFullName,
    required this.employeeFirstName,
    required this.employeeLastName,
    required this.companyName,
    this.employeeDesignationTitle,
    this.employeeDepartmentName,
  });

  factory RequisitionUtilsEmployeeModel.fromJson(Map<String, dynamic> json) {
    return RequisitionUtilsEmployeeModel(
      employeeId: jsonString(json['employee_id']),
      employeeFullName: jsonString(json['employee_full_name']),
      employeeFirstName: json['employee_first_name'] as String?,
      employeeLastName: json['employee_last_name'] as String?,
      companyName: jsonString(json['company_name']),
      employeeDesignationTitle: json['employee_designation_title'] as String?,
      employeeDepartmentName: json['employee_department_name'] as String?,
    );
  }

  String get employeeName {
    if (employeeFullName.isNotEmpty && employeeFullName.split(' ').length > 1) {
      return employeeFullName;
    }
    else if (employeeFirstName != null && employeeFirstName!.isNotEmpty && employeeLastName != null && employeeLastName!.isNotEmpty) {
      return '$employeeFirstName $employeeLastName';
    }
    else if (employeeFullName.isNotEmpty) {
      return employeeFullName;
    }
    else if (employeeFirstName != null && employeeFirstName!.isNotEmpty){
      return employeeFirstName!;
    }
    else {
      return employeeLastName ?? 'N/A';
    }
  }
}

class RequisitionCostCenterModel {
  final String id;
  final String costCenterName;
  final String? shortName;

  RequisitionCostCenterModel({
    required this.id,
    required this.costCenterName,
    this.shortName,
  });

  factory RequisitionCostCenterModel.fromJson(Map<String, dynamic> json) {
    return RequisitionCostCenterModel(
      id: jsonString(json['id']),
      costCenterName: jsonString(json['cost_center_name']),
      shortName: json['short_name'] as String?,
    );
  }
}

class RequisitionWarehouseModel {
  final String id;
  final String code;
  final String name;

  RequisitionWarehouseModel({
    required this.id,
    required this.code,
    required this.name,
  });

  factory RequisitionWarehouseModel.fromJson(Map<String, dynamic> json) {
    return RequisitionWarehouseModel(
      id: jsonString(json['id']),
      code: jsonString(json['code']),
      name: jsonString(json['name']),
    );
  }
}

class RequisitionHistoryByIdData {
  final String? requisitionNo;
  final String? requisitionStatus;
  final String? projectName;

  RequisitionHistoryByIdData({
    required this.requisitionNo,
    required this.requisitionStatus,
    required this.projectName,
  });

  factory RequisitionHistoryByIdData.fromJson(Map<String, dynamic> json) {
    return RequisitionHistoryByIdData(
      requisitionNo: json['requisition_no'] as String?,
      requisitionStatus: json['requisition_status'] as String?,
      projectName: json['project_name'] as String?,
    );
  }
}

class RequisitionLineHistoryByIdData {
  final String id;
  final String itemName;
  final int lineNo;
  final String requisitionNo;

  RequisitionLineHistoryByIdData({
    required this.id,
    required this.itemName,
    required this.lineNo,
    required this.requisitionNo,
  });

  factory RequisitionLineHistoryByIdData.fromJson(Map<String, dynamic> json) {
    return RequisitionLineHistoryByIdData(
      id: jsonString(json['line_item_id']),
      itemName: jsonString(json['item_name']),
      lineNo: jsonInt(json['line_no']),
      requisitionNo: jsonString(json['requisition_no']),
    );
  }
}

// ── List Models ───────────────────────────────────────────────────────────────

class RequisitionListItemModel {
  final String id;
  final String requisitionNumber;
  final String description;
  final String project;
  final String projectCode;
  final String projectName;
  final String? projectShortName;
  final String? costCenterId;
  final String? costCenterName;
  final String fromStoreId;
  final String fromStoreName;
  final String toStoreId;
  final String toStoreName;
  final String priority;
  final String priorityDisplay;
  final String requisitionStatus;
  final String statusDisplay;
  final String? requiredByDate;
  final String? expectedDeliveryDate;
  final String requestedBy;
  final String requestedByName;
  final String createdBy;
  final String createdByName;
  final String createdAt;
  final String totalAmount;
  final bool raisedForPurchaseOrder;
  final CanRaiseForPoModel canRaiseForPo;
  final String? purchaseOrderNo;
  final int lineItemCount;

  RequisitionListItemModel({
    required this.id,
    required this.requisitionNumber,
    required this.description,
    required this.project,
    required this.projectCode,
    required this.projectName,
    required this.projectShortName,
    required this.costCenterId,
    required this.costCenterName,
    required this.fromStoreId,
    required this.fromStoreName,
    required this.toStoreId,
    required this.toStoreName,
    required this.priority,
    required this.priorityDisplay,
    required this.requisitionStatus,
    required this.statusDisplay,
    required this.requiredByDate,
    required this.expectedDeliveryDate,
    required this.requestedBy,
    required this.requestedByName,
    required this.createdBy,
    required this.createdByName,
    required this.createdAt,
    required this.totalAmount,
    required this.raisedForPurchaseOrder,
    required this.canRaiseForPo,
    required this.purchaseOrderNo,
    required this.lineItemCount,
  });

  factory RequisitionListItemModel.fromJson(Map<String, dynamic> json) {
    return RequisitionListItemModel(
      id: jsonString(json['id']),
      requisitionNumber: jsonString(json['requisition_no']),
      description: json['description'] as String? ?? '',
      project: json['project'] as String? ?? '',
      projectCode: json['project_code'] as String? ?? '',
      projectName: json['project_name'] as String? ?? '',
      projectShortName: json['project_short_name'] as String?,
      costCenterId: json['cost_center'] as String?,
      costCenterName: json['cost_center_name'] as String?,
      fromStoreId: json['from_store'] as String? ?? '',
      fromStoreName: json['from_store_name'] as String? ?? '',
      toStoreId: json['to_store'] as String? ?? '',
      toStoreName: json['to_store_name'] as String? ?? '',
      priority: json['priority'] as String? ?? '',
      priorityDisplay: json['priority_display'] as String? ?? '',
      requisitionStatus: json['requisition_status'] as String? ?? '',
      statusDisplay: json['status_display'] as String? ?? '',
      requiredByDate: json['required_by_date'] as String?,
      expectedDeliveryDate: json['expected_delivery_date'] as String?,
      requestedBy: json['requested_by'] as String? ?? '',
      requestedByName: json['requested_by_name'] as String? ?? '',
      createdBy: json['created_by'] as String? ?? '',
      createdByName: json['created_by_name'] as String? ?? '',
      createdAt: json['created_at'] as String? ?? '',
      totalAmount: json['total_amount'] as String? ?? '0.0000',
      raisedForPurchaseOrder: json['raised_for_purchase_order'] as bool? ?? false,
      canRaiseForPo: CanRaiseForPoModel.fromJson(jsonMap(json['can_raise_for_po'])),
      purchaseOrderNo: json['purchase_order_no'] as String?,
      lineItemCount: json['line_item_count'] as int? ?? 0,
    );
  }
}

class CanRaiseForPoModel {
  final bool canRaiseForPo;
  final String? reason;

  CanRaiseForPoModel({
    required this.canRaiseForPo,
    required this.reason,
  });

  factory CanRaiseForPoModel.fromJson(Map<String, dynamic> json) {
    return CanRaiseForPoModel(
      canRaiseForPo: jsonBool(json['can']),
      reason: json['reason'] as String?,
    );
  }
}

class StatusPriorityBreakdownModel {
  final String key;
  final String label;
  final int count;
  final double totalAmount;

  StatusPriorityBreakdownModel({
    required this.key,
    required this.label,
    required this.count,
    required this.totalAmount,
  });

  factory StatusPriorityBreakdownModel.fromJson(Map<String, dynamic> json) {
    return StatusPriorityBreakdownModel(
      key: jsonString(json['key']),
      label: jsonString(json['label']),
      count: jsonInt(json['count']),
      totalAmount: (json['total_amount'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class PoStatsModel {
  final PoStatModel raisedForPo;
  final PoStatModel notRaisedForPo;

  PoStatsModel({
    required this.raisedForPo,
    required this.notRaisedForPo,
  });

  factory PoStatsModel.fromJson(Map<String, dynamic> json) {
    return PoStatsModel(
      raisedForPo: PoStatModel.fromJson(jsonMap(json['raised_for_po'])),
      notRaisedForPo: PoStatModel.fromJson(jsonMap(json['not_raised_for_po'])),
    );
  }
}

class PoStatModel {
  final int count;
  final double totalAmount;

  PoStatModel({
    required this.count,
    required this.totalAmount,
  });

  factory PoStatModel.fromJson(Map<String, dynamic> json) {
    return PoStatModel(
      count: jsonInt(json['count']),
      totalAmount: (json['total_amount'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class ProjectBreakdownModel {
  final String projectCode;
  final String projectName;
  final int count;
  final double totalAmount;

  ProjectBreakdownModel({
    required this.projectCode,
    required this.projectName,
    required this.count,
    required this.totalAmount,
  });

  factory ProjectBreakdownModel.fromJson(Map<String, dynamic> json) {
    return ProjectBreakdownModel(
      projectCode: jsonString(json['project_code']),
      projectName: jsonString(json['project_name']),
      count: jsonInt(json['count']),
      totalAmount: (json['total_amount'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class OverdueStatsModel {
  final int count;
  final double totalAmount;
  final List<ProjectBreakdownModel> projectBreakdowns;

  OverdueStatsModel({
    required this.count,
    required this.totalAmount,
    required this.projectBreakdowns,
  });

  factory OverdueStatsModel.fromJson(Map<String, dynamic> json) {
    return OverdueStatsModel(
      count: jsonInt(json['count']),
      totalAmount: (json['total_amount'] as num?)?.toDouble() ?? 0.0,
      projectBreakdowns: (json['project_breakdown'] as List<dynamic>? ?? [])
          .map((e) => ProjectBreakdownModel.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
    );
  }
}

class RequisitionStatisticsModel {
  final int totalCount;
  final double totalAmount;
  final List<StatusPriorityBreakdownModel> statusBreakdown;
  final List<StatusPriorityBreakdownModel> priorityBreakdown;
  final PoStatsModel poStats;
  final List<ProjectBreakdownModel> projectBreakdowns;
  final OverdueStatsModel overdueStats;

  RequisitionStatisticsModel({
    required this.totalCount,
    required this.totalAmount,
    required this.statusBreakdown,
    required this.priorityBreakdown,
    required this.poStats,
    required this.projectBreakdowns,
    required this.overdueStats,
  });

  factory RequisitionStatisticsModel.fromJson(Map<String, dynamic> json) {
    return RequisitionStatisticsModel(
      totalCount: jsonInt(json['total_count']),
      totalAmount: (json['total_amount'] as num?)?.toDouble() ?? 0.0,
      statusBreakdown: jsonMap(json['status_breakdown']).entries
          .map((e) {
            Map<String, dynamic> data = e.value as Map<String, dynamic>;
            data['key'] = e.key;
            return StatusPriorityBreakdownModel.fromJson(data);
          })
          .toList(growable: false),
      priorityBreakdown: jsonMap(json['priority_breakdown']).entries
          .map((e) {
            Map<String, dynamic> data = e.value as Map<String, dynamic>;
            data['key'] = e.key;
            return StatusPriorityBreakdownModel.fromJson(data);
          })
          .toList(growable: false),
      poStats: PoStatsModel.fromJson(jsonMap(json['po_stats'])),
      projectBreakdowns: (json['project_breakdown'] as List<dynamic>? ?? [])
          .map((e) => ProjectBreakdownModel.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      overdueStats: OverdueStatsModel.fromJson(jsonMap(json['overdue_stats'])),
    );
  }
}

class ListPaginationModel {
  final int currentPage;
  final int totalPages;
  final int pageSize;
  final int totalCount;
  final bool hasNext;
  final bool hasPrevious;
  final int? nextPage;
  final int? previousPage;

  ListPaginationModel({
    required this.currentPage,
    required this.totalPages,
    required this.pageSize,
    required this.totalCount,
    required this.hasNext,
    required this.hasPrevious,
    required this.nextPage,
    required this.previousPage,
  });

  factory ListPaginationModel.fromJson(Map<String, dynamic> json) {
    return ListPaginationModel(
      currentPage: jsonInt(json['current_page']),
      totalPages: jsonInt(json['total_pages']),
      pageSize: jsonInt(json['page_size']),
      totalCount: jsonInt(json['total_count']),
      hasNext: jsonBool(json['has_next']),
      hasPrevious: jsonBool(json['has_previous']),
      nextPage: json['next_page'] as int?,
      previousPage: json['previous_page'] as int?,
    );
  }
}

class RequisitionListResponseModel {
  final ListPaginationModel pagination;
  final List<RequisitionListItemModel> results;
  final RequisitionStatisticsModel statistics;

  RequisitionListResponseModel({
    required this.pagination,
    required this.results,
    required this.statistics,
  });

  factory RequisitionListResponseModel.fromJson(Map<String, dynamic> json) {
    return RequisitionListResponseModel(
      pagination: ListPaginationModel.fromJson(jsonMap(json['pagination'])),
      results: jsonList(json['results'])
          .map((e) => RequisitionListItemModel.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      statistics: RequisitionStatisticsModel.fromJson(jsonMap(json['statistics'])),
    );
  }
}

class RequisitionLinesByRequisitionResponse {
  final String requisitionId;
  final String requisitionNumber;
  final List<RequisitionLineItemModel> lineItems;
  final int totalItems;
  final double totalAmount;

  RequisitionLinesByRequisitionResponse({
    required this.requisitionId,
    required this.requisitionNumber,
    required this.lineItems,
    required this.totalItems,
    required this.totalAmount,
  });

  factory RequisitionLinesByRequisitionResponse.fromJson(Map<String, dynamic> json) {
    return RequisitionLinesByRequisitionResponse(
      requisitionId: jsonString(json['requisition_id']),
      requisitionNumber: jsonString(json['requisition_no']),
      lineItems: jsonList(json['line_items'])
        .map((e) => RequisitionLineItemModel.fromJson(e as Map<String, dynamic>))
        .toList(growable: false),
      totalItems: jsonInt(json['total_items']),
      totalAmount: (json['total_amount'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

// ── Detail Model ──────────────────────────────────────────────────────────────

class RequisitionDetailModel {
  final String id;
  final String companyId;
  final String requisitionNumber;
  final String project;
  final String projectCode;
  final String projectName;
  final String? projectShortName;
  final String? costCenterId;
  final String? costCenterName;
  final String? costCenterShortName;
  final String fromStoreId;
  final String fromStoreCode;
  final String fromStoreName;
  final String fromStoreType;
  final String toStoreId;
  final String toStoreCode;
  final String toStoreName;
  final String toStoreType;
  final String priority;
  final String priorityDisplay;
  final String? description;
  final String? remarks;
  final String? requiredByDate;
  final String? expectedDeliveryDate;
  final String requestedBy;
  final String requestedById;
  final String requestedByName;
  final String createdBy;
  final String createdById;
  final String createdByName;
  final String createdAt;
  final String? lastUpdatedBy;
  final String? lastUpdatedByName;
  final String? lastUpdatedAt;
  final String requisitionStatus;
  final String statusDisplay;
  final String? submittedBy;
  final String? submittedByName;
  final String? submittedAt;
  final String? requisitionApprovalDate;
  final bool raisedForPurchaseOrder;
  final String? purchaseOrderNo;
  final String totalAmount;
  final int lineItemCount;
  final double totalQuantity;
  final bool canEdit;
  final bool canDelete;
  final bool canSubmit;
  final Map<int, List<SignatoryDetailModel>> signatoryDetails;
  final SignatoryHistory? signatoryHistory;
  final CanRaiseForPoModel canRaiseForPo;
  final BudgetSummaryModel budgetSummary;

  RequisitionDetailModel({
    required this.id,
    required this.companyId,
    required this.requisitionNumber,
    required this.project,
    required this.projectCode,
    required this.projectName,
    required this.projectShortName,
    required this.costCenterId,
    required this.costCenterName,
    required this.costCenterShortName,
    required this.fromStoreId,
    required this.fromStoreCode,
    required this.fromStoreName,
    required this.fromStoreType,
    required this.toStoreId,
    required this.toStoreCode,
    required this.toStoreName,
    required this.toStoreType,
    required this.priority,
    required this.priorityDisplay,
    required this.description,
    required this.remarks,
    required this.requiredByDate,
    required this.expectedDeliveryDate,
    required this.requestedBy,
    required this.requestedById,
    required this.requestedByName,
    required this.createdBy,
    required this.createdById,
    required this.createdByName,
    required this.createdAt,
    required this.lastUpdatedBy,
    required this.lastUpdatedByName,
    required this.lastUpdatedAt,
    required this.requisitionStatus,
    required this.statusDisplay,
    required this.submittedBy,
    required this.submittedByName,
    required this.submittedAt,
    required this.requisitionApprovalDate,
    required this.raisedForPurchaseOrder,
    required this.purchaseOrderNo,
    required this.totalAmount,
    required this.lineItemCount,
    required this.totalQuantity,
    required this.canEdit,
    required this.canDelete,
    required this.canSubmit,
    required this.signatoryDetails,
    required this.signatoryHistory,
    required this.canRaiseForPo,
    required this.budgetSummary,
  });

  factory RequisitionDetailModel.fromJson(Map<String, dynamic> json) {
    return RequisitionDetailModel(
      id: jsonString(json['id']),
      companyId: jsonString(json['company_id']),
      requisitionNumber: jsonString(json['requisition_no']),
      project: json['project'] as String? ?? '',
      projectCode: json['project_code'] as String? ?? '',
      projectName: json['project_name'] as String? ?? '',
      projectShortName: json['project_short_name'] as String?,
      costCenterId: json['cost_center'] as String?,
      costCenterName: json['cost_center_name'] as String?,
      costCenterShortName: json['cost_center_short_name'] as String?,
      fromStoreId: json['from_store'] as String? ?? '',
      fromStoreCode: json['from_store_code'] as String? ?? '',
      fromStoreName: json['from_store_name'] as String? ?? '',
      fromStoreType: json['from_store_type'] as String? ?? '',
      toStoreId: json['to_store'] as String? ?? '',
      toStoreCode: json['to_store_code'] as String? ?? '',
      toStoreName: json['to_store_name'] as String? ?? '',
      toStoreType: json['to_store_type'] as String? ?? '',
      priority: json['priority'] as String? ?? '',
      priorityDisplay: json['priority_display'] as String? ?? '',
      description: json['description'] as String?,
      remarks: json['remarks'] as String?,
      requiredByDate: json['required_by_date'] as String?,
      expectedDeliveryDate: json['expected_delivery_date'] as String?,
      requestedBy: json['requested_by'] as String? ?? '',
      requestedById: json['requested_by_id'] as String? ?? '',
      requestedByName: json['requested_by_name'] as String? ?? '',
      createdBy: json['created_by'] as String? ?? '',
      createdById: json['created_by_id'] as String? ?? '',
      createdByName: json['created_by_name'] as String? ?? '',
      createdAt: json['created_at'] as String? ?? '',
      lastUpdatedBy: json['last_updated_by'] as String?,
      lastUpdatedByName: json['last_updated_by_name'] as String?,
      lastUpdatedAt: json['last_updated_at'] as String?,
      requisitionStatus: json['requisition_status'] as String? ?? '',
      statusDisplay: json['status_display'] as String? ?? '',
      submittedBy: json['submitted_by'] as String?,
      submittedByName: json['submitted_by_name'] as String?,
      submittedAt: json['submitted_at'] as String?,
      requisitionApprovalDate: json['requisition_approval_date'] as String?,
      raisedForPurchaseOrder: json['raised_for_purchase_order'] as bool? ?? false,
      purchaseOrderNo: json['purchase_order_no'] as String?,
      totalAmount: json['total_amount'] as String? ?? '0.0000',
      lineItemCount: json['line_item_count'] as int? ?? 0,
      totalQuantity: (json['total_quantity'] as num? ?? 0).toDouble(),
      canEdit: json['can_edit'] as bool? ?? false,
      canDelete: json['can_delete'] as bool? ?? false,
      canSubmit: json['can_submit'] as bool? ?? false,
      signatoryDetails: jsonMap(json['signatory_details']).map((key, value) {
        return MapEntry(
            int.parse(key),
            (value as List).map((x) {
              return SignatoryDetailModel.fromJson(x);
            }).toList()
        );
      }),
      signatoryHistory: SignatoryHistory.tryParse(json['signatory_history']),
      canRaiseForPo: CanRaiseForPoModel.fromJson(jsonMap(json['can_raise_for_po'])),
      budgetSummary: BudgetSummaryModel.fromJson(jsonMap(json['budget_summary'])),
    );
  }
}

class RequisitionLineItemModel {
  final String id;
  final int lineNo;
  final String requisitionId;
  final String requisitionNo;
  final String requisitionItemId;
  final String itemName;
  final String itemSku;
  final String itemId;
  final String uomId;
  final String itemCategory;
  final String itemSubCategory;
  final String requisitionItemType;
  final String itemTypeDisplay;
  final String? projectWork;
  final String? projectWorkName;
  final String requisitionQuantity;
  final String unit;
  final String unitName;
  final String unitSymbol;
  final String unitPrice;
  final String lineTotal;
  final String? totalCommittedQuantityOnRequisitionDate;
  final String? remainingQuantityOnRequisitionDate;
  final String? boqPlannedQuantity;
  final String? boqItemName;
  final bool isOverBudget;
  final String? overBudgetBy;
  final String orderedQuantity;
  final String receivedQuantity;
  final String orderStatus;
  final String orderStatusDisplay;
  final String receiveStatus;
  final String receiveStatusDisplay;
  final String? issuedQuantity;
  final String issueStatus;
  final String issueStatusDisplay;
  final double? pendingIssueQuantity;
  final String? transferredQuantity;
  final String transferStatus;
  final String transferStatusDisplay;
  final double? pendingTransferQuantity;
  final String requisitionRemarks;
  final String specification;
  final String createdAt;
  final String updatedAt;
  final bool canAddToSummary;

  RequisitionLineItemModel({
    required this.id,
    required this.lineNo,
    required this.requisitionId,
    required this.requisitionNo,
    required this.requisitionItemId,
    required this.itemName,
    required this.itemSku,
    required this.itemId,
    required this.uomId,
    required this.itemCategory,
    required this.itemSubCategory,
    required this.requisitionItemType,
    required this.itemTypeDisplay,
    required this.projectWork,
    required this.projectWorkName,
    required this.requisitionQuantity,
    required this.unit,
    required this.unitName,
    required this.unitSymbol,
    required this.unitPrice,
    required this.lineTotal,
    required this.totalCommittedQuantityOnRequisitionDate,
    required this.remainingQuantityOnRequisitionDate,
    required this.boqPlannedQuantity,
    required this.boqItemName,
    required this.isOverBudget,
    required this.overBudgetBy,
    required this.orderedQuantity,
    required this.receivedQuantity,
    required this.orderStatus,
    required this.orderStatusDisplay,
    required this.receiveStatus,
    required this.receiveStatusDisplay,
    required this.issuedQuantity,
    required this.issueStatus,
    required this.issueStatusDisplay,
    required this.pendingIssueQuantity,
    required this.transferredQuantity,
    required this.transferStatus,
    required this.transferStatusDisplay,
    required this.pendingTransferQuantity,
    required this.requisitionRemarks,
    required this.specification,
    required this.createdAt,
    required this.updatedAt,
    required this.canAddToSummary,
  });

  factory RequisitionLineItemModel.fromJson(Map<String, dynamic> json) {
    return RequisitionLineItemModel(
      id: jsonString(json['id']),
      lineNo: jsonInt(json['line_no']),
      requisitionId: jsonString(json['requisition']),
      requisitionNo: jsonString(json['requisition_no']),
      requisitionItemId: jsonString(json['requisition_item']),
      itemName: jsonString(json['item_name']),
      itemSku: jsonString(json['item_sku']),
      itemId: jsonString(json['item_id']),
      uomId: jsonString(json['uom_id']),
      itemCategory: jsonString(json['item_category']),
      itemSubCategory: jsonString(json['item_sub_category']),
      requisitionItemType: jsonString(json['requisition_item_type']),
      itemTypeDisplay: jsonString(json['item_type_display']),
      projectWork: json['project_work'] as String?,
      projectWorkName: json['project_work_name'] as String?,
      requisitionQuantity: jsonString(json['requisition_quantity']),
      unit: jsonString(json['unit']),
      unitName: jsonString(json['unit_name']),
      unitSymbol: jsonString(json['unit_symbol']),
      unitPrice: jsonString(json['unit_price']),
      lineTotal: jsonString(json['line_total']),
      totalCommittedQuantityOnRequisitionDate: json['total_committed_quantity_on_requisition_date'] as String?,
      remainingQuantityOnRequisitionDate: json['remaining_quantity_on_requisition_date'] as String?,
      boqPlannedQuantity: json['boq_planned_quantity'] as String?,
      boqItemName: json['boq_item_name'] as String?,
      isOverBudget: jsonBool(json['is_over_budget']),
      overBudgetBy: json['over_budget_by'] as String?,
      orderedQuantity: jsonString(json['ordered_quantity']),
      receivedQuantity: jsonString(json['received_quantity']),
      orderStatus: jsonString(json['order_status']),
      orderStatusDisplay: jsonString(json['order_status_display']),
      receiveStatus: jsonString(json['receive_status']),
      receiveStatusDisplay: jsonString(json['receive_status_display']),
      issuedQuantity: json['issued_quantity'] as String?,
      issueStatus: jsonString(json['issue_status']),
      issueStatusDisplay: jsonString(json['issue_status_display']),
      pendingIssueQuantity: json['pending_issue_quantity'] as double?,
      transferredQuantity: json['transferred_quantity'] as String?,
      transferStatus: jsonString(json['transfer_status']),
      transferStatusDisplay: jsonString(json['transfer_status_display']),
      pendingTransferQuantity: json['pending_transfer_quantity'] as double?,
      requisitionRemarks: jsonString(json['requisition_remarks']),
      specification: jsonString(json['specification']),
      createdAt: jsonString(json['created_at']),
      updatedAt: jsonString(json['updated_at']),
      canAddToSummary: jsonBool(json['can_add_to_summary']),
    );
  }
}

class RequisitionLinesUtilsModel {
  final Map<String, dynamic> headerTypes;

  RequisitionLinesUtilsModel({required this.headerTypes});

  factory RequisitionLinesUtilsModel.fromJson(Map<String, dynamic> json) {
    return RequisitionLinesUtilsModel(
      headerTypes: jsonMap(json['header_type']),
    );
  }
}

class RaisedForPoResponse {
  final String id;
  final String requisitionNo;
  final String requisitionNoDisplay;
  final String requisitionId;
  final RequisitionInfoForPoRaiseResponse requisitionInfo;
  final String status;
  final String statusDisplay;
  final String remarks;
  final List<RequisitionLineItemForPoRaiseResponse> lineItems;
  final String createdBy;
  final String createdByName;
  final String createdByEmployeeId;
  final String createdAt;
  final String lastUpdatedBy;
  final String lastUpdatedByName;
  final String lastUpdatedAt;
  final bool canEdit;
  final bool canDelete;
  final bool canRaiseForRfq;

  RaisedForPoResponse({
    required this.id,
    required this.requisitionNo,
    required this.requisitionNoDisplay,
    required this.requisitionId,
    required this.requisitionInfo,
    required this.status,
    required this.statusDisplay,
    required this.remarks,
    required this.lineItems,
    required this.createdBy,
    required this.createdByName,
    required this.createdByEmployeeId,
    required this.createdAt,
    required this.lastUpdatedBy,
    required this.lastUpdatedByName,
    required this.lastUpdatedAt,
    required this.canEdit,
    required this.canDelete,
    required this.canRaiseForRfq,
  });

  factory RaisedForPoResponse.fromJson(Map<String, dynamic> json) {
    return RaisedForPoResponse(
      id: jsonString(json['id']),
      requisitionNo: jsonString(json['requisition_no']),
      requisitionNoDisplay: jsonString(json['requisition_no_display']),
      requisitionId: jsonString(json['requisition_id']),
      requisitionInfo: RequisitionInfoForPoRaiseResponse.fromJson(jsonMap(json['requisition_info'])),
      status: jsonString(json['status']),
      statusDisplay: jsonString(json['status_display']),
      remarks: jsonString(json['remarks']),
      lineItems: (json['line_items'] as List<dynamic>? ?? [])
        .map((e) => RequisitionLineItemForPoRaiseResponse.fromJson(e as Map<String, dynamic>))
        .toList(growable: false),
      createdBy: jsonString(json['created_by']),
      createdByName: jsonString(json['created_by_name']),
      createdByEmployeeId: jsonString(json['created_by_employee_id']),
      createdAt: jsonString(json['created_at']),
      lastUpdatedBy: jsonString(json['last_updated_by']),
      lastUpdatedByName: jsonString(json['last_updated_by_name']),
      lastUpdatedAt: jsonString(json['last_updated_at']),
      canEdit: jsonBool(json['can_edit']),
      canDelete: jsonBool(json['can_delete']),
      canRaiseForRfq: jsonBool(json['can_raise_for_rfq']),
    );
  }
}

class RequisitionInfoForPoRaiseResponse {
  final String id;
  final String requisitionNo;
  final String projectId;
  final String projectCode;
  final String projectName;
  final String requisitionStatus;
  final String statusDisplay;
  final double totalAmount;
  final DateTime? requiredByDate;
  final bool raisedForPo;
  final String requestedBy;
  final String requestedByName;

  RequisitionInfoForPoRaiseResponse({
    required this.id,
    required this.requisitionNo,
    required this.projectId,
    required this.projectCode,
    required this.projectName,
    required this.requisitionStatus,
    required this.statusDisplay,
    required this.totalAmount,
    required this.requiredByDate,
    required this.raisedForPo,
    required this.requestedBy,
    required this.requestedByName,
  });

  factory RequisitionInfoForPoRaiseResponse.fromJson(Map<String, dynamic> json) {
    return RequisitionInfoForPoRaiseResponse(
      id: jsonString(json['id']),
      requisitionNo: jsonString(json['requisition_no']),
      projectId: jsonString(json['project']),
      projectCode: jsonString(json['project_code']),
      projectName: jsonString(json['project_name']),
      requisitionStatus: jsonString(json['requisition_status']),
      statusDisplay: jsonString(json['status_display']),
      totalAmount: (json['total_amount'] as num?)?.toDouble() ?? 0.0,
      requiredByDate: jsonDateOrNull(json['required_by_date']),
      raisedForPo: jsonBool(json['raised_for_purchase_order']),
      requestedBy: jsonString(json['requested_by']),
      requestedByName: jsonString(json['requested_by_name']),
    );
  }
}

class RequisitionLineItemForPoRaiseResponse {
  final String id;
  final int lineNo;
  final String requisitionItemId;
  final String itemName;
  final String itemSku;
  final String requisitionItemType;
  final String itemTypeDisplay;
  final String requisitionQuantity;
  final String unit;
  final String unitName;
  final String unitSymbol;
  final String unitPrice;
  final String lineTotal;
  final String orderedQuantity;
  final String receivedQuantity;
  final String orderStatus;
  final String orderStatusDisplay;
  final String receiveStatus;
  final String receiveStatusDisplay;
  final String requisitionRemarks;
  final String specification;

  RequisitionLineItemForPoRaiseResponse({
    required this.id,
    required this.lineNo,
    required this.requisitionItemId,
    required this.itemName,
    required this.itemSku,
    required this.requisitionItemType,
    required this.itemTypeDisplay,
    required this.requisitionQuantity,
    required this.unit,
    required this.unitName,
    required this.unitSymbol,
    required this.unitPrice,
    required this.lineTotal,
    required this.orderedQuantity,
    required this.receivedQuantity,
    required this.orderStatus,
    required this.orderStatusDisplay,
    required this.receiveStatus,
    required this.receiveStatusDisplay,
    required this.requisitionRemarks,
    required this.specification
  });

  factory RequisitionLineItemForPoRaiseResponse.fromJson(Map<String, dynamic> json) {
    return RequisitionLineItemForPoRaiseResponse(
      id: jsonString(json['id']),
      lineNo: jsonInt(json['line_no']),
      requisitionItemId: jsonString(json['requisition_item']),
      itemName: jsonString(json['item_name']),
      itemSku: jsonString(json['item_sku']),
      requisitionItemType: jsonString(json['requisition_item_type']),
      itemTypeDisplay: jsonString(json['item_type_display']),
      requisitionQuantity: jsonString(json['requisition_quantity']),
      unit: jsonString(json['unit']),
      unitName: jsonString(json['unit_name']),
      unitSymbol: jsonString(json['unit_symbol']),
      unitPrice: jsonString(json['unit_price']),
      lineTotal: jsonString(json['line_total']),
      orderedQuantity: jsonString(json['ordered_quantity']),
      receivedQuantity: jsonString(json['received_quantity']),
      orderStatus: jsonString(json['order_status']),
      orderStatusDisplay: jsonString(json['order_status_display']),
      receiveStatus: jsonString(json['receive_status']),
      receiveStatusDisplay: jsonString(json['receive_status_display']),
      requisitionRemarks: jsonString(json['requisition_remarks']),
      specification: jsonString(json['specification']),
    );
  }
}

class BudgetSummaryModel {
  final String requisitionId;
  final String requisitionNo;
  final int totalLineItems;
  final int itemsWithBudget;
  final int itemsWithoutBudget;
  final int overBudgetItemsCount;
  final double totalRequestedValue;
  final double totalBudgetValue;
  final bool hasBudgetWarnings;
  final List<OverBudgetItemModel> overBudgetItems;
  final List<OverBudgetItemModel> itemsWithoutBudgetList;

  BudgetSummaryModel({
    required this.requisitionId,
    required this.requisitionNo,
    required this.totalLineItems,
    required this.itemsWithBudget,
    required this.itemsWithoutBudget,
    required this.overBudgetItemsCount,
    required this.totalRequestedValue,
    required this.totalBudgetValue,
    required this.hasBudgetWarnings,
    required this.overBudgetItems,
    required this.itemsWithoutBudgetList,
  });

  factory BudgetSummaryModel.fromJson(Map<String, dynamic> json) {
    return BudgetSummaryModel(
      requisitionId: json['requisition_id'] as String? ?? '',
      requisitionNo: json['requisition_no'] as String? ?? '',
      totalLineItems: json['total_line_items'] as int? ?? 0,
      itemsWithBudget: json['items_with_budget'] as int? ?? 0,
      itemsWithoutBudget: json['items_without_budget'] as int? ?? 0,
      overBudgetItemsCount: json['over_budget_items_count'] as int? ?? 0,
      totalRequestedValue: (json['total_requested_value'] as num?)?.toDouble() ?? 0.0,
      totalBudgetValue: (json['total_budget_value'] as num?)?.toDouble() ?? 0.0,
      hasBudgetWarnings: json['has_budget_warnings'] as bool? ?? false,
      overBudgetItems: (json['over_budget_items'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(OverBudgetItemModel.fromJson)
          .toList(growable: false),
      itemsWithoutBudgetList: (json['items_without_budget_list'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(OverBudgetItemModel.fromJson)
          .toList(growable: false),
    );
  }
}

class OverBudgetItemModel {
  final int lineNo;
  final String itemId;
  final String itemName;
  final double requestedQuantity;
  final String unit;
  final double lineTotal;
  final bool canAddToSummary;
  final String warning;

  OverBudgetItemModel({
    required this.lineNo,
    required this.itemId,
    required this.itemName,
    required this.requestedQuantity,
    required this.unit,
    required this.lineTotal,
    required this.canAddToSummary,
    required this.warning,
  });

  factory OverBudgetItemModel.fromJson(Map<String, dynamic> json) {
    return OverBudgetItemModel(
      lineNo: jsonInt(json['line_no']),
      itemId: json['item_id'] as String? ?? '',
      itemName: json['item_name'] as String? ?? '',
      requestedQuantity: (json['requested_quantity'] as num?)?.toDouble() ?? 0.0,
      unit: json['unit'] as String? ?? '',
      lineTotal: (json['line_total'] as num?)?.toDouble() ?? 0.0,
      canAddToSummary: json['can_add_to_summary'] as bool? ?? false,
      warning: json['warning'] as String? ?? '',
    );
  }
}
