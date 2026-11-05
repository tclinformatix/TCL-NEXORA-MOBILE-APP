import 'package:intl/intl.dart';

int _asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

String _asString(dynamic v) => v?.toString() ?? '';

DateTime? _asDateTime(dynamic v) => DateTime.tryParse(v?.toString() ?? '');

/// `ownership_percentage` is a `DecimalField`, which the API sends as a string
/// ("51.00") unless it is configured to send numbers; both are read. Absent or
/// unreadable is `null` (the stake is optional).
double? _asPercent(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  final text = v.toString().trim();
  return text.isEmpty ? null : double.tryParse(text);
}

/// `start_date` / `end_date` are calendar dates ("2024-01-31"), not moments: they
/// are read as local midnight so no timezone can move one to the neighbouring
/// day.
DateTime? _asDate(dynamic v) {
  final text = v?.toString() ?? '';
  if (text.length < 10) return null;
  final parsed = DateTime.tryParse(text.substring(0, 10));
  return parsed == null
      ? null
      : DateTime(parsed.year, parsed.month, parsed.day);
}

/// "51%" or "51.25%": whole numbers without decimals, the rest as the API's two
/// decimals trimmed of a trailing zero.
String formatOwnershipPercentage(double value) {
  final fixed = value.toStringAsFixed(2);
  final trimmed = fixed.endsWith('.00')
      ? fixed.substring(0, fixed.length - 3)
      : fixed.endsWith('0')
      ? fixed.substring(0, fixed.length - 1)
      : fixed;
  return '$trimmed%';
}

// ── Utils ───────────────────────────────────────────────────────────────────

/// One entry of the fixed relationship-type list: the stored `value`
/// ("SUBSIDIARY") and its display `label` ("Subsidiary").
class CompanyRelationshipChoice {
  final String value;
  final String label;

  const CompanyRelationshipChoice(this.value, this.label);
}

/// A company a relationship can be about (`companies` in the static utils).
class CompanyRelationshipCompany {
  final int id;
  final String name;
  final String shortName;

  const CompanyRelationshipCompany({
    required this.id,
    required this.name,
    this.shortName = '',
  });

  factory CompanyRelationshipCompany.fromJson(Map<String, dynamic> json) {
    return CompanyRelationshipCompany(
      id: _asInt(json['id']),
      name: _asString(json['name']),
      shortName: _asString(json['short_name']),
    );
  }
}

/// `?static=true`: every company (the user's own first) and the relationship
/// types. The types arrive as a choices map (`{SUBSIDIARY: "Subsidiary"}`); a
/// `[{value, label}]` list or `[[value, label]]` pairs are read too.
class CompanyRelationshipUtilsResponse {
  final List<CompanyRelationshipCompany> companies;
  final List<CompanyRelationshipChoice> relationshipTypes;

  const CompanyRelationshipUtilsResponse({
    this.companies = const [],
    this.relationshipTypes = const [],
  });

  factory CompanyRelationshipUtilsResponse.fromJson(Map<String, dynamic> json) {
    final companiesRaw = json['companies'];
    return CompanyRelationshipUtilsResponse(
      companies: companiesRaw is List
          ? List.unmodifiable(
              companiesRaw
                  .whereType<Map<String, dynamic>>()
                  .map(CompanyRelationshipCompany.fromJson)
                  .where((c) => c.id != 0),
            )
          : const [],
      relationshipTypes: _parseChoices(json['relationship_types']),
    );
  }
}

List<CompanyRelationshipChoice> _parseChoices(dynamic raw) {
  final choices = <CompanyRelationshipChoice>[];
  if (raw is Map) {
    raw.forEach((key, label) {
      final value = key.toString();
      choices.add(CompanyRelationshipChoice(value, label?.toString() ?? value));
    });
  } else if (raw is List) {
    for (final item in raw) {
      if (item is Map) {
        final value = item['value']?.toString() ?? '';
        if (value.isEmpty) continue;
        choices.add(
          CompanyRelationshipChoice(value, item['label']?.toString() ?? value),
        );
      } else if (item is List && item.isNotEmpty) {
        final value = item.first?.toString() ?? '';
        if (value.isEmpty) continue;
        choices.add(
          CompanyRelationshipChoice(
            value,
            item.length > 1 ? (item[1]?.toString() ?? value) : value,
          ),
        );
      }
    }
  }
  return List.unmodifiable(choices);
}

// ── Company relationship (list row) ─────────────────────────────────────────

/// A relationship as `fetch-all/` sends it: one company (`from`) related to
/// another (`to`) by a type, with an optional stake and period.
class CompanyRelationshipListItem {
  final int id;
  final int fromCompanyId;
  final String fromCompanyName;
  final int toCompanyId;
  final String toCompanyName;

  /// The stored code ("SUBSIDIARY").
  final String relationshipType;
  final String relationshipTypeDisplay;

  /// The share `from` holds in `to`, 0–100, when the relationship has one.
  final double? ownershipPercentage;
  final DateTime? startDate;
  final DateTime? endDate;
  final String description;

  /// Computed by the server: no end date, or one that has not passed.
  final bool isActive;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const CompanyRelationshipListItem({
    required this.id,
    required this.fromCompanyId,
    required this.fromCompanyName,
    required this.toCompanyId,
    required this.toCompanyName,
    required this.relationshipType,
    this.relationshipTypeDisplay = '',
    this.ownershipPercentage,
    this.startDate,
    this.endDate,
    this.description = '',
    this.isActive = true,
    this.createdAt,
    this.updatedAt,
  });

  /// The type as people read it; the stored code when the server sent no
  /// display text.
  String get typeLabel => relationshipTypeDisplay.isNotEmpty
      ? relationshipTypeDisplay
      : relationshipType;

  /// "Active" while the relationship has no end date or one that has not
  /// passed; "Expired" otherwise.
  String get statusLabel => isActive ? 'Active' : 'Expired';

  /// "Fromco → Toco", the way the web titles a relationship.
  String get title =>
      '${fromCompanyName.isEmpty ? 'Company' : fromCompanyName} → '
      '${toCompanyName.isEmpty ? 'Company' : toCompanyName}';

  factory CompanyRelationshipListItem.fromJson(Map<String, dynamic> json) {
    return CompanyRelationshipListItem(
      id: _asInt(json['id']),
      fromCompanyId: _asInt(json['from_company']),
      fromCompanyName: _asString(json['from_company_name']),
      toCompanyId: _asInt(json['to_company']),
      toCompanyName: _asString(json['to_company_name']),
      relationshipType: _asString(json['relationship_type']),
      relationshipTypeDisplay: _asString(json['relationship_type_display']),
      ownershipPercentage: _asPercent(json['ownership_percentage']),
      startDate: _asDate(json['start_date']),
      endDate: _asDate(json['end_date']),
      description: _asString(json['description']),
      isActive: json['is_active'] != false,
      createdAt: _asDateTime(json['created_at']),
      updatedAt: _asDateTime(json['updated_at']),
    );
  }
}

class CompanyRelationshipListResponseModel {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final List<CompanyRelationshipListItem> results;

  const CompanyRelationshipListResponseModel({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.results,
  });

  factory CompanyRelationshipListResponseModel.fromJson(
    Map<String, dynamic> json,
  ) {
    final resultsRaw = json['results'] as List<dynamic>? ?? const [];
    return CompanyRelationshipListResponseModel(
      count: _asInt(json['count']),
      totalPages: _asInt(json['total_pages'], 1),
      currentPage: _asInt(json['current_page'], 1),
      pageSize: _asInt(json['page_size'], 20),
      results: resultsRaw
          .whereType<Map<String, dynamic>>()
          .map(CompanyRelationshipListItem.fromJson)
          .toList(growable: false),
    );
  }
}

// ── Company relationship (details) ──────────────────────────────────────────

/// A relationship as `{pk}/details/` sends it: the list row plus the short name
/// of each company.
class CompanyRelationshipDetailModel extends CompanyRelationshipListItem {
  final String fromCompanyShortName;
  final String toCompanyShortName;

  const CompanyRelationshipDetailModel({
    required super.id,
    required super.fromCompanyId,
    super.fromCompanyName = '',
    required super.toCompanyId,
    super.toCompanyName = '',
    required super.relationshipType,
    super.relationshipTypeDisplay,
    super.ownershipPercentage,
    super.startDate,
    super.endDate,
    super.description,
    super.isActive,
    super.createdAt,
    super.updatedAt,
    this.fromCompanyShortName = '',
    this.toCompanyShortName = '',
  });

  factory CompanyRelationshipDetailModel.fromJson(Map<String, dynamic> json) {
    final row = CompanyRelationshipListItem.fromJson(json);
    return CompanyRelationshipDetailModel(
      id: row.id,
      fromCompanyId: row.fromCompanyId,
      fromCompanyName: row.fromCompanyName,
      toCompanyId: row.toCompanyId,
      toCompanyName: row.toCompanyName,
      relationshipType: row.relationshipType,
      relationshipTypeDisplay: row.relationshipTypeDisplay,
      ownershipPercentage: row.ownershipPercentage,
      startDate: row.startDate,
      endDate: row.endDate,
      description: row.description,
      isActive: row.isActive,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      fromCompanyShortName: _asString(json['from_company_short_name']),
      toCompanyShortName: _asString(json['to_company_short_name']),
    );
  }
}

// ── Hierarchy ───────────────────────────────────────────────────────────────

/// One company in a [CompanyHierarchy]: a parent, a subsidiary or a sister. The
/// stake is set on parents and subsidiaries only.
class CompanyHierarchyLink {
  final int id;
  final String name;
  final double? ownershipPercentage;

  const CompanyHierarchyLink({
    required this.id,
    required this.name,
    this.ownershipPercentage,
  });

  /// More than half: the web calls this a majority stake.
  bool get isMajority => (ownershipPercentage ?? 0) > 50;

  factory CompanyHierarchyLink.fromJson(Map<String, dynamic> json) {
    return CompanyHierarchyLink(
      id: _asInt(json['id']),
      name: _asString(json['name']),
      ownershipPercentage: _asPercent(json['ownership_percentage']),
    );
  }
}

/// `hierarchy/{company_id}/`: where one company sits — who holds it, what it
/// holds and which companies stand beside it.
class CompanyHierarchy {
  final int companyId;
  final String companyName;
  final String companyShortName;
  final List<CompanyHierarchyLink> parents;
  final List<CompanyHierarchyLink> subsidiaries;
  final List<CompanyHierarchyLink> sisters;

  const CompanyHierarchy({
    required this.companyId,
    required this.companyName,
    this.companyShortName = '',
    this.parents = const [],
    this.subsidiaries = const [],
    this.sisters = const [],
  });

  /// Nothing is recorded around this company.
  bool get isEmpty =>
      parents.isEmpty && subsidiaries.isEmpty && sisters.isEmpty;

  factory CompanyHierarchy.fromJson(Map<String, dynamic> json) {
    List<CompanyHierarchyLink> links(dynamic raw) => raw is List
        ? List.unmodifiable(
            raw
                .whereType<Map<String, dynamic>>()
                .map(CompanyHierarchyLink.fromJson)
                .where((c) => c.id != 0),
          )
        : const [];

    final company = json['company'];
    final companyJson = company is Map<String, dynamic>
        ? company
        : const <String, dynamic>{};
    return CompanyHierarchy(
      companyId: _asInt(companyJson['id']),
      companyName: _asString(companyJson['name']),
      companyShortName: _asString(companyJson['short_name']),
      parents: links(json['parent_companies']),
      subsidiaries: links(json['subsidiaries']),
      sisters: links(json['sister_concerns']),
    );
  }
}

// ── Form payload ────────────────────────────────────────────────────────────

/// What the create / edit form hands back. Every field is sent, so an emptied
/// optional one (stake, a date, the notes) clears the stored value — as the web
/// does.
///
/// An edit never moves a relationship to other companies (the web's edit form
/// does not offer it), so [toJson] leaves them out when [includeCompanies] is
/// false; a create sends them.
class CompanyRelationshipFormData {
  final int fromCompanyId;
  final int toCompanyId;
  final String relationshipType;
  final double? ownershipPercentage;
  final DateTime? startDate;
  final DateTime? endDate;
  final String description;

  const CompanyRelationshipFormData({
    required this.fromCompanyId,
    required this.toCompanyId,
    required this.relationshipType,
    this.ownershipPercentage,
    this.startDate,
    this.endDate,
    this.description = '',
  });

  static String? _date(DateTime? date) =>
      date == null ? null : DateFormat('yyyy-MM-dd').format(date);

  Map<String, dynamic> toJson({bool includeCompanies = true}) => {
    if (includeCompanies) 'from_company': fromCompanyId,
    if (includeCompanies) 'to_company': toCompanyId,
    'relationship_type': relationshipType,
    'ownership_percentage': ownershipPercentage,
    'start_date': _date(startDate),
    'end_date': _date(endDate),
    'description': description,
  };
}

// ── Audit history module data ───────────────────────────────────────────────

/// What `{pk}/history/` says about the record itself: the model name and id.
class CompanyRelationshipHistoryByIdData {
  final String? modelName;
  final String? recordId;

  const CompanyRelationshipHistoryByIdData({this.modelName, this.recordId});

  factory CompanyRelationshipHistoryByIdData.fromJson(
    Map<String, dynamic> json,
  ) {
    return CompanyRelationshipHistoryByIdData(
      modelName: json['model_name']?.toString(),
      recordId: json['record_id']?.toString(),
    );
  }
}
