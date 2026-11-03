int _asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

String _asString(dynamic v) => v?.toString() ?? '';

DateTime? _asDateTime(dynamic v) => DateTime.tryParse(v?.toString() ?? '');

// ── Utils ───────────────────────────────────────────────────────────────────

/// A company the user may scope the list to (`companies` in the static utils).
class DepartmentTypeCompany {
  final int id;
  final String name;
  final String shortName;

  const DepartmentTypeCompany({
    required this.id,
    required this.name,
    this.shortName = '',
  });

  factory DepartmentTypeCompany.fromJson(Map<String, dynamic> json) {
    return DepartmentTypeCompany(
      id: _asInt(json['id']),
      name: _asString(json['name']),
      shortName: _asString(json['short_name']),
    );
  }
}

/// `?static=true`: the companies the user can see (a plain list of
/// `{id, name, short_name}`). Nothing else is offered.
class DepartmentTypeUtilsResponse {
  final List<DepartmentTypeCompany> companies;

  const DepartmentTypeUtilsResponse({this.companies = const []});

  factory DepartmentTypeUtilsResponse.fromJson(Map<String, dynamic> json) {
    final raw = json['companies'];
    return DepartmentTypeUtilsResponse(
      companies: raw is List
          ? List.unmodifiable(
              raw
                  .whereType<Map<String, dynamic>>()
                  .map(DepartmentTypeCompany.fromJson)
                  .where((c) => c.id != 0),
            )
          : const [],
    );
  }
}

// ── Department type (list row) ──────────────────────────────────────────────

/// A department type as `fetch-all/` sends it. There is no details endpoint, so
/// this is everything the app knows about a record.
class DepartmentTypeModel {
  final int id;
  final int companyId;
  final String companyName;
  final String departmentType;
  final String description;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const DepartmentTypeModel({
    required this.id,
    required this.companyId,
    required this.companyName,
    required this.departmentType,
    this.description = '',
    this.createdAt,
    this.updatedAt,
  });

  factory DepartmentTypeModel.fromJson(Map<String, dynamic> json) {
    return DepartmentTypeModel(
      id: _asInt(json['id']),
      companyId: _asInt(json['company']),
      companyName: _asString(json['company_name']),
      departmentType: _asString(json['department_type']),
      description: _asString(json['description']),
      createdAt: _asDateTime(json['created_at']),
      updatedAt: _asDateTime(json['updated_at']),
    );
  }
}

class DepartmentTypeListResponseModel {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final List<DepartmentTypeModel> results;

  const DepartmentTypeListResponseModel({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.results,
  });

  factory DepartmentTypeListResponseModel.fromJson(Map<String, dynamic> json) {
    final resultsRaw = json['results'] as List<dynamic>? ?? const [];
    return DepartmentTypeListResponseModel(
      count: _asInt(json['count']),
      totalPages: _asInt(json['total_pages'], 1),
      currentPage: _asInt(json['current_page'], 1),
      pageSize: _asInt(json['page_size'], 20),
      results: resultsRaw
          .whereType<Map<String, dynamic>>()
          .map(DepartmentTypeModel.fromJson)
          .toList(growable: false),
    );
  }
}

// ── Form payload ────────────────────────────────────────────────────────────

/// What the create / edit form hands back. Create sends all three fields; an
/// update sends only the type and the description (the web never moves a type
/// to another company).
class DepartmentTypeFormData {
  final int companyId;
  final String departmentType;
  final String description;

  const DepartmentTypeFormData({
    required this.companyId,
    required this.departmentType,
    this.description = '',
  });

  Map<String, dynamic> toJson({bool forUpdate = false}) => {
    if (!forUpdate) 'company': companyId,
    'department_type': departmentType,
    'description': description,
  };
}

// ── Audit history module data ───────────────────────────────────────────────

/// What `{pk}/history/` says about the record itself: the model name and id.
class DepartmentTypeHistoryByIdData {
  final String? modelName;
  final String? recordId;

  const DepartmentTypeHistoryByIdData({this.modelName, this.recordId});

  factory DepartmentTypeHistoryByIdData.fromJson(Map<String, dynamic> json) {
    return DepartmentTypeHistoryByIdData(
      modelName: json['model_name']?.toString(),
      recordId: json['record_id']?.toString(),
    );
  }
}
