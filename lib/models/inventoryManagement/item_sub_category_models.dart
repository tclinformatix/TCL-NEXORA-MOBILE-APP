import '../common/erp_json.dart';

/// A sub-category of items, as a list row and as its own page read it.
class ItemSubCategory {
  final String id;
  final String code;
  final String name;

  final String categoryId;
  final String categoryName;
  final String categoryCode;

  /// Sent by the details only.
  final String companyId;
  final String companyName;

  final int itemCount;

  const ItemSubCategory({
    required this.id,
    this.code = '',
    this.name = '',
    this.categoryId = '',
    this.categoryName = '',
    this.categoryCode = '',
    this.companyId = '',
    this.companyName = '',
    this.itemCount = 0,
  });

  factory ItemSubCategory.fromJson(Map<String, dynamic> json) =>
      ItemSubCategory(
        id: erpText(json['id']),
        code: erpText(json['code']),
        name: erpText(json['name']),
        categoryId: erpText(json['category']),
        categoryName: erpText(json['category_name']),
        categoryCode: erpText(json['category_code']),
        companyId: erpText(json['company']),
        companyName: erpText(json['company_name']),
        // The lists call it one thing and the details another.
        itemCount: erpInt(json['item_count'] ?? json['items_count']) ?? 0,
      );
}
