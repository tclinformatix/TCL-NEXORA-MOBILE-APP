import 'package:file_picker/file_picker.dart';

int _asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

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

// ── Company group ───────────────────────────────────────────────────────────

/// A company group as `fetch-all/` sends it. Only the two smaller logos come
/// with the list; the rest arrives with [CompanyGroupDetailModel].
class CompanyGroupModel {
  final int id;
  final String name;
  final String website;

  /// ISO 3166-1 alpha-2 code ("BD"), or empty. Resolve it for display with
  /// `GeoData.countryName`.
  final String headquartersCountry;
  final String headquartersCity;
  final int companyCount;
  final String? logoUrl;
  final String? smallLogoUrl;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const CompanyGroupModel({
    required this.id,
    required this.name,
    required this.website,
    required this.headquartersCountry,
    required this.headquartersCity,
    required this.companyCount,
    this.logoUrl,
    this.smallLogoUrl,
    this.createdAt,
    this.updatedAt,
  });

  /// The image shown as the group's avatar: the small logo when there is one.
  String? get avatarUrl => smallLogoUrl ?? logoUrl;

  factory CompanyGroupModel.fromJson(Map<String, dynamic> json) {
    return CompanyGroupModel(
      id: _asInt(json['id']),
      name: json['name'] as String? ?? '',
      website: json['website'] as String? ?? '',
      headquartersCountry: json['headquarters_country']?.toString() ?? '',
      headquartersCity: json['headquarters_city'] as String? ?? '',
      companyCount: _asInt(json['company_count']),
      logoUrl: _asUrl(json['logo_url']),
      smallLogoUrl: _asUrl(json['small_logo_url']),
      createdAt: _asDateTime(json['created_at']),
      updatedAt: _asDateTime(json['updated_at']),
    );
  }
}

/// One company of a group, as `{pk}/detail/` lists it.
class CompanyGroupCompany {
  final int id;
  final String name;

  const CompanyGroupCompany({required this.id, required this.name});

  factory CompanyGroupCompany.fromJson(Map<String, dynamic> json) {
    return CompanyGroupCompany(
      id: _asInt(json['id']),
      name: json['name'] as String? ?? '',
    );
  }
}

/// A company group as `{pk}/detail/` (and create / update) sends it.
class CompanyGroupDetailModel {
  final int id;
  final String name;
  final String description;
  final String website;
  final DateTime? foundedDate;
  final String headquartersCountry;
  final String headquartersCity;
  final String? logoUrl;
  final String? bigLogoUrl;
  final String? smallLogoUrl;
  final String? faviconUrl;
  final int companyCount;
  final List<CompanyGroupCompany> companies;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const CompanyGroupDetailModel({
    required this.id,
    required this.name,
    required this.description,
    required this.website,
    required this.foundedDate,
    required this.headquartersCountry,
    required this.headquartersCity,
    required this.logoUrl,
    required this.bigLogoUrl,
    required this.smallLogoUrl,
    required this.faviconUrl,
    required this.companyCount,
    required this.companies,
    required this.createdAt,
    required this.updatedAt,
  });

  /// The stored image for [asset], or `null` when none was uploaded.
  String? assetUrl(CompanyGroupAsset asset) => switch (asset) {
    CompanyGroupAsset.logo => logoUrl,
    CompanyGroupAsset.bigLogo => bigLogoUrl,
    CompanyGroupAsset.smallLogo => smallLogoUrl,
    CompanyGroupAsset.favicon => faviconUrl,
  };

  factory CompanyGroupDetailModel.fromJson(Map<String, dynamic> json) {
    final companiesRaw = json['companies'] as List<dynamic>? ?? const [];
    return CompanyGroupDetailModel(
      id: _asInt(json['id']),
      name: json['name'] as String? ?? '',
      description: json['description'] as String? ?? '',
      website: json['website'] as String? ?? '',
      foundedDate: _asDate(json['founded_date']),
      headquartersCountry: json['headquarters_country']?.toString() ?? '',
      headquartersCity: json['headquarters_city'] as String? ?? '',
      // `*_url` is the absolute address; the bare field is the same file and
      // only a fallback.
      logoUrl: _asUrl(json['logo_url']) ?? _asUrl(json['logo']),
      bigLogoUrl: _asUrl(json['big_logo_url']) ?? _asUrl(json['big_logo']),
      smallLogoUrl:
          _asUrl(json['small_logo_url']) ?? _asUrl(json['small_logo']),
      faviconUrl: _asUrl(json['favicon_url']) ?? _asUrl(json['favicon']),
      companyCount: _asInt(json['company_count'], companiesRaw.length),
      companies: companiesRaw
          .whereType<Map<String, dynamic>>()
          .map(CompanyGroupCompany.fromJson)
          .toList(growable: false),
      createdAt: _asDateTime(json['created_at']),
      updatedAt: _asDateTime(json['updated_at']),
    );
  }
}

class CompanyGroupListResponseModel {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final List<CompanyGroupModel> results;

  const CompanyGroupListResponseModel({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.results,
  });

  factory CompanyGroupListResponseModel.fromJson(Map<String, dynamic> json) {
    final resultsRaw = json['results'] as List<dynamic>? ?? const [];
    return CompanyGroupListResponseModel(
      count: _asInt(json['count']),
      totalPages: _asInt(json['total_pages'], 1),
      currentPage: _asInt(json['current_page'], 1),
      pageSize: _asInt(json['page_size'], 20),
      results: resultsRaw
          .whereType<Map<String, dynamic>>()
          .map(CompanyGroupModel.fromJson)
          .toList(growable: false),
    );
  }
}

// ── Brand assets ────────────────────────────────────────────────────────────

/// The four images a group can carry. [field] is the multipart part name.
enum CompanyGroupAsset {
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

  const CompanyGroupAsset({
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

// ── Form payload ────────────────────────────────────────────────────────────

/// What the create / edit form hands back: the scalar fields as they are
/// edited, and any image picked (an image not picked is simply absent).
class CompanyGroupFormData {
  final String name;
  final String description;

  /// Already normalised to an absolute URL (or empty).
  final String website;
  final DateTime? foundedDate;
  final String headquartersCountry;
  final String headquartersCity;
  final Map<CompanyGroupAsset, PlatformFile> files;

  const CompanyGroupFormData({
    required this.name,
    this.description = '',
    this.website = '',
    this.foundedDate,
    this.headquartersCountry = '',
    this.headquartersCity = '',
    this.files = const {},
  });

  static String _date(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  /// The multipart text fields.
  ///
  /// A **create** sends only what has a value. An **update** is a partial
  /// PATCH, so it sends every field, empty ones included: that is how an
  /// optional field is cleared (the web's `clearEmpty`). The backend turns an
  /// empty `founded_date` / `headquarters_country` into `null`.
  Map<String, String> toFields({required bool forUpdate}) {
    final all = <String, String>{
      'name': name.trim(),
      'description': description.trim(),
      'website': website.trim(),
      'founded_date': foundedDate == null ? '' : _date(foundedDate!),
      'headquarters_country': headquartersCountry.trim(),
      'headquarters_city': headquartersCity.trim(),
    };
    if (forUpdate) return all;
    return {
      for (final entry in all.entries)
        if (entry.value.isNotEmpty) entry.key: entry.value,
    };
  }
}

// ── Audit history module data ───────────────────────────────────────────────

/// What `{pk}/history/` says about the record itself: the model name and id.
class CompanyGroupHistoryByIdData {
  final String? modelName;
  final String? recordId;

  const CompanyGroupHistoryByIdData({this.modelName, this.recordId});

  factory CompanyGroupHistoryByIdData.fromJson(Map<String, dynamic> json) {
    return CompanyGroupHistoryByIdData(
      modelName: json['model_name']?.toString(),
      recordId: json['record_id']?.toString(),
    );
  }
}
