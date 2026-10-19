import 'salary_type_common_models.dart';

int _asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

/// Money and percentages arrive as strings (`"40000.00"`) from the serializer,
/// but a plain number is accepted too.
double _asDouble(dynamic v, [double fallback = 0]) {
  if (v is num) return v.toDouble();
  return double.tryParse(v?.toString() ?? '') ?? fallback;
}

DateTime? _asDate(dynamic v) {
  if (v == null) return null;
  return DateTime.tryParse(v.toString());
}

/// The calculation types, used until (and unless) the utils endpoint sends the
/// real list.
const List<SalaryTypeChoice> defaultAllowanceCalculationTypes = [
  SalaryTypeChoice('FIXED', 'Fixed Amount'),
  SalaryTypeChoice('PERCENTAGE', 'Percentage of Base Salary'),
];

/// An allowance type as `fetch-all/` sends it. The details page has its own,
/// richer [SalaryAllowanceTypeDetailModel].
class SalaryAllowanceTypeModel {
  final int id;
  final String allowanceName;
  final String allowanceCode;

  /// `FIXED` or `PERCENTAGE`.
  final String calculationType;
  final String calculationTypeDisplay;
  final double defaultAmount;
  final bool isTaxable;
  final bool isMandatory;
  final bool isActive;

  const SalaryAllowanceTypeModel({
    required this.id,
    required this.allowanceName,
    required this.allowanceCode,
    required this.calculationType,
    required this.calculationTypeDisplay,
    required this.defaultAmount,
    required this.isTaxable,
    required this.isMandatory,
    required this.isActive,
  });

  factory SalaryAllowanceTypeModel.fromJson(Map<String, dynamic> json) {
    return SalaryAllowanceTypeModel(
      id: _asInt(json['id']),
      allowanceName: json['allowance_name'] as String? ?? '',
      allowanceCode: json['allowance_code'] as String? ?? '',
      calculationType: json['calculation_type'] as String? ?? 'FIXED',
      calculationTypeDisplay: json['calculation_type_display'] as String? ?? '',
      defaultAmount: _asDouble(json['default_amount']),
      isTaxable: json['is_taxable'] as bool? ?? false,
      isMandatory: json['is_mandatory'] as bool? ?? false,
      isActive: json['is_active'] as bool? ?? false,
    );
  }

  bool get isPercentage => calculationType == 'PERCENTAGE';
}

/// An allowance type as `{pk}/details/` (and create / update) sends it.
class SalaryAllowanceTypeDetailModel {
  final int id;
  final SalaryTypeCompanyModel? company;
  final String allowanceName;
  final String allowanceCode;
  final String calculationType;
  final String calculationTypeDisplay;
  final double defaultAmount;
  final bool isTaxable;
  final bool isMandatory;
  final bool isActive;
  final String description;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const SalaryAllowanceTypeDetailModel({
    required this.id,
    this.company,
    required this.allowanceName,
    required this.allowanceCode,
    required this.calculationType,
    required this.calculationTypeDisplay,
    required this.defaultAmount,
    required this.isTaxable,
    required this.isMandatory,
    required this.isActive,
    required this.description,
    this.createdAt,
    this.updatedAt,
  });

  factory SalaryAllowanceTypeDetailModel.fromJson(Map<String, dynamic> json) {
    final companyRaw = json['company_details'];
    return SalaryAllowanceTypeDetailModel(
      id: _asInt(json['id']),
      // The serializer sends `{}` when there is no company.
      company: companyRaw is Map<String, dynamic> && companyRaw.isNotEmpty
          ? SalaryTypeCompanyModel.fromJson(companyRaw)
          : null,
      allowanceName: json['allowance_name'] as String? ?? '',
      allowanceCode: json['allowance_code'] as String? ?? '',
      calculationType: json['calculation_type'] as String? ?? 'FIXED',
      calculationTypeDisplay: json['calculation_type_display'] as String? ?? '',
      defaultAmount: _asDouble(json['default_amount']),
      isTaxable: json['is_taxable'] as bool? ?? false,
      isMandatory: json['is_mandatory'] as bool? ?? false,
      isActive: json['is_active'] as bool? ?? false,
      description: json['description'] as String? ?? '',
      createdAt: _asDate(json['created_at']),
      updatedAt: _asDate(json['updated_at']),
    );
  }

  bool get isPercentage => calculationType == 'PERCENTAGE';
}

class SalaryAllowanceTypesListResponseModel {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final List<SalaryAllowanceTypeModel> results;

  const SalaryAllowanceTypesListResponseModel({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.results,
  });

  factory SalaryAllowanceTypesListResponseModel.fromJson(
    Map<String, dynamic> json,
  ) {
    final resultsRaw = json['results'] as List<dynamic>? ?? const [];
    return SalaryAllowanceTypesListResponseModel(
      count: _asInt(json['count']),
      totalPages: _asInt(json['total_pages'], 1),
      currentPage: _asInt(json['current_page'], 1),
      pageSize: _asInt(json['page_size'], 20),
      results: resultsRaw
          .whereType<Map<String, dynamic>>()
          .map(SalaryAllowanceTypeModel.fromJson)
          .toList(growable: false),
    );
  }
}
