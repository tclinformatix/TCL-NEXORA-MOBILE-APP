import '../common/erp_json.dart';
import '../common/erp_utils_models.dart';

/// A terms and conditions template as the list shows it.
class TermsRow {
  final String id;
  final String title;
  final String companyName;
  final bool isActive;
  final String? createdAt;

  const TermsRow({
    required this.id,
    this.title = '',
    this.companyName = '',
    this.isActive = true,
    this.createdAt,
  });

  factory TermsRow.fromJson(Map<String, dynamic> json) => TermsRow(
    id: erpText(json['id']),
    title: erpText(json['title']),
    companyName: erpText(json['company_name']),
    isActive: json['is_active'] != false,
    createdAt: erpOptionalText(json['created_at']),
  );
}

/// One template: the text a purchase order takes a copy of, and the suppliers
/// it is meant for (none: every supplier).
class TermsRecord {
  final String id;
  final String title;
  final String companyId;
  final String companyName;

  /// HTML, written with the rich text editor.
  final String termsText;
  final bool isActive;
  final List<ErpOption> suppliers;
  final String createdByName;
  final String? createdAt;
  final String updatedByName;
  final String? updatedAt;

  const TermsRecord({
    required this.id,
    this.title = '',
    this.companyId = '',
    this.companyName = '',
    this.termsText = '',
    this.isActive = true,
    this.suppliers = const [],
    this.createdByName = '',
    this.createdAt,
    this.updatedByName = '',
    this.updatedAt,
  });

  factory TermsRecord.fromJson(Map<String, dynamic> json) => TermsRecord(
    id: erpText(json['id']),
    title: erpText(json['title']),
    companyId: erpText(json['company_id']),
    companyName: erpText(json['company_name']),
    termsText: erpText(json['terms_and_conditions']),
    isActive: json['is_active'] != false,
    suppliers: [
      for (final supplier in erpRowsOf(json['for_supplier']))
        ErpOption(
          id: erpText(supplier['id']),
          label: erpText(supplier['supplier_name']),
        ),
    ],
    createdByName: erpText(json['created_by_name']),
    createdAt: erpOptionalText(json['created_at']),
    updatedByName: erpText(json['updated_by_name']),
    updatedAt: erpOptionalText(json['updated_at']),
  );
}

/// What the create and edit forms send.
class TermsDraft {
  final String title;

  /// HTML.
  final String termsText;
  final List<String> supplierIds;
  final bool isActive;

  const TermsDraft({
    required this.title,
    required this.termsText,
    this.supplierIds = const [],
    this.isActive = true,
  });

  /// Ids go as the numbers they look like and as text otherwise, as the web
  /// sends them.
  static Object _key(String id) => int.tryParse(id) ?? id;

  Map<String, dynamic> toBody() => {
    'title': title.trim(),
    'terms_and_conditions': termsText,
    'for_supplier': [for (final id in supplierIds) _key(id)],
    'is_active': isActive,
  };

  /// A new template is the company's.
  Map<String, dynamic> toCreateBody(String companyId) => {
    'company': _key(companyId),
    ...toBody(),
  };
}
