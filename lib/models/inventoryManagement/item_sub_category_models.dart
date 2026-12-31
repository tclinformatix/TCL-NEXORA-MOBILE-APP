import '../common/erp_json.dart';

/// A sub-category of items, as a list row reads it.
class ItemSubCategory {
  final String id;
  final String code;
  final String name;
  final int itemCount;

  const ItemSubCategory({
    required this.id,
    this.code = '',
    this.name = '',
    this.itemCount = 0,
  });

  factory ItemSubCategory.fromJson(Map<String, dynamic> json) =>
      ItemSubCategory(
        id: erpText(json['id']),
        code: erpText(json['code']),
        name: erpText(json['name']),
        itemCount: erpInt(json['item_count']) ?? 0,
      );
}
