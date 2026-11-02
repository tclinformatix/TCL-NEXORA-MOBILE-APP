import 'package:file_picker/file_picker.dart';

import '../utils_paginated_list_model.dart';

int _asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

String _asString(dynamic v) => v?.toString() ?? '';

String? _asUrl(dynamic v) {
  final text = v?.toString().trim() ?? '';
  return text.isEmpty ? null : text;
}

DateTime? _asDateTime(dynamic v) => DateTime.tryParse(v?.toString() ?? '');

/// `founded_date` is a calendar date ("2018-04-02"), not a moment: it is read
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

/// One entry of a fixed choice list: the stored `value` ("LLC") and its
/// display `label` ("Limited Liability Company"). Used for the company type
/// and the status.
class CompanyChoice {
  final String value;
  final String label;

  const CompanyChoice(this.value, this.label);
}

/// The utils endpoint sends a choices map (`{VALUE: "Label"}`); a
/// `[{value, label}]` list is read too.
List<CompanyChoice> _parseChoices(dynamic raw) {
  final choices = <CompanyChoice>[];
  if (raw is Map) {
    raw.forEach((key, label) {
      final value = key.toString();
      choices.add(CompanyChoice(value, label?.toString() ?? value));
    });
  } else if (raw is List) {
    for (final item in raw) {
      if (item is Map) {
        final value = item['value']?.toString() ?? '';
        if (value.isEmpty) continue;
        choices.add(CompanyChoice(value, item['label']?.toString() ?? value));
      }
    }
  }
  return List.unmodifiable(choices);
}

/// A company group in the form's picker (`utils/?company_group=true`).
class CompanyGroupOption {
  final int id;
  final String name;

  const CompanyGroupOption({required this.id, required this.name});

  factory CompanyGroupOption.fromJson(Map<String, dynamic> json) {
    return CompanyGroupOption(
      id: _asInt(json['id']),
      name: _asString(json['name']),
    );
  }
}

/// An industry in the form's picker (`utils/?industry=true`) or one of a
/// company's industries.
class CompanyIndustryOption {
  final int id;
  final String name;

  const CompanyIndustryOption({required this.id, required this.name});

  factory CompanyIndustryOption.fromJson(Map<String, dynamic> json) {
    return CompanyIndustryOption(
      id: _asInt(json['id']),
      name: _asString(json['name']),
    );
  }
}

/// Response of `GET /company/utils/`. Each part is present only when its flag
/// was sent (`static`, `company_group`, `industry`), so a part the response
/// lacks is empty / `null` rather than an error.
///
/// The group and industry lists are **paged** (`{count, next, results}`, 20 a
/// page), searchable by `company_group_search` / `industry_search`.
class CompanyUtilsResponse {
  final List<CompanyChoice> companyTypes;
  final List<CompanyChoice> statuses;
  final UtilsPaginatedList<CompanyGroupOption>? companyGroups;
  final UtilsPaginatedList<CompanyIndustryOption>? industries;

  const CompanyUtilsResponse({
    this.companyTypes = const [],
    this.statuses = const [],
    this.companyGroups,
    this.industries,
  });

  factory CompanyUtilsResponse.fromJson(Map<String, dynamic> json) {
    return CompanyUtilsResponse(
      companyTypes: _parseChoices(json['company_type']),
      statuses: _parseChoices(json['status']),
      companyGroups: json.containsKey('company_group')
          ? UtilsPaginatedList<CompanyGroupOption>.fromJson(
              json['company_group'],
              CompanyGroupOption.fromJson,
            )
          : null,
      industries: json.containsKey('industry')
          ? UtilsPaginatedList<CompanyIndustryOption>.fromJson(
              json['industry'],
              CompanyIndustryOption.fromJson,
            )
          : null,
    );
  }
}

// ── Company (list row) ──────────────────────────────────────────────────────

/// A company as `fetch-all/` sends it. Only the two smaller logos come with
/// the list; the rest arrives with [CompanyDetailModel].
class CompanyModel {
  final int id;
  final String name;
  final String shortName;
  final String companyType;
  final String companyTypeDisplay;
  final int? companyGroupId;
  final String companyGroupName;
  final bool isParentCompany;
  final String email;
  final String phone;
  final String city;

  /// ISO 3166-1 alpha-2 code ("BD"), or empty. Resolve it for display with
  /// `GeoData.countryName`.
  final String country;
  final String status;
  final String statusDisplay;
  final String? logoUrl;
  final String? smallLogoUrl;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const CompanyModel({
    required this.id,
    required this.name,
    required this.shortName,
    required this.companyType,
    required this.companyTypeDisplay,
    required this.companyGroupId,
    required this.companyGroupName,
    required this.isParentCompany,
    required this.email,
    required this.phone,
    required this.city,
    required this.country,
    required this.status,
    required this.statusDisplay,
    this.logoUrl,
    this.smallLogoUrl,
    this.createdAt,
    this.updatedAt,
  });

  /// The image shown as the company's avatar: the small logo when there is one.
  String? get avatarUrl => smallLogoUrl ?? logoUrl;

  /// The company type as people read it; the stored code when the server sent
  /// no display text.
  String get typeLabel =>
      companyTypeDisplay.isNotEmpty ? companyTypeDisplay : companyType;

  String get statusLabel => statusDisplay.isNotEmpty ? statusDisplay : status;

  factory CompanyModel.fromJson(Map<String, dynamic> json) {
    final groupId = json['company_group'];
    return CompanyModel(
      id: _asInt(json['id']),
      name: _asString(json['name']),
      shortName: _asString(json['short_name']),
      companyType: _asString(json['company_type']),
      companyTypeDisplay: _asString(json['company_type_display']),
      companyGroupId: groupId == null ? null : _asInt(groupId),
      companyGroupName: _asString(json['company_group_name']),
      isParentCompany: json['is_parent_company'] == true,
      email: _asString(json['email']),
      phone: _asString(json['phone']),
      city: _asString(json['city']),
      country: _asString(json['country']),
      status: _asString(json['status']),
      statusDisplay: _asString(json['status_display']),
      logoUrl: _asUrl(json['logo_url']),
      smallLogoUrl: _asUrl(json['small_logo_url']),
      createdAt: _asDateTime(json['created_at']),
      updatedAt: _asDateTime(json['updated_at']),
    );
  }
}

class CompanyListResponseModel {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final List<CompanyModel> results;

  const CompanyListResponseModel({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.results,
  });

  factory CompanyListResponseModel.fromJson(Map<String, dynamic> json) {
    final resultsRaw = json['results'] as List<dynamic>? ?? const [];
    return CompanyListResponseModel(
      count: _asInt(json['count']),
      totalPages: _asInt(json['total_pages'], 1),
      currentPage: _asInt(json['current_page'], 1),
      pageSize: _asInt(json['page_size'], 20),
      results: resultsRaw
          .whereType<Map<String, dynamic>>()
          .map(CompanyModel.fromJson)
          .toList(growable: false),
    );
  }
}

// ── Company (details) ───────────────────────────────────────────────────────

/// Another company of the same group, as `details/` lists it.
class CompanySister {
  final int id;
  final String name;

  const CompanySister({required this.id, required this.name});

  factory CompanySister.fromJson(Map<String, dynamic> json) {
    return CompanySister(id: _asInt(json['id']), name: _asString(json['name']));
  }
}

/// The five images a company can carry. [field] is the multipart part name.
enum CompanyAsset {
  logo(
    field: 'logo',
    title: 'Main Logo',
    subtitle: 'Primary corporate logo',
    dimensions: '1080 × 1080',
  ),
  bigLogo(
    field: 'big_logo',
    title: 'Banner Logo',
    subtitle: 'High-res widescreen banner',
    dimensions: '2048 × 2048',
  ),
  smallLogo(
    field: 'small_logo',
    title: 'Small Icon',
    subtitle: 'Square thumbnail & icon',
    dimensions: '180 × 180',
  ),
  monochromeLogo(
    field: 'monochrome_logo',
    title: 'Monochrome',
    subtitle: 'Single-color mark for print',
    dimensions: '1080 × 1080',
  ),
  favicon(
    field: 'favicon',
    title: 'Favicon',
    subtitle: 'Browser tab shortcut icon',
    dimensions: '32 × 32',
    extraExtensions: ['ico'],
  );

  final String field;
  final String title;
  final String subtitle;
  final String dimensions;
  final List<String> extraExtensions;

  const CompanyAsset({
    required this.field,
    required this.title,
    required this.subtitle,
    required this.dimensions,
    this.extraExtensions = const [],
  });

  /// What the picker offers. The backend reads these with Pillow
  /// (`ImageField`), which cannot decode SVG, so the web's `image/svg+xml`
  /// would only ever come back as a 400 and is not offered here.
  List<String> get allowedExtensions => [
    'png',
    'jpg',
    'jpeg',
    'webp',
    ...extraExtensions,
  ];
}

/// A company as `{pk}/details/` (and create / update) sends it.
class CompanyDetailModel {
  final int id;
  final String name;
  final String legalName;
  final String tradingName;
  final String shortName;
  final String employeeIdPrefix;
  final String companyType;
  final String companyTypeDisplay;
  final String registrationNumber;
  final String taxId;
  final int? companyGroupId;
  final String companyGroupName;
  final bool isParentCompany;
  final bool isSisterConcern;
  final List<CompanySister> sisterCompanies;
  final String email;
  final String phone;
  final String website;
  final String addressLine1;
  final String addressLine2;
  final String city;
  final String stateProvince;
  final String postalCode;

  /// ISO 3166-1 alpha-2 code ("BD"), or empty.
  final String country;

  /// The server's one-line address (country as a name), `''` when none.
  final String fullAddress;
  final String description;
  final String missionStatement;
  final String visionStatement;
  final String tagLine;
  final DateTime? foundedDate;
  final List<CompanyIndustryOption> industries;
  final String status;
  final String statusDisplay;
  final Map<CompanyAsset, String> _assetUrls;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const CompanyDetailModel({
    required this.id,
    required this.name,
    this.legalName = '',
    this.tradingName = '',
    this.shortName = '',
    this.employeeIdPrefix = '',
    required this.companyType,
    this.companyTypeDisplay = '',
    this.registrationNumber = '',
    this.taxId = '',
    this.companyGroupId,
    this.companyGroupName = '',
    this.isParentCompany = false,
    this.isSisterConcern = false,
    this.sisterCompanies = const [],
    this.email = '',
    this.phone = '',
    this.website = '',
    this.addressLine1 = '',
    this.addressLine2 = '',
    this.city = '',
    this.stateProvince = '',
    this.postalCode = '',
    this.country = '',
    this.fullAddress = '',
    this.description = '',
    this.missionStatement = '',
    this.visionStatement = '',
    this.tagLine = '',
    this.foundedDate,
    this.industries = const [],
    required this.status,
    this.statusDisplay = '',
    Map<CompanyAsset, String> assetUrls = const {},
    this.createdAt,
    this.updatedAt,
  }) : _assetUrls = assetUrls;

  /// The stored image for [asset], or `null` when none was uploaded.
  String? assetUrl(CompanyAsset asset) => _assetUrls[asset];

  String get typeLabel =>
      companyTypeDisplay.isNotEmpty ? companyTypeDisplay : companyType;

  String get statusLabel => statusDisplay.isNotEmpty ? statusDisplay : status;

  factory CompanyDetailModel.fromJson(Map<String, dynamic> json) {
    final groupId = json['company_group'];

    // `industries` (ids) and `industries_names` come from two reads of the same
    // relation, so they line up on the details route (it prefetches once). If
    // they ever disagree in length, an id keeps a placeholder name rather than
    // a wrong one.
    final industryIds = (json['industries'] as List<dynamic>? ?? const [])
        .map((id) => _asInt(id, -1))
        .where((id) => id >= 0)
        .toList(growable: false);
    final industryNames =
        (json['industries_names'] as List<dynamic>? ?? const [])
            .map(_asString)
            .toList(growable: false);
    final namesAlign = industryNames.length == industryIds.length;
    final industries = [
      for (var i = 0; i < industryIds.length; i++)
        CompanyIndustryOption(
          id: industryIds[i],
          name: namesAlign ? industryNames[i] : 'Industry #${industryIds[i]}',
        ),
    ];

    final assetUrls = <CompanyAsset, String>{};
    for (final asset in CompanyAsset.values) {
      // `*_url` is the absolute address; the bare field is the same file and
      // only a fallback.
      final url =
          _asUrl(json['${asset.field}_url']) ?? _asUrl(json[asset.field]);
      if (url != null) assetUrls[asset] = url;
    }

    return CompanyDetailModel(
      id: _asInt(json['id']),
      name: _asString(json['name']),
      legalName: _asString(json['legal_name']),
      tradingName: _asString(json['trading_name']),
      shortName: _asString(json['short_name']),
      employeeIdPrefix: _asString(json['employee_id_prefix']),
      companyType: _asString(json['company_type']),
      companyTypeDisplay: _asString(json['company_type_display']),
      registrationNumber: _asString(json['registration_number']),
      taxId: _asString(json['tax_id']),
      companyGroupId: groupId == null ? null : _asInt(groupId),
      companyGroupName: _asString(json['company_group_name']),
      isParentCompany: json['is_parent_company'] == true,
      isSisterConcern: json['is_sister_concern'] == true,
      sisterCompanies: (json['sister_companies'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(CompanySister.fromJson)
          .toList(growable: false),
      email: _asString(json['email']),
      phone: _asString(json['phone']),
      website: _asString(json['website']),
      addressLine1: _asString(json['address_line1']),
      addressLine2: _asString(json['address_line2']),
      city: _asString(json['city']),
      stateProvince: _asString(json['state_province']),
      postalCode: _asString(json['postal_code']),
      country: _asString(json['country']),
      fullAddress: _asString(json['full_address']),
      description: _asString(json['description']),
      missionStatement: _asString(json['mission_statement']),
      visionStatement: _asString(json['vision_statement']),
      tagLine: _asString(json['tag_line']),
      foundedDate: _asDate(json['founded_date']),
      industries: List.unmodifiable(industries),
      status: _asString(json['status']),
      statusDisplay: _asString(json['status_display']),
      assetUrls: Map.unmodifiable(assetUrls),
      createdAt: _asDateTime(json['created_at']),
      updatedAt: _asDateTime(json['updated_at']),
    );
  }
}

// ── Form payload ────────────────────────────────────────────────────────────

/// What the create / edit form hands back: every field as it is edited, and any
/// image picked (an image not picked is simply absent).
class CompanyFormData {
  final String name;
  final String legalName;
  final String tradingName;
  final String shortName;
  final String employeeIdPrefix;
  final String companyType;
  final String registrationNumber;
  final String taxId;
  final int? companyGroupId;
  final bool isParentCompany;
  final String status;
  final DateTime? foundedDate;
  final List<int> industryIds;
  final String email;
  final String phone;

  /// Already normalised to an absolute URL (or empty).
  final String website;
  final String addressLine1;
  final String addressLine2;
  final String country;
  final String city;
  final String stateProvince;
  final String postalCode;
  final String tagLine;
  final String description;
  final String missionStatement;
  final String visionStatement;
  final Map<CompanyAsset, PlatformFile> files;

  const CompanyFormData({
    required this.name,
    required this.companyType,
    this.legalName = '',
    this.tradingName = '',
    this.shortName = '',
    this.employeeIdPrefix = '',
    this.registrationNumber = '',
    this.taxId = '',
    this.companyGroupId,
    this.isParentCompany = false,
    this.status = 'ACTIVE',
    this.foundedDate,
    this.industryIds = const [],
    this.email = '',
    this.phone = '',
    this.website = '',
    this.addressLine1 = '',
    this.addressLine2 = '',
    this.country = '',
    this.city = '',
    this.stateProvince = '',
    this.postalCode = '',
    this.tagLine = '',
    this.description = '',
    this.missionStatement = '',
    this.visionStatement = '',
    this.files = const {},
  });

  static String _date(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  /// The multipart text fields, in the order they are sent.
  ///
  /// A **create** sends only what has a value. An **update** is a partial
  /// PATCH, so it sends every text field, empty ones included: that is how an
  /// optional field is cleared (the web's `clearEmpty`); an empty
  /// `company_group`, `founded_date` or `country` is read as `null`.
  /// `is_parent_company` is sent either way, and each industry is its own
  /// `industries` entry.
  ///
  /// **Industries cannot be emptied by an update**: DRF reads a multipart PATCH
  /// without an `industries` key as "unchanged", and an empty value is a 400.
  /// The form refuses that case instead of sending a request that does nothing.
  List<MapEntry<String, String>> toFields({required bool forUpdate}) {
    final text = <String, String>{
      'name': name.trim(),
      'legal_name': legalName.trim(),
      'trading_name': tradingName.trim(),
      'short_name': shortName.trim(),
      'employee_id_prefix': employeeIdPrefix.trim(),
      'company_type': companyType.trim(),
      'registration_number': registrationNumber.trim(),
      'tax_id': taxId.trim(),
      'company_group': companyGroupId?.toString() ?? '',
      'status': status.trim(),
      'founded_date': foundedDate == null ? '' : _date(foundedDate!),
      'email': email.trim(),
      'phone': phone.trim(),
      'website': website.trim(),
      'address_line1': addressLine1.trim(),
      'address_line2': addressLine2.trim(),
      'country': country.trim(),
      'city': city.trim(),
      'state_province': stateProvince.trim(),
      'postal_code': postalCode.trim(),
      'tag_line': tagLine.trim(),
      'description': description.trim(),
      'mission_statement': missionStatement.trim(),
      'vision_statement': visionStatement.trim(),
    };
    return [
      for (final entry in text.entries)
        if (forUpdate || entry.value.isNotEmpty) entry,
      MapEntry('is_parent_company', isParentCompany.toString()),
      for (final id in industryIds) MapEntry('industries', id.toString()),
    ];
  }
}

// ── Audit history module data ───────────────────────────────────────────────

/// What `{pk}/history/` says about the record itself: the model name and id.
class CompanyHistoryByIdData {
  final String? modelName;
  final String? recordId;

  const CompanyHistoryByIdData({this.modelName, this.recordId});

  factory CompanyHistoryByIdData.fromJson(Map<String, dynamic> json) {
    return CompanyHistoryByIdData(
      modelName: json['model_name']?.toString(),
      recordId: json['record_id']?.toString(),
    );
  }
}
