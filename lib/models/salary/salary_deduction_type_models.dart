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

/// Like [_asDouble] but `null` stays `null`: the cap is optional.
double? _asNullableDouble(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString());
}

DateTime? _asDate(dynamic v) {
  if (v == null) return null;
  return DateTime.tryParse(v.toString());
}

/// The calculation types and categories, used until (and unless) the utils
/// endpoint sends the real lists.
const List<SalaryTypeChoice> defaultDeductionCalculationTypes = [
  SalaryTypeChoice('FIXED', 'Fixed Amount'),
  SalaryTypeChoice('PERCENTAGE', 'Percentage of Gross Salary'),
];

const List<SalaryTypeChoice> defaultDeductionCategories = [
  SalaryTypeChoice('TAX', 'Tax'),
  SalaryTypeChoice('STATUTORY', 'Statutory Deduction'),
  SalaryTypeChoice('INSURANCE', 'Insurance'),
  SalaryTypeChoice('LOAN', 'Loan Repayment'),
  SalaryTypeChoice('ADVANCE', 'Salary Advance'),
  SalaryTypeChoice('VOLUNTARY', 'Voluntary Deduction'),
  SalaryTypeChoice('OTHER', 'Other'),
];

/// A deduction type as `fetch-all/` sends it. The details page has its own,
/// richer [SalaryDeductionTypeDetailModel].
class SalaryDeductionTypeModel {
  final int id;
  final String deductionName;
  final String deductionCode;

  /// `TAX`, `STATUTORY`, `INSURANCE`, `LOAN`, `ADVANCE`, `VOLUNTARY`, `OTHER`.
  final String category;
  final String categoryDisplay;

  /// `FIXED` or `PERCENTAGE`.
  final String calculationType;
  final String calculationTypeDisplay;
  final double defaultAmount;

  /// The most that can be deducted; `null` means no cap.
  final double? maxDeductionAmount;
  final bool isMandatory;
  final bool isActive;

  const SalaryDeductionTypeModel({
    required this.id,
    required this.deductionName,
    required this.deductionCode,
    required this.category,
    required this.categoryDisplay,
    required this.calculationType,
    required this.calculationTypeDisplay,
    required this.defaultAmount,
    this.maxDeductionAmount,
    required this.isMandatory,
    required this.isActive,
  });

  factory SalaryDeductionTypeModel.fromJson(Map<String, dynamic> json) {
    return SalaryDeductionTypeModel(
      id: _asInt(json['id']),
      deductionName: json['deduction_name'] as String? ?? '',
      deductionCode: json['deduction_code'] as String? ?? '',
      category: json['category'] as String? ?? 'OTHER',
      categoryDisplay: json['category_display'] as String? ?? '',
      calculationType: json['calculation_type'] as String? ?? 'FIXED',
      calculationTypeDisplay: json['calculation_type_display'] as String? ?? '',
      defaultAmount: _asDouble(json['default_amount']),
      maxDeductionAmount: _asNullableDouble(json['max_deduction_amount']),
      isMandatory: json['is_mandatory'] as bool? ?? false,
      isActive: json['is_active'] as bool? ?? false,
    );
  }

  bool get isPercentage => calculationType == 'PERCENTAGE';
}

/// A deduction type as `{pk}/details/` (and create / update) sends it.
class SalaryDeductionTypeDetailModel {
  final int id;
  final SalaryTypeCompanyModel? company;
  final String deductionName;
  final String deductionCode;
  final String category;
  final String categoryDisplay;
  final String calculationType;
  final String calculationTypeDisplay;
  final double defaultAmount;
  final double? maxDeductionAmount;
  final bool isMandatory;
  final bool isActive;
  final String description;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const SalaryDeductionTypeDetailModel({
    required this.id,
    this.company,
    required this.deductionName,
    required this.deductionCode,
    required this.category,
    required this.categoryDisplay,
    required this.calculationType,
    required this.calculationTypeDisplay,
    required this.defaultAmount,
    this.maxDeductionAmount,
    required this.isMandatory,
    required this.isActive,
    required this.description,
    this.createdAt,
    this.updatedAt,
  });

  factory SalaryDeductionTypeDetailModel.fromJson(Map<String, dynamic> json) {
    final companyRaw = json['company_details'];
    return SalaryDeductionTypeDetailModel(
      id: _asInt(json['id']),
      // The serializer sends `{}` when there is no company.
      company: companyRaw is Map<String, dynamic> && companyRaw.isNotEmpty
          ? SalaryTypeCompanyModel.fromJson(companyRaw)
          : null,
      deductionName: json['deduction_name'] as String? ?? '',
      deductionCode: json['deduction_code'] as String? ?? '',
      category: json['category'] as String? ?? 'OTHER',
      categoryDisplay: json['category_display'] as String? ?? '',
      calculationType: json['calculation_type'] as String? ?? 'FIXED',
      calculationTypeDisplay: json['calculation_type_display'] as String? ?? '',
      defaultAmount: _asDouble(json['default_amount']),
      maxDeductionAmount: _asNullableDouble(json['max_deduction_amount']),
      isMandatory: json['is_mandatory'] as bool? ?? false,
      isActive: json['is_active'] as bool? ?? false,
      description: json['description'] as String? ?? '',
      createdAt: _asDate(json['created_at']),
      updatedAt: _asDate(json['updated_at']),
    );
  }

  bool get isPercentage => calculationType == 'PERCENTAGE';
}

class SalaryDeductionTypesListResponseModel {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final List<SalaryDeductionTypeModel> results;

  const SalaryDeductionTypesListResponseModel({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.results,
  });

  factory SalaryDeductionTypesListResponseModel.fromJson(
    Map<String, dynamic> json,
  ) {
    final resultsRaw = json['results'] as List<dynamic>? ?? const [];
    return SalaryDeductionTypesListResponseModel(
      count: _asInt(json['count']),
      totalPages: _asInt(json['total_pages'], 1),
      currentPage: _asInt(json['current_page'], 1),
      pageSize: _asInt(json['page_size'], 20),
      results: resultsRaw
          .whereType<Map<String, dynamic>>()
          .map(SalaryDeductionTypeModel.fromJson)
          .toList(growable: false),
    );
  }
}
