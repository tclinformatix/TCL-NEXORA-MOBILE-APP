import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/inventoryManagement/item_sub_category_models.dart';

import '../helpers/item_sub_category_fixtures.dart';

void main() {
  group('ItemSubCategory', () {
    test('reads a list row', () {
      final sub = ItemSubCategory.fromJson(subCategoryRowJson());

      expect(sub.id, subCategoryId);
      expect(sub.code, 'IC-001-IS-001');
      expect(sub.name, 'Notebooks');
      expect(sub.categoryId, categoryId);
      expect(sub.categoryName, 'Electronics');
      expect(sub.categoryCode, 'IC-001');
      expect(sub.companyName, 'Tanvir Ltd');
      // The list names no company id.
      expect(sub.companyId, isEmpty);
      expect(sub.itemCount, 3);
    });

    test('reads the details, which count the items by another name', () {
      final sub = ItemSubCategory.fromJson(subCategoryRecordJson());

      expect(sub.companyId, ownCompanyId);
      expect(sub.itemCount, 3);
    });
  });
}
