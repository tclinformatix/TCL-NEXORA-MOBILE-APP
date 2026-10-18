int _asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

/// Money arrives as a string (`"40000.00"`) from the serializer, but a plain
/// number is accepted too.
double _asDouble(dynamic v, [double fallback = 0]) {
  if (v is num) return v.toDouble();
  return double.tryParse(v?.toString() ?? '') ?? fallback;
}

DateTime? _asDate(dynamic v) {
  if (v == null) return null;
  return DateTime.tryParse(v.toString());
}

// ── Company ─────────────────────────────────────────────────────────────────

/// A company as it appears in the utils `companies` list and, with the same
/// keys, in a grade's embedded `company_details`.
class SalaryGradeCompanyModel {
  final int id;
  final String name;
  final String? shortName;

  const SalaryGradeCompanyModel({
    required this.id,
    required this.name,
    this.shortName,
  });

  factory SalaryGradeCompanyModel.fromJson(Map<String, dynamic> json) {
    return SalaryGradeCompanyModel(
      id: _asInt(json['id']),
      name: json['name'] as String? ?? '',
      shortName: json['short_name']?.toString(),
    );
  }
}

/// Response of `GET /salary-grades/utils/?static=true`.
class SalaryGradesUtilsResponse {
  final List<SalaryGradeCompanyModel> companies;

  const SalaryGradesUtilsResponse({required this.companies});

  factory SalaryGradesUtilsResponse.fromJson(Map<String, dynamic> json) {
    final companiesRaw = json['companies'] as List<dynamic>? ?? const [];
    return SalaryGradesUtilsResponse(
      companies: companiesRaw
          .whereType<Map<String, dynamic>>()
          .map(SalaryGradeCompanyModel.fromJson)
          .toList(growable: false),
    );
  }
}

/// One entry of the Status filter (`is_active=true|false`).
class SalaryGradeStatusOption {
  final bool value;
  final String label;

  const SalaryGradeStatusOption(this.value, this.label);
}

// ── Salary grade ────────────────────────────────────────────────────────────

/// A salary grade as `fetch-all/` sends it. There is no details endpoint, so
/// this is also what the details modal shows and what the edit form is seeded
/// from.
class SalaryGradeModel {
  final int id;
  final SalaryGradeCompanyModel? company;
  final String gradeName;
  final String gradeCode;
  final double minSalary;
  final double maxSalary;
  final String description;
  final bool isActive;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const SalaryGradeModel({
    required this.id,
    this.company,
    required this.gradeName,
    required this.gradeCode,
    required this.minSalary,
    required this.maxSalary,
    required this.description,
    required this.isActive,
    this.createdAt,
    this.updatedAt,
  });

  factory SalaryGradeModel.fromJson(Map<String, dynamic> json) {
    final companyRaw = json['company_details'];
    return SalaryGradeModel(
      id: _asInt(json['id']),
      company: companyRaw is Map<String, dynamic>
          ? SalaryGradeCompanyModel.fromJson(companyRaw)
          : null,
      gradeName: json['grade_name'] as String? ?? '',
      gradeCode: json['grade_code'] as String? ?? '',
      minSalary: _asDouble(json['min_salary']),
      maxSalary: _asDouble(json['max_salary']),
      description: json['description'] as String? ?? '',
      isActive: json['is_active'] as bool? ?? false,
      createdAt: _asDate(json['created_at']),
      updatedAt: _asDate(json['updated_at']),
    );
  }
}

class SalaryGradesListResponseModel {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final List<SalaryGradeModel> results;

  const SalaryGradesListResponseModel({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.results,
  });

  factory SalaryGradesListResponseModel.fromJson(Map<String, dynamic> json) {
    final resultsRaw = json['results'] as List<dynamic>? ?? const [];
    return SalaryGradesListResponseModel(
      count: _asInt(json['count']),
      totalPages: _asInt(json['total_pages'], 1),
      currentPage: _asInt(json['current_page'], 1),
      pageSize: _asInt(json['page_size'], 20),
      results: resultsRaw
          .whereType<Map<String, dynamic>>()
          .map(SalaryGradeModel.fromJson)
          .toList(growable: false),
    );
  }
}

// ── Audit history module data ───────────────────────────────────────────────

/// What `{pk}/history/` says about the record itself: just the model name and
/// id (the grade's name is not part of it, the caller already has that).
class SalaryGradeHistoryByIdData {
  final String? modelName;
  final String? recordId;

  const SalaryGradeHistoryByIdData({this.modelName, this.recordId});

  factory SalaryGradeHistoryByIdData.fromJson(Map<String, dynamic> json) {
    return SalaryGradeHistoryByIdData(
      modelName: json['model_name']?.toString(),
      recordId: json['record_id']?.toString(),
    );
  }
}
