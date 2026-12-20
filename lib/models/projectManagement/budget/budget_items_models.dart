import 'package:nexora/utils/json_read.dart';

class BudgetLineHistoryByIdData {
  final String uuid;
  final String budgetHeaderTitle;
  final int budgetHeaderVersion;
  final String boqItem;
  final String unit;
  final double plannedQuantity;
  final double plannedRate;
  final double plannedCost;
  final double consumption;

  BudgetLineHistoryByIdData({
    required this.uuid,
    required this.budgetHeaderTitle,
    required this.budgetHeaderVersion,
    required this.boqItem,
    required this.unit,
    required this.plannedQuantity,
    required this.plannedRate,
    required this.plannedCost,
    required this.consumption,
  });

  factory BudgetLineHistoryByIdData.fromJson(Map<String, dynamic> json) =>
      BudgetLineHistoryByIdData(
        uuid: json['id'] ?? '',
        budgetHeaderTitle: json['boq_budgeting_header'] ?? '',
        budgetHeaderVersion: json['version_id'] ?? 1,
        boqItem: json['boq_item'] ?? '',
        unit: json['unit'] ?? '',
        plannedQuantity: jsonDouble(json['planned_quantity']),
        plannedRate: jsonDouble(json['planned_rate']),
        plannedCost: jsonDouble(json['planned_cost']),
        consumption: jsonDouble(json['consumption']),
      );
}

class BudgetLineFetchResponse {
  final int count;
  final int totalPages;
  final int currentPage;
  final String? next;
  final String? previous;
  final List<BudgetLineItemType> itemTypes;
  final BudgetLineGrandTotal grandTotal;
  final BudgetLinePageTotal pageTotal;

  BudgetLineFetchResponse({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.next,
    required this.previous,
    required this.itemTypes,
    required this.grandTotal,
    required this.pageTotal,
  });

  factory BudgetLineFetchResponse.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> results = jsonMap(json['results']);

    return BudgetLineFetchResponse(
      count: json['count'] ?? 0,
      totalPages: json['total_pages'] ?? 0,
      currentPage: json['current_page'] ?? 0,
      next: json['next'],
      previous: json['previous'],
      itemTypes: (results['item_types'] as List? ?? [])
          .map((e) => BudgetLineItemType.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      grandTotal: BudgetLineGrandTotal.fromJson(
        jsonMap(results['grand_total']),
      ),
      pageTotal: BudgetLinePageTotal.fromJson(jsonMap(results['page_total'])),
    );
  }

  /// Every line of this answer, out of its groups.
  List<BudgetLineListDetail> get lines => [
    for (final type in itemTypes)
      for (final category in type.categories) ...category.budgetLines,
  ];

  /// The server groups each page on its own. This groups [lines], which can
  /// come from several pages, the same way: by item type, then by category.
  static List<BudgetLineItemType> group(List<BudgetLineListDetail> lines) {
    final types = <String, Map<String, List<BudgetLineListDetail>>>{};
    for (final line in lines) {
      types
          .putIfAbsent(
            line.boqItemType.isEmpty ? 'unknown' : line.boqItemType,
            () => {},
          )
          .putIfAbsent(line.boqItemCategory.name, () => [])
          .add(line);
    }
    return [
      for (final MapEntry(key: type, value: categories) in types.entries)
        BudgetLineItemType(
          name: type,
          categories: [
            for (final MapEntry(key: name, value: lines) in categories.entries)
              BudgetLineItemTypeCategory(
                name: name,
                budgetLines: lines,
                totalCost: cost(lines),
                totalQuantity: quantity(lines),
              ),
          ],
          totalCost: cost(categories.values.expand((lines) => lines)),
          totalQuantity: quantity(categories.values.expand((lines) => lines)),
        ),
    ];
  }

  static double cost(Iterable<BudgetLineListDetail> lines) =>
      lines.fold(0, (sum, line) => sum + line.plannedCost);

  static double quantity(Iterable<BudgetLineListDetail> lines) =>
      lines.fold(0, (sum, line) => sum + line.plannedQuantity);
}

class BudgetLineGrandTotal {
  final double totalCost;
  final double totalQuantity;

  BudgetLineGrandTotal({required this.totalCost, required this.totalQuantity});

  factory BudgetLineGrandTotal.fromJson(Map<String, dynamic> json) =>
      BudgetLineGrandTotal(
        totalCost: jsonDouble(json['total_cost']),
        totalQuantity: jsonDouble(json['total_quantity']),
      );
}

class BudgetLinePageTotal {
  final double totalCost;
  final double totalQuantity;

  BudgetLinePageTotal({required this.totalCost, required this.totalQuantity});

  factory BudgetLinePageTotal.fromJson(Map<String, dynamic> json) =>
      BudgetLinePageTotal(
        totalCost: jsonDouble(json['total_cost']),
        totalQuantity: jsonDouble(json['total_quantity']),
      );
}

class BudgetLineItemType {
  final String name;
  final List<BudgetLineItemTypeCategory> categories;
  final double totalCost;
  final double totalQuantity;

  BudgetLineItemType({
    required this.name,
    required this.categories,
    required this.totalCost,
    required this.totalQuantity,
  });

  factory BudgetLineItemType.fromJson(Map<String, dynamic> json) {
    final itemTypeName = json.keys.isEmpty ? '' : json.keys.first;
    final categoriesList = json[itemTypeName];

    return BudgetLineItemType(
      name: itemTypeName,
      categories: (categoriesList as List? ?? [])
          .map(
            (e) =>
                BudgetLineItemTypeCategory.fromJson(e as Map<String, dynamic>),
          )
          .toList(growable: false),
      totalCost: jsonDouble(json['total_cost']),
      totalQuantity: jsonDouble(json['total_quantity']),
    );
  }
}

class BudgetLineItemTypeCategory {
  final String name;
  final List<BudgetLineListDetail> budgetLines;
  final double totalCost;
  final double totalQuantity;

  BudgetLineItemTypeCategory({
    required this.name,
    required this.budgetLines,
    required this.totalCost,
    required this.totalQuantity,
  });

  factory BudgetLineItemTypeCategory.fromJson(Map<String, dynamic> json) {
    final categoryName = json.keys.isEmpty ? '' : json.keys.first;
    final categoryData = jsonMap(json[categoryName]);

    return BudgetLineItemTypeCategory(
      name: categoryName,
      budgetLines: (categoryData['data'] as List? ?? [])
          .map((e) => BudgetLineListDetail.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      totalCost: jsonDouble(categoryData['total_cost']),
      totalQuantity: jsonDouble(categoryData['total_quantity']),
    );
  }
}

class BudgetLineListDetail {
  final String uuid;
  final String budgetHeaderTitle;
  final String budgetHeaderVersion;
  final BudgetLineBoqItem boqItem;
  final BudgetBoqItemCategory boqItemCategory;
  final BudgetBoqItemSubCategory boqItemSubCategory;
  final String boqItemType;
  final double plannedQuantity;
  final double plannedRate;
  final double plannedCost;
  final double consumption;

  BudgetLineListDetail({
    required this.uuid,
    required this.budgetHeaderTitle,
    required this.budgetHeaderVersion,
    required this.boqItem,
    required this.boqItemCategory,
    required this.boqItemSubCategory,
    required this.boqItemType,
    required this.plannedQuantity,
    required this.plannedRate,
    required this.plannedCost,
    required this.consumption,
  });

  factory BudgetLineListDetail.fromJson(Map<String, dynamic> json) =>
      BudgetLineListDetail(
        uuid: json['id'] ?? '',
        budgetHeaderTitle: json['budget_header_title'] ?? '',
        budgetHeaderVersion: json['budget_header_version'] ?? '',
        boqItem: BudgetLineBoqItem.fromJson(jsonMap(json['boq_item'])),
        boqItemCategory: BudgetBoqItemCategory.fromJson(
          jsonMap(json['boq_item_category']),
        ),
        boqItemSubCategory: BudgetBoqItemSubCategory.fromJson(
          jsonMap(json['boq_item_sub_category']),
        ),
        boqItemType: json['boq_item_type'] ?? '',
        plannedQuantity: jsonDouble(json['planned_quantity']),
        plannedRate: jsonDouble(json['planned_rate']),
        plannedCost: jsonDouble(json['planned_cost']),
        consumption: jsonDouble(json['consumption']),
      );
}

class BudgetLineBoqItem {
  final String uuid;
  final String sku;
  final String company;
  final String companyName;
  final String subCategory;
  final String categoryName;
  final String categoryCode;
  final String subCategoryName;
  final String name;
  final String baseUom;
  final String baseUomName;
  final String baseUomSymbol;
  final String purchaseUom;
  final String purchaseUomName;
  final String purchaseUomSymbol;
  final String saleUom;
  final String saleUomName;
  final String saleUomSymbol;
  final bool isStockItem;
  final bool isService;
  final bool isProducible;
  final bool isTool;
  final String minStockLevel;
  final String reorderQty;
  final bool isBatchTracked;
  final bool isSerialTracked;
  final bool isActive;

  BudgetLineBoqItem({
    required this.uuid,
    required this.sku,
    required this.company,
    required this.companyName,
    required this.subCategory,
    required this.categoryName,
    required this.categoryCode,
    required this.subCategoryName,
    required this.name,
    required this.baseUom,
    required this.baseUomName,
    required this.baseUomSymbol,
    required this.purchaseUom,
    required this.purchaseUomName,
    required this.purchaseUomSymbol,
    required this.saleUom,
    required this.saleUomName,
    required this.saleUomSymbol,
    required this.isStockItem,
    required this.isService,
    required this.isProducible,
    required this.isTool,
    required this.minStockLevel,
    required this.reorderQty,
    required this.isBatchTracked,
    required this.isSerialTracked,
    required this.isActive,
  });

  factory BudgetLineBoqItem.fromJson(Map<String, dynamic> json) =>
      BudgetLineBoqItem(
        uuid: json['id'] ?? '',
        sku: json['sku'] ?? '',
        company: json['company'] ?? '',
        companyName: json['company_name'] ?? '',
        subCategory: json['sub_category'] ?? '',
        categoryName: json['category_name'] ?? '',
        categoryCode: json['category_code'] ?? '',
        subCategoryName: json['sub_category_name'] ?? '',
        name: json['name'] ?? '',
        baseUom: json['base_uom'] ?? '',
        baseUomName: json['base_uom_name'] ?? '',
        baseUomSymbol: json['base_uom_symbol'] ?? '',
        purchaseUom: json['purchase_uom'] ?? '',
        purchaseUomName: json['purchase_uom_name'] ?? '',
        purchaseUomSymbol: json['purchase_uom_symbol'] ?? '',
        saleUom: json['sale_uom'] ?? '',
        saleUomName: json['sale_uom_name'] ?? '',
        saleUomSymbol: json['sale_uom_symbol'] ?? '',
        isStockItem: json['is_stock_item'] ?? false,
        isService: json['is_service'] ?? false,
        isProducible: json['is_producible'] ?? false,
        isTool: json['is_tool'] ?? false,
        minStockLevel: json['min_stock_level'] ?? '',
        reorderQty: json['reorder_qty'] ?? '',
        isBatchTracked: json['is_batch_tracked'] ?? false,
        isSerialTracked: json['is_serial_tracked'] ?? false,
        isActive: json['is_active'] ?? false,
      );
}

class BudgetBoqItemCategory {
  final String uuid;
  final String name;

  BudgetBoqItemCategory({required this.uuid, required this.name});

  factory BudgetBoqItemCategory.fromJson(Map<String, dynamic> json) =>
      BudgetBoqItemCategory(
        uuid: json['item_category_id'] ?? '',
        name: json['item_category_name'] ?? '',
      );
}

class BudgetBoqItemSubCategory {
  final String uuid;
  final String name;

  BudgetBoqItemSubCategory({required this.uuid, required this.name});

  factory BudgetBoqItemSubCategory.fromJson(Map<String, dynamic> json) =>
      BudgetBoqItemSubCategory(
        uuid: json['item_sub_category_id'] ?? '',
        name: json['item_sub_category_name'] ?? '',
      );
}

class BudgetLineDetail {
  final String uuid;
  final String budgetHeaderTitle;
  final String budgetHeaderVersion;
  final String boqItemType;
  final BudgetLineBoqItemDetail boqItem;
  final BudgetLineUnitDetail unit;
  final double plannedQuantity;
  final double plannedRate;
  final double plannedCost;
  final double consumption;

  BudgetLineDetail({
    required this.uuid,
    required this.budgetHeaderTitle,
    required this.budgetHeaderVersion,
    required this.boqItemType,
    required this.boqItem,
    required this.unit,
    required this.plannedQuantity,
    required this.plannedRate,
    required this.plannedCost,
    required this.consumption,
  });

  factory BudgetLineDetail.fromJson(Map<String, dynamic> json) =>
      BudgetLineDetail(
        uuid: json['id'] ?? '',
        budgetHeaderTitle: json['budget_header_title'] ?? '',
        budgetHeaderVersion: json['budget_header_version'] ?? '',
        boqItemType: json['boq_item_type'] ?? '',
        boqItem: BudgetLineBoqItemDetail.fromJson(jsonMap(json['boq_item'])),
        unit: BudgetLineUnitDetail.fromJson(jsonMap(json['unit'])),
        plannedQuantity: jsonDouble(json['planned_quantity']),
        plannedRate: jsonDouble(json['planned_rate']),
        plannedCost: jsonDouble(json['planned_cost']),
        consumption: jsonDouble(json['consumption']),
      );
}

class BudgetLineUnitDetail {
  final String uuid;
  final String companyId;
  final String companyName;
  final String name;
  final String symbol;

  BudgetLineUnitDetail({
    required this.uuid,
    required this.companyId,
    required this.companyName,
    required this.name,
    required this.symbol,
  });

  factory BudgetLineUnitDetail.fromJson(Map<String, dynamic> json) =>
      BudgetLineUnitDetail(
        uuid: json['id'] ?? '',
        companyId: json['company_id'] ?? '',
        companyName: json['company_name'] ?? '',
        name: json['name'] ?? '',
        symbol: json['symbol'] ?? '',
      );
}

class BudgetLineBoqItemDetail {
  final String uuid;
  final String companyId;
  final String companyName;
  final BudgetBoqItemCategoryDetail category;
  final String? subCategoryUuid;
  final BudgetBoqItemSubCategoryDetail subCategory;
  final String? baseUomUuid;
  final BudgetBoqItemUomDetail baseUomDetail;
  final String? purchaseUomUuid;
  final BudgetBoqItemUomDetail purchaseUomDetail;
  final String? saleUomUuid;
  final BudgetBoqItemUomDetail saleUomDetail;
  final String name;
  final String sku;
  final bool isStockItem;
  final bool isService;
  final bool isProducible;
  final bool isTool;
  final String minStockLevel;
  final String reorderQty;
  final bool isBatchTracked;
  final bool isSerialTracked;
  final bool isActive;

  BudgetLineBoqItemDetail({
    required this.uuid,
    required this.companyId,
    required this.companyName,
    required this.category,
    this.subCategoryUuid,
    required this.subCategory,
    this.baseUomUuid,
    required this.baseUomDetail,
    this.purchaseUomUuid,
    required this.purchaseUomDetail,
    this.saleUomUuid,
    required this.saleUomDetail,
    required this.name,
    required this.sku,
    required this.isStockItem,
    required this.isService,
    required this.isProducible,
    required this.isTool,
    required this.minStockLevel,
    required this.reorderQty,
    required this.isBatchTracked,
    required this.isSerialTracked,
    required this.isActive,
  });

  factory BudgetLineBoqItemDetail.fromJson(Map<String, dynamic> json) =>
      BudgetLineBoqItemDetail(
        uuid: json['id'] ?? '',
        companyId: json['company'] ?? '',
        companyName: json['company_name'] ?? '',
        category: BudgetBoqItemCategoryDetail.fromJson(
          jsonMap(json['category']),
        ),
        subCategoryUuid: json['sub_category']?.toString(),
        subCategory: BudgetBoqItemSubCategoryDetail.fromJson(
          jsonMap(json['sub_category_detail']),
        ),
        baseUomUuid: json['base_uom']?.toString(),
        baseUomDetail: BudgetBoqItemUomDetail.fromJson(
          jsonMap(json['base_uom_detail']),
        ),
        purchaseUomUuid: json['purchase_uom']?.toString(),
        purchaseUomDetail: BudgetBoqItemUomDetail.fromJson(
          jsonMap(json['purchase_uom_detail']),
        ),
        saleUomUuid: json['sale_uom']?.toString(),
        saleUomDetail: BudgetBoqItemUomDetail.fromJson(
          jsonMap(json['sale_uom_detail']),
        ),
        name: json['name'] ?? '',
        sku: json['sku'] ?? '',
        isStockItem: json['is_stock_item'] ?? false,
        isService: json['is_service'] ?? false,
        isProducible: json['is_producible'] ?? false,
        isTool: json['is_tool'] ?? false,
        minStockLevel: json['min_stock_level'] ?? '',
        reorderQty: json['reorder_qty'] ?? '',
        isBatchTracked: json['is_batch_tracked'] ?? false,
        isSerialTracked: json['is_serial_tracked'] ?? false,
        isActive: json['is_active'] ?? false,
      );
}

class BudgetBoqItemCategoryDetail {
  final String uuid;
  final String code;
  final String name;

  BudgetBoqItemCategoryDetail({
    required this.uuid,
    required this.code,
    required this.name,
  });

  factory BudgetBoqItemCategoryDetail.fromJson(Map<String, dynamic> json) =>
      BudgetBoqItemCategoryDetail(
        uuid: json['id'] ?? '',
        code: json['code'] ?? '',
        name: json['name'] ?? '',
      );
}

class BudgetBoqItemSubCategoryDetail {
  final String uuid;
  final String name;

  BudgetBoqItemSubCategoryDetail({required this.uuid, required this.name});

  factory BudgetBoqItemSubCategoryDetail.fromJson(Map<String, dynamic> json) =>
      BudgetBoqItemSubCategoryDetail(
        uuid: json['id'] ?? '',
        name: json['name'] ?? '',
      );
}

class BudgetBoqItemUomDetail {
  final String uuid;
  final String name;
  final String symbol;

  BudgetBoqItemUomDetail({
    required this.uuid,
    required this.name,
    required this.symbol,
  });

  factory BudgetBoqItemUomDetail.fromJson(Map<String, dynamic> json) =>
      BudgetBoqItemUomDetail(
        uuid: json['id'] ?? '',
        name: json['name'] ?? '',
        symbol: json['symbol'] ?? '',
      );
}
