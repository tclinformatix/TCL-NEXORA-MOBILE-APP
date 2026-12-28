import '../utils_company_model.dart';
import '../utils_paginated_list_model.dart';

// The requisition `utils` endpoint follows the ERP's MetadataBuilder contract:
// `?static=true` for choices and companies, and `?<key>=true` for one
// `{count, next, results}` block, searched with `<key>_search`.

String _text(dynamic value) => value?.toString() ?? '';

double? _optionalNumber(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '');
}

/// Reads one paged utils block. An ERP that has not had the utils refactor
/// yet answers the same keys with a bare array, which is taken as a single,
/// complete page.
UtilsPaginatedList<T> requisitionUtilsPage<T>(
  dynamic json,
  T Function(Map<String, dynamic>) parse,
) {
  if (json is List) {
    final items = json
        .whereType<Map>()
        .map((e) => parse(Map<String, dynamic>.from(e)))
        .toList(growable: false);
    return UtilsPaginatedList<T>(
      count: items.length,
      next: null,
      results: items,
    );
  }
  return UtilsPaginatedList<T>.fromJson(json, parse);
}

class RequisitionStaticUtils {
  final List<UtilsCompanyModel> companies;
  final Map<String, String> statuses;
  final Map<String, String> priorities;

  const RequisitionStaticUtils({
    this.companies = const [],
    this.statuses = const {},
    this.priorities = const {},
  });

  factory RequisitionStaticUtils.fromJson(Map<String, dynamic> json) {
    Map<String, String> choices(dynamic value) => value is Map
        ? value.map((k, v) => MapEntry(k.toString(), v.toString()))
        : const {};
    return RequisitionStaticUtils(
      companies: (json['companies'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(UtilsCompanyModel.fromJson)
          .toList(growable: false),
      statuses: choices(json['requisition_status']),
      priorities: choices(json['requisition_priority']),
    );
  }
}

/// A pickable record: [id] is what the API takes, [label] what is shown.
class RequisitionOption {
  final String id;
  final String label;

  const RequisitionOption({required this.id, required this.label});

  /// A project. Its id is the project *code*, which the list filter and the
  /// dependent utils lists take; [RequisitionProjectOption.projectId] is the
  /// key the create call takes.
  static RequisitionProjectOption project(Map<String, dynamic> json) =>
      RequisitionProjectOption(
        id: _text(json['project_code']),
        label: _text(json['project_name']),
        projectId: _text(json['project_id']),
      );

  static RequisitionOption employee(Map<String, dynamic> json) =>
      RequisitionOption(
        id: _text(json['employee_id']),
        label:
            '${_text(json['employee_full_name'])} '
            '(${_text(json['employee_id'])})',
      );

  static RequisitionOption warehouse(Map<String, dynamic> json) {
    final code = _text(json['code']);
    return RequisitionOption(
      id: _text(json['id']),
      label: code.isEmpty
          ? _text(json['name'])
          : '${_text(json['name'])} ($code)',
    );
  }

  static RequisitionOption costCenter(Map<String, dynamic> json) =>
      RequisitionOption(
        id: _text(json['id']),
        label: _text(json['cost_center_name']),
      );

  static RequisitionOption projectWork(Map<String, dynamic> json) =>
      RequisitionOption(
        id: _text(json['project_work_id']),
        label: _text(json['project_work_name']),
      );

  static RequisitionOption unit(Map<String, dynamic> json) {
    final symbol = _text(json['symbol']);
    return RequisitionOption(
      id: _text(json['id']),
      label: symbol.isEmpty
          ? _text(json['name'])
          : '${_text(json['name'])} ($symbol)',
    );
  }

  static RequisitionOption boqHeader(Map<String, dynamic> json) {
    final code = _text(json['code']);
    return RequisitionOption(
      id: _text(json['id']),
      label: code.isEmpty
          ? _text(json['title'])
          : '$code · ${_text(json['title'])}',
    );
  }

  static RequisitionOption boqLine(Map<String, dynamic> json) {
    final reference = _text(json['reference_to_client_BOQ']);
    return RequisitionOption(
      id: _text(json['id']),
      label: reference.isEmpty
          ? _text(json['item_name'])
          : '${_text(json['item_name'])} ($reference)',
    );
  }
}

class RequisitionProjectOption extends RequisitionOption {
  final String projectId;

  const RequisitionProjectOption({
    required super.id,
    required super.label,
    required this.projectId,
  });
}

/// What the budget allows for one item, as it stands now.
class RequisitionBudgetStats {
  final double? budgetQuantity;
  final double? committedQuantity;
  final double? approvedQuantity;
  final double? submittedQuantity;
  final double? remainingQuantity;
  final double? plannedRate;
  final String? unit;

  const RequisitionBudgetStats({
    this.budgetQuantity,
    this.committedQuantity,
    this.approvedQuantity,
    this.submittedQuantity,
    this.remainingQuantity,
    this.plannedRate,
    this.unit,
  });

  factory RequisitionBudgetStats.fromJson(Map<String, dynamic> json) =>
      RequisitionBudgetStats(
        budgetQuantity: _optionalNumber(json['budget_quantity']),
        committedQuantity: _optionalNumber(json['total_committed_quantity']),
        approvedQuantity: _optionalNumber(json['approved_quantity']),
        submittedQuantity: _optionalNumber(json['submitted_quantity']),
        remainingQuantity: _optionalNumber(
          json['remaining_quantity_on_budget'],
        ),
        plannedRate: _optionalNumber(json['planned_rate']),
        unit: json['unit']?.toString(),
      );
}

/// An inventory item a requisition line can ask for (`items-by-type/`). A
/// budgeted one carries its budget line and what is left of it.
class RequisitionItemOption {
  final String id;
  final String name;
  final String sku;
  final String category;
  final String? unitId;

  /// The item's own unit, to show it before the unit list reaches it.
  final String? unitLabel;
  final double? plannedRate;
  final String? budgetLineId;
  final RequisitionBudgetStats? budget;

  const RequisitionItemOption({
    required this.id,
    required this.name,
    required this.sku,
    this.category = '',
    this.unitId,
    this.unitLabel,
    this.plannedRate,
    this.budgetLineId,
    this.budget,
  });

  String get label => sku.isEmpty ? name : '$name ($sku)';

  factory RequisitionItemOption.fromJson(Map<String, dynamic> json) {
    final unit = json['base_uom'];
    final budget = json['budget_stats'];
    final budgetLine = _text(json['boq_budgeting_line_id']);
    return RequisitionItemOption(
      id: _text(json['id']),
      name: _text(json['name']),
      sku: _text(json['sku']),
      category: _text(json['category']),
      unitId: unit is Map ? unit['id']?.toString() : null,
      unitLabel: unit is Map
          ? RequisitionOption.unit(Map<String, dynamic>.from(unit)).label
          : null,
      plannedRate: _optionalNumber(json['boq_planned_rate']),
      budgetLineId: budgetLine.isEmpty ? null : budgetLine,
      budget: budget is Map
          ? RequisitionBudgetStats.fromJson(Map<String, dynamic>.from(budget))
          : null,
    );
  }
}
