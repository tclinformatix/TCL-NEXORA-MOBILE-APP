import 'salary_type_common_models.dart';

int _asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

/// Money and percentages arrive as strings (`"1500.00"`) from the serializer.
/// `null` stays `null`: a fixed type has no percentage and a percentage one has
/// no amount.
double? _asNullableDouble(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString());
}

DateTime? _asDate(dynamic v) {
  if (v == null) return null;
  return DateTime.tryParse(v.toString());
}

/// The calculation types, used until (and unless) the utils endpoint sends the
/// real list.
const List<SalaryTypeChoice> defaultBonusCalculationTypes = [
  SalaryTypeChoice('FIXED', 'Fixed Amount'),
  SalaryTypeChoice('PERCENTAGE', 'Percentage of Salary'),
  SalaryTypeChoice('PERFORMANCE', 'Performance Based'),
];

/// A bonus type as `fetch-all/` sends it. The details page has its own, richer
/// [BonusTypeDetailModel].
class BonusTypeModel {
  final int id;
  final String bonusName;
  final String bonusCode;

  /// `FIXED`, `PERCENTAGE` or `PERFORMANCE`.
  final String calculationType;
  final String calculationTypeDisplay;

  /// The amount of a fixed type, or the optional baseline of a performance one.
  final double? defaultAmount;

  /// The share of salary of a percentage type.
  final double? percentage;
  final bool isTaxable;
  final bool isRecurring;
  final bool isActive;

  const BonusTypeModel({
    required this.id,
    required this.bonusName,
    required this.bonusCode,
    required this.calculationType,
    required this.calculationTypeDisplay,
    this.defaultAmount,
    this.percentage,
    required this.isTaxable,
    required this.isRecurring,
    required this.isActive,
  });

  factory BonusTypeModel.fromJson(Map<String, dynamic> json) {
    return BonusTypeModel(
      id: _asInt(json['id']),
      bonusName: json['bonus_name'] as String? ?? '',
      bonusCode: json['bonus_code'] as String? ?? '',
      calculationType: json['calculation_type'] as String? ?? 'FIXED',
      calculationTypeDisplay: json['calculation_type_display'] as String? ?? '',
      defaultAmount: _asNullableDouble(json['default_amount']),
      percentage: _asNullableDouble(json['percentage']),
      isTaxable: json['is_taxable'] as bool? ?? false,
      isRecurring: json['is_recurring'] as bool? ?? false,
      isActive: json['is_active'] as bool? ?? false,
    );
  }

  bool get isPercentage => calculationType == 'PERCENTAGE';
  bool get isPerformance => calculationType == 'PERFORMANCE';
}

/// A bonus type as `{pk}/details/` (and create / update) sends it.
class BonusTypeDetailModel {
  final int id;
  final SalaryTypeCompanyModel? company;
  final String bonusName;
  final String bonusCode;
  final String calculationType;
  final String calculationTypeDisplay;
  final double? defaultAmount;
  final double? percentage;
  final bool isTaxable;
  final bool isRecurring;
  final bool isActive;
  final String description;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const BonusTypeDetailModel({
    required this.id,
    this.company,
    required this.bonusName,
    required this.bonusCode,
    required this.calculationType,
    required this.calculationTypeDisplay,
    this.defaultAmount,
    this.percentage,
    required this.isTaxable,
    required this.isRecurring,
    required this.isActive,
    required this.description,
    this.createdAt,
    this.updatedAt,
  });

  factory BonusTypeDetailModel.fromJson(Map<String, dynamic> json) {
    final companyRaw = json['company_details'];
    return BonusTypeDetailModel(
      id: _asInt(json['id']),
      // The serializer sends `{}` when there is no company.
      company: companyRaw is Map<String, dynamic> && companyRaw.isNotEmpty
          ? SalaryTypeCompanyModel.fromJson(companyRaw)
          : null,
      bonusName: json['bonus_name'] as String? ?? '',
      bonusCode: json['bonus_code'] as String? ?? '',
      calculationType: json['calculation_type'] as String? ?? 'FIXED',
      calculationTypeDisplay: json['calculation_type_display'] as String? ?? '',
      defaultAmount: _asNullableDouble(json['default_amount']),
      percentage: _asNullableDouble(json['percentage']),
      isTaxable: json['is_taxable'] as bool? ?? false,
      isRecurring: json['is_recurring'] as bool? ?? false,
      isActive: json['is_active'] as bool? ?? false,
      description: json['description'] as String? ?? '',
      createdAt: _asDate(json['created_at']),
      updatedAt: _asDate(json['updated_at']),
    );
  }

  bool get isPercentage => calculationType == 'PERCENTAGE';
  bool get isPerformance => calculationType == 'PERFORMANCE';
}

class BonusTypesListResponseModel {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final List<BonusTypeModel> results;

  const BonusTypesListResponseModel({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.results,
  });

  factory BonusTypesListResponseModel.fromJson(Map<String, dynamic> json) {
    final resultsRaw = json['results'] as List<dynamic>? ?? const [];
    return BonusTypesListResponseModel(
      count: _asInt(json['count']),
      totalPages: _asInt(json['total_pages'], 1),
      currentPage: _asInt(json['current_page'], 1),
      pageSize: _asInt(json['page_size'], 20),
      results: resultsRaw
          .whereType<Map<String, dynamic>>()
          .map(BonusTypeModel.fromJson)
          .toList(growable: false),
    );
  }
}
