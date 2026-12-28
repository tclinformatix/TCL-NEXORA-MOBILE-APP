import '../utils_company_model.dart';
import 'requisition_utils_models.dart';

// Daily Site Requisitions: the requisition lines put on one day's sheet,
// grouped by project and then by header type.

String _text(dynamic value) => value?.toString() ?? '';

String? _optional(dynamic value) {
  final text = value?.toString();
  return (text == null || text.isEmpty) ? null : text;
}

double? _optionalNumber(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '');
}

double _number(dynamic value) => _optionalNumber(value) ?? 0;

List<T> _list<T>(dynamic value, T Function(Map<String, dynamic>) parse) {
  if (value is! List) return const [];
  return value
      .whereType<Map>()
      .map((e) => parse(Map<String, dynamic>.from(e)))
      .toList(growable: false);
}

/// One requisition line on a day's sheet.
class DailySiteLine {
  final String id;
  final String headerType;

  /// The requisition it came from.
  final String? requisitionId;
  final String requisitionNo;
  final String? itemName;

  /// The requisition line's own remarks.
  final String? description;
  final String? unit;

  /// What the requisition line asked for, and the part of it on this sheet.
  final double requestedQuantity;
  final double stagedQuantity;
  final bool isPartial;
  final double unitPrice;
  final double lineTotal;
  final double amount;
  final double paid;
  final double due;
  final double approved;
  final String? remarks;

  const DailySiteLine({
    required this.id,
    this.headerType = '',
    this.requisitionId,
    this.requisitionNo = '',
    this.itemName,
    this.description,
    this.unit,
    this.requestedQuantity = 0,
    this.stagedQuantity = 0,
    this.isPartial = false,
    this.unitPrice = 0,
    this.lineTotal = 0,
    this.amount = 0,
    this.paid = 0,
    this.due = 0,
    this.approved = 0,
    this.remarks,
  });

  /// What to call the line: its item, else its requisition.
  String get title => itemName ?? requisitionNo;

  /// What staging [staged] of this line costs, by the server's own rule:
  /// the unit price, or a share of the line total when there is none.
  double amountFor(double staged) {
    if (requestedQuantity > 0 && (staged - requestedQuantity).abs() < 0.0005) {
      return lineTotal;
    }
    if (unitPrice > 0) return staged * unitPrice;
    return requestedQuantity > 0
        ? lineTotal * staged / requestedQuantity
        : lineTotal;
  }

  factory DailySiteLine.fromJson(Map<String, dynamic> json) {
    final requested = _number(json['requisition_quantity']);
    return DailySiteLine(
      id: _text(json['id']),
      headerType: _text(json['header_type']),
      requisitionId: _optional(json['requisition_pk']),
      // The API spells it this way.
      requisitionNo: _text(json['requistion_no'] ?? json['requisition_no']),
      itemName: _optional(json['item_name']),
      description: _optional(json['description']),
      unit: _optional(json['unit_name']),
      requestedQuantity: requested,
      stagedQuantity:
          _optionalNumber(json['effective_staged_quantity']) ?? requested,
      isPartial: json['is_partial'] == true,
      unitPrice: _number(json['unit_price']),
      lineTotal: _number(json['line_total']),
      amount: _number(json['amount']),
      paid: _number(json['paid']),
      due: _number(json['due']),
      approved: _number(json['approved_amount']),
      remarks: _optional(json['remarks']),
    );
  }
}

class DailySiteTotals {
  final double amount;
  final double paid;
  final double due;
  final double approved;

  const DailySiteTotals({
    this.amount = 0,
    this.paid = 0,
    this.due = 0,
    this.approved = 0,
  });

  factory DailySiteTotals.of(Iterable<DailySiteLine> lines) {
    var amount = 0.0, paid = 0.0, due = 0.0, approved = 0.0;
    for (final line in lines) {
      amount += line.amount;
      paid += line.paid;
      due += line.due;
      approved += line.approved;
    }
    return DailySiteTotals(
      amount: amount,
      paid: paid,
      due: due,
      approved: approved,
    );
  }
}

/// A project's lines of one header type ("Fuel", "Overhead", …).
class DailySiteSection {
  final String headerType;
  final String label;
  final List<DailySiteLine> lines;

  const DailySiteSection({
    required this.headerType,
    required this.label,
    required this.lines,
  });

  DailySiteTotals get totals => DailySiteTotals.of(lines);

  factory DailySiteSection.fromJson(
    Map<String, dynamic> json,
  ) => DailySiteSection(
    headerType: _text(json['header_type']),
    label: _optional(json['header_type_display']) ?? _text(json['header_type']),
    lines: _list(json['line_items'], DailySiteLine.fromJson),
  );
}

class DailySiteProject {
  final String id;
  final String name;
  final List<DailySiteSection> sections;

  const DailySiteProject({
    required this.id,
    required this.name,
    required this.sections,
  });

  Iterable<DailySiteLine> get lines => sections.expand((s) => s.lines);

  DailySiteTotals get totals => DailySiteTotals.of(lines);

  int get partialCount => lines.where((l) => l.isPartial).length;

  factory DailySiteProject.fromJson(Map<String, dynamic> json) =>
      DailySiteProject(
        id: _text(json['project_id']),
        name: _optional(json['project_name']) ?? 'Project',
        sections: _list(json['header_types'], DailySiteSection.fromJson),
      );
}

/// The projects of a `list/` answer: `{data: [...]}`, or the bare array an
/// older ERP sends.
List<DailySiteProject> dailySiteProjects(dynamic json) => _list(
  json is Map ? json['data'] ?? json['results'] : json,
  DailySiteProject.fromJson,
);

/// The header types and companies the page's filters and forms choose from.
class DailySiteStaticUtils {
  final List<UtilsCompanyModel> companies;
  final Map<String, String> headerTypes;

  const DailySiteStaticUtils({
    this.companies = const [],
    this.headerTypes = const {},
  });

  factory DailySiteStaticUtils.fromJson(Map<String, dynamic> json) {
    final types = json['header_type'];
    return DailySiteStaticUtils(
      companies: (json['companies'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(UtilsCompanyModel.fromJson)
          .toList(growable: false),
      headerTypes: types is Map
          ? types.map((k, v) => MapEntry(k.toString(), v.toString()))
          : const {},
    );
  }
}

/// A requisition of a project, to pick a line from.
RequisitionOption dailySiteRequisitionOption(Map<String, dynamic> json) =>
    RequisitionOption(
      id: _text(json['id']),
      label: _text(json['requisition_no']),
    );

/// A requisition line that can be put on today's sheet.
class DailySiteLineOption extends RequisitionOption {
  final double amount;

  const DailySiteLineOption({
    required super.id,
    required super.label,
    required this.amount,
  });

  factory DailySiteLineOption.fromJson(Map<String, dynamic> json) =>
      DailySiteLineOption(
        id: _text(json['id']),
        label:
            'Line ${_text(json['line_no'])} · '
            '${_text(json['requisition_item'])}',
        amount: _number(json['amount']),
      );
}
