/// Pieces shared by the Salary Allowance Type and Salary Deduction Type
/// features: their utils response is the same shape, and so are the company
/// they belong to, the choice lists, and what `{pk}/history/` says.
library;

int _asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

// ── Company ─────────────────────────────────────────────────────────────────

/// A company as it appears in the utils `companies` list and, with the same
/// keys, in a record's embedded `company_details`.
class SalaryTypeCompanyModel {
  final int id;
  final String name;
  final String? shortName;

  const SalaryTypeCompanyModel({
    required this.id,
    required this.name,
    this.shortName,
  });

  factory SalaryTypeCompanyModel.fromJson(Map<String, dynamic> json) {
    return SalaryTypeCompanyModel(
      id: _asInt(json['id']),
      name: json['name'] as String? ?? '',
      shortName: json['short_name']?.toString(),
    );
  }

  /// `"Tanvir Constructions (TCL)"`, or just the name without a short name.
  String get label {
    final short = shortName;
    if (short == null || short.isEmpty) return name;
    return '$name ($short)';
  }
}

// ── Choices ─────────────────────────────────────────────────────────────────

/// One entry of a choice list: a calculation type or a deduction category.
class SalaryTypeChoice {
  final String value;
  final String label;

  const SalaryTypeChoice(this.value, this.label);
}

/// One entry of a yes/no filter (`is_active`, `is_taxable`, `is_mandatory`).
class SalaryTypeFlagOption {
  final bool value;
  final String label;

  const SalaryTypeFlagOption(this.value, this.label);
}

/// The utils endpoint sends a choice list as a `{VALUE: "Label"}` map (Django's
/// `dict(choices)`); a list of `{value, label}` maps is accepted too.
List<SalaryTypeChoice> parseSalaryTypeChoices(dynamic raw) {
  if (raw is Map) {
    return [
      for (final entry in raw.entries)
        SalaryTypeChoice(entry.key.toString(), entry.value?.toString() ?? ''),
    ];
  }
  if (raw is List) {
    return [
      for (final item in raw.whereType<Map>())
        SalaryTypeChoice(
          (item['value'] ?? item['id'] ?? '').toString(),
          (item['label'] ?? item['name'] ?? '').toString(),
        ),
    ];
  }
  return const [];
}

/// The label for [value] in [choices], or [value] itself when unknown.
String salaryTypeChoiceLabel(List<SalaryTypeChoice> choices, String value) {
  for (final choice in choices) {
    if (choice.value == value) return choice.label;
  }
  return value;
}

// ── Utils ───────────────────────────────────────────────────────────────────

/// Response of `GET .../utils/?static=true`. [categories] is only sent by the
/// deduction types.
class SalaryTypeUtilsResponse {
  final List<SalaryTypeCompanyModel> companies;
  final List<SalaryTypeChoice> calculationTypes;
  final List<SalaryTypeChoice> categories;

  const SalaryTypeUtilsResponse({
    required this.companies,
    this.calculationTypes = const [],
    this.categories = const [],
  });

  factory SalaryTypeUtilsResponse.fromJson(Map<String, dynamic> json) {
    final companiesRaw = json['companies'] as List<dynamic>? ?? const [];
    return SalaryTypeUtilsResponse(
      companies: companiesRaw
          .whereType<Map<String, dynamic>>()
          .map(SalaryTypeCompanyModel.fromJson)
          .toList(growable: false),
      calculationTypes: parseSalaryTypeChoices(json['calculation_types']),
      categories: parseSalaryTypeChoices(json['categories']),
    );
  }
}

// ── Audit history module data ───────────────────────────────────────────────

/// What `{pk}/history/` says about the record itself: just the model name and
/// id (the record's name is not part of it, the caller already has that).
class SalaryTypeHistoryByIdData {
  final String? modelName;
  final String? recordId;

  const SalaryTypeHistoryByIdData({this.modelName, this.recordId});

  factory SalaryTypeHistoryByIdData.fromJson(Map<String, dynamic> json) {
    return SalaryTypeHistoryByIdData(
      modelName: json['model_name']?.toString(),
      recordId: json['record_id']?.toString(),
    );
  }
}
