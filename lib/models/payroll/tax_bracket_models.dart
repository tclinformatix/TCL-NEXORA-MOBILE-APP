import 'tax_common_models.dart';

/// One entry of the Gender filter / field. The backend model also accepts
/// `other` and `prefer_not_to_say`; the web offers only these two, and so does
/// the app (a bracket that already holds another value keeps it, see
/// [TaxBracketModel.genderLabel]).
class TaxBracketGenderOption {
  final String value;
  final String label;

  const TaxBracketGenderOption(this.value, this.label);

  static const List<TaxBracketGenderOption> all = [
    TaxBracketGenderOption('male', 'Male'),
    TaxBracketGenderOption('female', 'Female'),
  ];
}

/// A tax bracket as `tax-brackets/fetch-all/` sends it. The details endpoint
/// answers the very same serializer, so this is also what the details sheet
/// shows and what the edit form is seeded from.
class TaxBracketModel {
  final int id;
  final int companyId;
  final String companyName;
  final String gender;
  final String bracketName;
  final double minAmount;

  /// `null` for the top bracket ("rest of income").
  final double? maxAmount;
  final double taxRate;
  final DateTime? effectiveFrom;
  final DateTime? effectiveTo;
  final bool isActive;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const TaxBracketModel({
    required this.id,
    required this.companyId,
    required this.companyName,
    required this.gender,
    required this.bracketName,
    required this.minAmount,
    this.maxAmount,
    required this.taxRate,
    this.effectiveFrom,
    this.effectiveTo,
    required this.isActive,
    this.createdAt,
    this.updatedAt,
  });

  bool get isTopBracket => maxAmount == null;

  String get genderLabel {
    for (final option in TaxBracketGenderOption.all) {
      if (option.value == gender) return option.label;
    }
    if (gender.isEmpty) return '—';
    // `prefer_not_to_say` → "Prefer Not To Say".
    return gender
        .split('_')
        .where((word) => word.isNotEmpty)
        .map((word) => '${word[0].toUpperCase()}${word.substring(1)}')
        .join(' ');
  }

  factory TaxBracketModel.fromJson(Map<String, dynamic> json) {
    return TaxBracketModel(
      id: taxAsInt(json['id']),
      companyId: taxAsInt(json['company']),
      companyName: json['company_name'] as String? ?? '',
      gender: json['gender']?.toString() ?? '',
      bracketName: json['bracket_name'] as String? ?? '',
      minAmount: taxAsDouble(json['min_amount']),
      maxAmount: taxAsDoubleOrNull(json['max_amount']),
      taxRate: taxAsDouble(json['tax_rate']),
      effectiveFrom: taxAsDate(json['effective_from']),
      effectiveTo: taxAsDate(json['effective_to']),
      isActive: json['is_active'] as bool? ?? false,
      createdAt: taxAsDate(json['created_at']),
      updatedAt: taxAsDate(json['updated_at']),
    );
  }
}

class TaxBracketListResponse {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final List<TaxBracketModel> results;

  const TaxBracketListResponse({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.results,
  });

  factory TaxBracketListResponse.fromJson(Map<String, dynamic> json) {
    final raw = json['results'] as List<dynamic>? ?? const [];
    return TaxBracketListResponse(
      count: taxAsInt(json['count']),
      totalPages: taxAsInt(json['total_pages'], 1),
      currentPage: taxAsInt(json['current_page'], 1),
      pageSize: taxAsInt(json['page_size'], 20),
      results: raw
          .whereType<Map<String, dynamic>>()
          .map(TaxBracketModel.fromJson)
          .toList(growable: false),
    );
  }
}
