/// Parsing helpers and small shapes shared by the three Tax Management
/// features (Tax Summary, Tax Brackets, Manual Tax).
library;

int taxAsInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

/// Money arrives as a string (`"40000.00"` — DRF writes a `Decimal` that way,
/// including the ones inside the tax summary's hand-built dictionaries), but a
/// plain number is accepted too.
double taxAsDouble(dynamic v, [double fallback = 0]) {
  if (v is num) return v.toDouble();
  return double.tryParse(v?.toString() ?? '') ?? fallback;
}

double? taxAsDoubleOrNull(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString());
}

DateTime? taxAsDate(dynamic v) {
  if (v == null) return null;
  return DateTime.tryParse(v.toString());
}

/// A company as it appears in a tax utils `companies` list.
class TaxCompanyModel {
  final int id;
  final String name;
  final String? shortName;

  const TaxCompanyModel({required this.id, required this.name, this.shortName});

  factory TaxCompanyModel.fromJson(Map<String, dynamic> json) {
    return TaxCompanyModel(
      id: taxAsInt(json['id']),
      name: json['name'] as String? ?? '',
      shortName: json['short_name']?.toString(),
    );
  }
}

/// Response of `…/utils/?static=true` on all three tax features: just the
/// companies the user may use.
class TaxCompaniesUtils {
  final List<TaxCompanyModel> companies;

  const TaxCompaniesUtils({required this.companies});

  factory TaxCompaniesUtils.fromJson(Map<String, dynamic> json) {
    final raw = json['companies'] as List<dynamic>? ?? const [];
    return TaxCompaniesUtils(
      companies: raw
          .whereType<Map<String, dynamic>>()
          .map(TaxCompanyModel.fromJson)
          .toList(growable: false),
    );
  }
}

/// One entry of a location / department / designation picker.
class TaxScopeOption {
  final int id;
  final String label;

  const TaxScopeOption({required this.id, required this.label});

  /// `{id, name, location_code}` — "CODE - name", as the web shows it.
  factory TaxScopeOption.location(Map<String, dynamic> json) {
    final name = json['name'] as String? ?? '';
    final code = json['location_code']?.toString() ?? '';
    return TaxScopeOption(
      id: taxAsInt(json['id']),
      label: code.isEmpty ? name : '$code - $name',
    );
  }

  /// `{id, name, department_code, location__name}`: a department's name is not
  /// an identifier on its own (one company can hold the same name per
  /// location), so the location rides along.
  factory TaxScopeOption.department(Map<String, dynamic> json) {
    final name = json['name'] as String? ?? '';
    final location = json['location__name']?.toString() ?? '';
    return TaxScopeOption(
      id: taxAsInt(json['id']),
      label: location.isEmpty ? name : '$name — $location',
    );
  }

  /// `{id, title, designation_code}`.
  factory TaxScopeOption.designation(Map<String, dynamic> json) {
    final title = json['title'] as String? ?? '';
    final code = json['designation_code']?.toString() ?? '';
    return TaxScopeOption(
      id: taxAsInt(json['id']),
      label: code.isEmpty ? title : '$code - $title',
    );
  }
}

/// What `{pk}/history/` says about the record itself: just the model name and
/// id (the record's own name is not part of it, the caller already has that).
class TaxHistoryByIdData {
  final String? modelName;
  final String? recordId;

  const TaxHistoryByIdData({this.modelName, this.recordId});

  factory TaxHistoryByIdData.fromJson(Map<String, dynamic> json) {
    return TaxHistoryByIdData(
      modelName: json['model_name']?.toString(),
      recordId: json['record_id']?.toString(),
    );
  }
}
