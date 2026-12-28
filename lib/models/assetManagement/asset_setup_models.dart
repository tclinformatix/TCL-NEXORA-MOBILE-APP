import '../common/erp_utils_models.dart';

// The asset setup records: categories, their sub categories, the fields each
// asks an asset for, and who approves requests for a sub category.

String _text(dynamic value) => value?.toString() ?? '';

String? _optional(dynamic value) {
  final text = value?.toString() ?? '';
  return text.isEmpty ? null : text;
}

int _count(dynamic value) => int.tryParse(_text(value)) ?? 0;

double? _number(dynamic value) => double.tryParse(_text(value));

List<Map<String, dynamic>> _maps(dynamic value) => value is List
    ? value
          .whereType<Map>()
          .map(Map<String, dynamic>.from)
          .toList(growable: false)
    : const [];

/// One row of the category or the sub category list.
class AssetClassRow {
  final String id;
  final String name;
  final String code;

  /// A sub category's category.
  final String? categoryName;

  /// Categories only.
  final bool? isDepreciable;
  final String? depreciationMethod;
  final int? subCategoryCount;

  final int erpCount;

  const AssetClassRow({
    required this.id,
    required this.name,
    required this.code,
    this.categoryName,
    this.isDepreciable,
    this.depreciationMethod,
    this.subCategoryCount,
    this.erpCount = 0,
  });

  factory AssetClassRow.fromJson(Map<String, dynamic> json) => AssetClassRow(
    id: _text(json['id']),
    name: _text(json['name']),
    code: _text(json['code_prefix']),
    categoryName: _optional(json['category_name']),
    isDepreciable: json['default_is_depreciable'] as bool?,
    depreciationMethod: _optional(json['default_depreciation_method']),
    subCategoryCount: json['sub_category_counts'] == null
        ? null
        : _count(json['sub_category_counts']),
    erpCount: _count(json['asset_count']),
  );
}

/// A rule saying whether assets of a class must, may or never carry a field.
class AssetFieldRule {
  final String id;

  /// The field's display name; the server does not send its key.
  final String field;

  /// `REQUIRED`, `OPTIONAL` or `HIDDEN`.
  final String level;

  const AssetFieldRule({
    required this.id,
    required this.field,
    required this.level,
  });

  factory AssetFieldRule.fromJson(Map<String, dynamic> json) => AssetFieldRule(
    id: _text(json['id']),
    field: _text(json['field_name']),
    // Sent as the key by some serializers and as "Required" by others.
    level: _text(json['requirement']).toUpperCase(),
  );
}

/// A category or a sub category in full.
class AssetClassDetail {
  final String id;
  final String name;
  final String code;
  final String description;
  final String? categoryId;
  final String? categoryName;

  // The depreciation defaults, which only a category has.
  final bool isDepreciable;
  final String? method;
  final int? usefulLifeMonths;
  final double? residualPercent;
  final double? rate;
  final String? convention;

  /// The rules set on this record.
  final List<AssetFieldRule> rules;

  /// The rules a sub category takes from its category, which it cannot change.
  final List<AssetFieldRule> inheritedRules;

  const AssetClassDetail({
    required this.id,
    required this.name,
    required this.code,
    this.description = '',
    this.categoryId,
    this.categoryName,
    this.isDepreciable = false,
    this.method,
    this.usefulLifeMonths,
    this.residualPercent,
    this.rate,
    this.convention,
    this.rules = const [],
    this.inheritedRules = const [],
  });

  factory AssetClassDetail.fromJson(Map<String, dynamic> json) {
    List<AssetFieldRule> rules(String key) =>
        _maps(json[key]).map(AssetFieldRule.fromJson).toList(growable: false);
    return AssetClassDetail(
      id: _text(json['id']),
      name: _text(json['name']),
      code: _text(json['code_prefix']),
      description: _text(json['description']),
      categoryId: _optional(json['category_id']),
      categoryName: _optional(json['category_name']),
      isDepreciable: json['default_is_depreciable'] == true,
      method: _optional(json['default_depreciation_method']),
      usefulLifeMonths: _number(json['default_useful_life_months'])?.round(),
      residualPercent: _number(json['default_residual_percent']),
      rate: _number(json['default_depreciation_rate']),
      convention: _optional(json['default_convention']),
      rules: rules(
        json.containsKey('asset_sub_category_field_requirements')
            ? 'asset_sub_category_field_requirements'
            : 'asset_field_requirements',
      ),
      inheritedRules: rules('inherited_field_requirements'),
    );
  }
}

/// An asset as listed under its category or sub category.
class AssetSummary {
  final String id;
  final String code;
  final String name;
  final String? subCategoryName;
  final String status;
  final double? purchaseCost;
  final String? location;
  final String? custodian;

  const AssetSummary({
    required this.id,
    required this.code,
    required this.name,
    this.subCategoryName,
    this.status = '',
    this.purchaseCost,
    this.location,
    this.custodian,
  });

  factory AssetSummary.fromJson(Map<String, dynamic> json) => AssetSummary(
    id: _text(json['id']),
    code: _text(json['asset_code']),
    name: _text(json['name']),
    subCategoryName: _optional(json['sub_category_name']),
    status: _text(json['status']),
    purchaseCost: _number(json['purchase_cost']),
    location: _optional(json['current_location']),
    custodian: _optional(json['custodian']),
  );
}

/// One step of a sub category's approval chain.
class AssetApprovalLevel {
  final String id;
  final int number;
  final String name;
  final List<ErpEmployee> signatories;

  const AssetApprovalLevel({
    required this.id,
    required this.number,
    required this.name,
    this.signatories = const [],
  });

  factory AssetApprovalLevel.fromJson(Map<String, dynamic> json) =>
      AssetApprovalLevel(
        id: _text(json['id']),
        number: _count(json['level_number']),
        name: _text(json['name']),
        signatories: _maps(
          json['signatories'],
        ).map(ErpEmployee.fromJson).toList(growable: false),
      );
}
