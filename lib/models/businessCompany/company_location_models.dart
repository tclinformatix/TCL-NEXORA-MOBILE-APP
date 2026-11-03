import 'package:intl/intl.dart';

int _asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

String _asString(dynamic v) => v?.toString() ?? '';

DateTime? _asDateTime(dynamic v) => DateTime.tryParse(v?.toString() ?? '');

/// `opening_date` is a calendar date ("2018-04-02"), not a moment: it is read
/// as local midnight so no timezone can move it to the neighbouring day.
DateTime? _asDate(dynamic v) {
  final text = v?.toString() ?? '';
  if (text.length < 10) return null;
  final parsed = DateTime.tryParse(text.substring(0, 10));
  return parsed == null
      ? null
      : DateTime(parsed.year, parsed.month, parsed.day);
}

// ── Utils ───────────────────────────────────────────────────────────────────

/// One entry of the fixed location-type list: the stored `value` ("HQ") and
/// its display `label` ("Headquarters").
class CompanyLocationChoice {
  final String value;
  final String label;

  const CompanyLocationChoice(this.value, this.label);
}

/// A company the user may scope the list to (`companies` in the static utils).
class CompanyLocationCompany {
  final int id;
  final String name;
  final String shortName;

  const CompanyLocationCompany({
    required this.id,
    required this.name,
    this.shortName = '',
  });

  factory CompanyLocationCompany.fromJson(Map<String, dynamic> json) {
    return CompanyLocationCompany(
      id: _asInt(json['id']),
      name: _asString(json['name']),
      shortName: _asString(json['short_name']),
    );
  }
}

/// `?static=true`: the companies the user can see and the location types. The
/// types arrive as a choices map (`{HQ: "Headquarters"}`); a `[{value, label}]`
/// list is read too.
class CompanyLocationUtilsResponse {
  final List<CompanyLocationCompany> companies;
  final List<CompanyLocationChoice> locationTypes;

  const CompanyLocationUtilsResponse({
    this.companies = const [],
    this.locationTypes = const [],
  });

  factory CompanyLocationUtilsResponse.fromJson(Map<String, dynamic> json) {
    final companiesRaw = json['companies'];
    return CompanyLocationUtilsResponse(
      companies: companiesRaw is List
          ? List.unmodifiable(
              companiesRaw
                  .whereType<Map<String, dynamic>>()
                  .map(CompanyLocationCompany.fromJson)
                  .where((c) => c.id != 0),
            )
          : const [],
      locationTypes: _parseChoices(json['location_type']),
    );
  }
}

List<CompanyLocationChoice> _parseChoices(dynamic raw) {
  final choices = <CompanyLocationChoice>[];
  if (raw is Map) {
    raw.forEach((key, label) {
      final value = key.toString();
      choices.add(CompanyLocationChoice(value, label?.toString() ?? value));
    });
  } else if (raw is List) {
    for (final item in raw) {
      if (item is Map) {
        final value = item['value']?.toString() ?? '';
        if (value.isEmpty) continue;
        choices.add(
          CompanyLocationChoice(value, item['label']?.toString() ?? value),
        );
      }
    }
  }
  return List.unmodifiable(choices);
}

// ── Company location (list row) ─────────────────────────────────────────────

/// A location as `fetch-all/` sends it.
class CompanyLocationListItem {
  final int id;
  final String name;
  final String shortName;
  final String locationCode;
  final int companyId;
  final String companyName;
  final String locationType;
  final String locationTypeDisplay;
  final String city;

  /// ISO 3166-1 alpha-2 code ("BD"), or empty. Resolve it for display with
  /// `GeoData.countryName`.
  final String country;
  final String phone;
  final String email;
  final bool isActive;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const CompanyLocationListItem({
    required this.id,
    required this.name,
    required this.shortName,
    required this.locationCode,
    required this.companyId,
    required this.companyName,
    required this.locationType,
    required this.locationTypeDisplay,
    required this.city,
    required this.country,
    required this.phone,
    required this.email,
    required this.isActive,
    this.createdAt,
    this.updatedAt,
  });

  /// The location type as people read it; the stored code when the server sent
  /// no display text.
  String get typeLabel =>
      locationTypeDisplay.isNotEmpty ? locationTypeDisplay : locationType;

  String get statusLabel => isActive ? 'Active' : 'Inactive';

  factory CompanyLocationListItem.fromJson(Map<String, dynamic> json) {
    return CompanyLocationListItem(
      id: _asInt(json['id']),
      name: _asString(json['name']),
      shortName: _asString(json['short_name']),
      locationCode: _asString(json['location_code']),
      companyId: _asInt(json['company']),
      companyName: _asString(json['company_name']),
      locationType: _asString(json['location_type']),
      locationTypeDisplay: _asString(json['location_type_display']),
      city: _asString(json['city']),
      country: _asString(json['country']),
      phone: _asString(json['phone']),
      email: _asString(json['email']),
      isActive: json['is_active'] != false,
      createdAt: _asDateTime(json['created_at']),
      updatedAt: _asDateTime(json['updated_at']),
    );
  }
}

class CompanyLocationListResponseModel {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final List<CompanyLocationListItem> results;

  const CompanyLocationListResponseModel({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.results,
  });

  factory CompanyLocationListResponseModel.fromJson(Map<String, dynamic> json) {
    final resultsRaw = json['results'] as List<dynamic>? ?? const [];
    return CompanyLocationListResponseModel(
      count: _asInt(json['count']),
      totalPages: _asInt(json['total_pages'], 1),
      currentPage: _asInt(json['current_page'], 1),
      pageSize: _asInt(json['page_size'], 20),
      results: resultsRaw
          .whereType<Map<String, dynamic>>()
          .map(CompanyLocationListItem.fromJson)
          .toList(growable: false),
    );
  }
}

// ── Company location (details) ──────────────────────────────────────────────

/// A location as `{pk}/details/` sends it: the list row plus the whole address.
class CompanyLocationDetailModel {
  final int id;
  final String name;
  final String shortName;
  final String locationCode;
  final String locationIdPrefix;
  final int companyId;
  final String companyName;
  final String locationType;
  final String locationTypeDisplay;
  final String addressLine1;
  final String addressLine2;
  final String city;
  final String stateProvince;
  final String postalCode;

  /// ISO 3166-1 alpha-2 code ("BD"), or empty.
  final String country;

  /// The server's one-line address (it names the country in English).
  final String fullAddress;
  final String phone;
  final String email;
  final DateTime? openingDate;
  final bool isActive;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const CompanyLocationDetailModel({
    required this.id,
    required this.name,
    this.shortName = '',
    this.locationCode = '',
    this.locationIdPrefix = '',
    required this.companyId,
    this.companyName = '',
    required this.locationType,
    this.locationTypeDisplay = '',
    this.addressLine1 = '',
    this.addressLine2 = '',
    this.city = '',
    this.stateProvince = '',
    this.postalCode = '',
    this.country = '',
    this.fullAddress = '',
    this.phone = '',
    this.email = '',
    this.openingDate,
    this.isActive = true,
    this.createdAt,
    this.updatedAt,
  });

  String get typeLabel =>
      locationTypeDisplay.isNotEmpty ? locationTypeDisplay : locationType;

  String get statusLabel => isActive ? 'Active' : 'Inactive';

  factory CompanyLocationDetailModel.fromJson(Map<String, dynamic> json) {
    return CompanyLocationDetailModel(
      id: _asInt(json['id']),
      name: _asString(json['name']),
      shortName: _asString(json['short_name']),
      locationCode: _asString(json['location_code']),
      locationIdPrefix: _asString(json['location_id_prefix']),
      companyId: _asInt(json['company']),
      companyName: _asString(json['company_name']),
      locationType: _asString(json['location_type']),
      locationTypeDisplay: _asString(json['location_type_display']),
      addressLine1: _asString(json['address_line1']),
      addressLine2: _asString(json['address_line2']),
      city: _asString(json['city']),
      stateProvince: _asString(json['state_province']),
      postalCode: _asString(json['postal_code']),
      country: _asString(json['country']),
      fullAddress: _asString(json['full_address']),
      phone: _asString(json['phone']),
      email: _asString(json['email']),
      openingDate: _asDate(json['opening_date']),
      isActive: json['is_active'] != false,
      createdAt: _asDateTime(json['created_at']),
      updatedAt: _asDateTime(json['updated_at']),
    );
  }
}

// ── Form payload ────────────────────────────────────────────────────────────

/// What the create / edit form hands back. Every field is sent on create and on
/// update (an empty optional one clears the stored value), as the web does.
class CompanyLocationFormData {
  final int companyId;
  final String name;
  final String shortName;
  final String locationType;

  /// A positive integer, kept as the text the API stores (`CharField`).
  final String locationIdPrefix;
  final DateTime? openingDate;
  final bool isActive;
  final String country;
  final String city;
  final String addressLine1;
  final String addressLine2;
  final String stateProvince;
  final String postalCode;
  final String phone;
  final String email;

  const CompanyLocationFormData({
    required this.companyId,
    required this.name,
    this.shortName = '',
    required this.locationType,
    required this.locationIdPrefix,
    this.openingDate,
    this.isActive = true,
    required this.country,
    required this.city,
    required this.addressLine1,
    this.addressLine2 = '',
    this.stateProvince = '',
    this.postalCode = '',
    this.phone = '',
    this.email = '',
  });

  Map<String, dynamic> toJson() => {
    'company': companyId,
    'name': name,
    'short_name': shortName,
    'location_type': locationType,
    'location_id_prefix': locationIdPrefix,
    'opening_date': openingDate == null
        ? null
        : DateFormat('yyyy-MM-dd').format(openingDate!),
    'is_active': isActive,
    'country': country,
    'city': city,
    'address_line1': addressLine1,
    'address_line2': addressLine2,
    'state_province': stateProvince,
    'postal_code': postalCode,
    'phone': phone,
    'email': email,
  };
}

// ── Audit history module data ───────────────────────────────────────────────

/// What `{pk}/history/` says about the record itself: the model name and id.
class CompanyLocationHistoryByIdData {
  final String? modelName;
  final String? recordId;

  const CompanyLocationHistoryByIdData({this.modelName, this.recordId});

  factory CompanyLocationHistoryByIdData.fromJson(Map<String, dynamic> json) {
    return CompanyLocationHistoryByIdData(
      modelName: json['model_name']?.toString(),
      recordId: json['record_id']?.toString(),
    );
  }
}
