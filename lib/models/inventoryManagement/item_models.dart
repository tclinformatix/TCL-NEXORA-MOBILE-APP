import '../common/erp_json.dart';
import '../common/erp_utils_models.dart';

/// Stock or service, which an item cannot be both of. It may be neither, when
/// it is producible or a tool.
enum ItemKind {
  stock('Stock Item'),
  service('Service'),
  neither('Neither');

  final String label;
  const ItemKind(this.label);
}

/// A general ledger account an item's postings go to, set on its category.
class ItemAccount {
  final String name;
  final String code;

  const ItemAccount({required this.name, required this.code});

  static ItemAccount? fromJson(dynamic value) {
    final json = erpMapOf(value);
    final account = ItemAccount(
      name: erpText(json['account_name']),
      code: erpText(json['account_code']),
    );
    return account.name.isEmpty && account.code.isEmpty ? null : account;
  }
}

/// The id and "Name (symbol)" of a unit of measurement.
ErpOption? _unit(dynamic id, dynamic detail) {
  final json = erpMapOf(detail);
  final key = erpText(json['id'] ?? id);
  if (key.isEmpty) return null;
  final name = erpText(json['name']);
  final symbol = erpText(json['symbol']);
  return ErpOption(id: key, label: symbol.isEmpty ? name : '$name ($symbol)');
}

/// One item with everything the server knows of it.
class ItemDetail {
  final String id;
  final String sku;
  final String name;
  final String companyId;
  final String companyName;
  final String categoryId;
  final String categoryName;
  final String categoryCode;
  final String subCategoryId;
  final String subCategoryName;
  final ErpOption? baseUom;
  final ErpOption? purchaseUom;
  final ErpOption? saleUom;
  final bool isStockItem;
  final bool isService;
  final bool isProducible;
  final bool isTool;
  final double? minStockLevel;
  final double? reorderQty;
  final bool isBatchTracked;
  final bool isSerialTracked;
  final bool isActive;
  final String barcode;
  final String brand;
  final String manufacturer;
  final String description;
  final String specification;
  final String hsCode;
  final String imageUrl;

  /// Kept as the server's text, so an edit sends it back unchanged.
  final String weight;
  final String length;
  final String width;
  final String height;

  /// These three are ids only; the record does not name them.
  final String? weightUomId;
  final String? taxCodeId;
  final String? warehouseId;

  final String? valuationMethod;
  final String? preferredSupplierName;
  final ItemAccount? inventoryAccount;
  final ItemAccount? cogsAccount;
  final ItemAccount? adjustmentAccount;

  const ItemDetail({
    required this.id,
    this.sku = '',
    this.name = '',
    this.companyId = '',
    this.companyName = '',
    this.categoryId = '',
    this.categoryName = '',
    this.categoryCode = '',
    this.subCategoryId = '',
    this.subCategoryName = '',
    this.baseUom,
    this.purchaseUom,
    this.saleUom,
    this.isStockItem = false,
    this.isService = false,
    this.isProducible = false,
    this.isTool = false,
    this.minStockLevel,
    this.reorderQty,
    this.isBatchTracked = false,
    this.isSerialTracked = false,
    this.isActive = true,
    this.barcode = '',
    this.brand = '',
    this.manufacturer = '',
    this.description = '',
    this.specification = '',
    this.hsCode = '',
    this.imageUrl = '',
    this.weight = '',
    this.length = '',
    this.width = '',
    this.height = '',
    this.weightUomId,
    this.taxCodeId,
    this.warehouseId,
    this.valuationMethod,
    this.preferredSupplierName,
    this.inventoryAccount,
    this.cogsAccount,
    this.adjustmentAccount,
  });

  ItemKind get kind => isStockItem
      ? ItemKind.stock
      : isService
      ? ItemKind.service
      : ItemKind.neither;

  /// "Name (code)".
  String get categoryLabel =>
      categoryCode.isEmpty ? categoryName : '$categoryName ($categoryCode)';

  /// "L x W x H", or empty when none of the three is known.
  String get dimensions => [length, width, height].every((d) => d.isEmpty)
      ? ''
      : [length, width, height].map((d) => d.isEmpty ? '—' : d).join(' x ');

  factory ItemDetail.fromJson(Map<String, dynamic> json) {
    final category = erpMapOf(json['category']);
    final subCategory = erpMapOf(json['sub_category_detail']);
    return ItemDetail(
      id: erpText(json['id']),
      sku: erpText(json['sku']),
      name: erpText(json['name']),
      companyId: erpText(json['company']),
      companyName: erpText(json['company_name']),
      categoryId: erpText(category['id']),
      categoryName: erpText(category['name']),
      categoryCode: erpText(category['code']),
      subCategoryId: erpText(json['sub_category'] ?? subCategory['id']),
      subCategoryName: erpText(subCategory['name']),
      baseUom: _unit(json['base_uom'], json['base_uom_detail']),
      purchaseUom: _unit(json['purchase_uom'], json['purchase_uom_detail']),
      saleUom: _unit(json['sale_uom'], json['sale_uom_detail']),
      isStockItem: json['is_stock_item'] == true,
      isService: json['is_service'] == true,
      isProducible: json['is_producible'] == true,
      isTool: json['is_tool'] == true,
      minStockLevel: erpDouble(json['min_stock_level']),
      reorderQty: erpDouble(json['reorder_qty']),
      isBatchTracked: json['is_batch_tracked'] == true,
      isSerialTracked: json['is_serial_tracked'] == true,
      isActive: json['is_active'] != false,
      barcode: erpText(json['barcode']),
      brand: erpText(json['brand']),
      manufacturer: erpText(json['manufacturer']),
      description: erpText(json['description']),
      specification: erpText(json['specification']),
      hsCode: erpText(json['hs_code']),
      imageUrl: erpText(json['image_url']),
      weight: erpText(json['weight']),
      length: erpText(json['length']),
      width: erpText(json['width']),
      height: erpText(json['height']),
      weightUomId: erpOptionalText(json['weight_uom']),
      taxCodeId: erpOptionalText(json['default_tax_code']),
      warehouseId: erpOptionalText(json['default_warehouse']),
      valuationMethod: erpOptionalText(json['valuation_method_override']),
      preferredSupplierName: erpOptionalText(
        erpMapOf(json['preferred_supplier'])['supplier_name'],
      ),
      inventoryAccount: ItemAccount.fromJson(json['inventory_account']),
      cogsAccount: ItemAccount.fromJson(json['cogs_account']),
      adjustmentAccount: ItemAccount.fromJson(json['adjustment_account']),
    );
  }
}

/// What the item form sends. Text is trimmed, and what was left empty goes as
/// nothing.
class ItemDraft {
  final String name;
  final String subCategoryId;
  final String baseUomId;
  final String purchaseUomId;
  final String saleUomId;
  final ItemKind kind;
  final bool isProducible;
  final bool isTool;
  final bool isBatchTracked;
  final bool isSerialTracked;
  final String minStockLevel;
  final String reorderQty;
  final String barcode;
  final String description;
  final String specification;
  final String brand;
  final String manufacturer;
  final String weight;
  final String? weightUomId;
  final String length;
  final String width;
  final String height;
  final String hsCode;
  final String? taxCodeId;
  final String imageUrl;
  final String? warehouseId;
  final String? valuationMethod;
  final bool isActive;

  const ItemDraft({
    required this.name,
    required this.subCategoryId,
    required this.baseUomId,
    required this.purchaseUomId,
    required this.saleUomId,
    this.kind = ItemKind.neither,
    this.isProducible = false,
    this.isTool = false,
    this.isBatchTracked = false,
    this.isSerialTracked = false,
    this.minStockLevel = '',
    this.reorderQty = '',
    this.barcode = '',
    this.description = '',
    this.specification = '',
    this.brand = '',
    this.manufacturer = '',
    this.weight = '',
    this.weightUomId,
    this.length = '',
    this.width = '',
    this.height = '',
    this.hsCode = '',
    this.taxCodeId,
    this.imageUrl = '',
    this.warehouseId,
    this.valuationMethod,
    this.isActive = true,
  });

  static String? _optional(String value) =>
      value.trim().isEmpty ? null : value.trim();

  /// The body of a create, less the company.
  Map<String, dynamic> toJson() => {
    'name': name.trim(),
    'sub_category': subCategoryId,
    'base_uom': baseUomId,
    'purchase_uom': purchaseUomId,
    'sale_uom': saleUomId,
    'is_stock_item': kind == ItemKind.stock,
    'is_service': kind == ItemKind.service,
    'is_producible': isProducible,
    'is_tool': isTool,
    'min_stock_level': _optional(minStockLevel) ?? '0.000',
    'reorder_qty': _optional(reorderQty) ?? '0.000',
    'is_batch_tracked': isBatchTracked,
    'is_serial_tracked': isSerialTracked,
    'barcode': _optional(barcode),
    'description': _optional(description),
    'specification': _optional(specification),
    'brand': _optional(brand),
    'manufacturer': _optional(manufacturer),
    'weight': _optional(weight),
    'weight_uom': weightUomId,
    'length': _optional(length),
    'width': _optional(width),
    'height': _optional(height),
    'hs_code': _optional(hsCode),
    'default_tax_code': taxCodeId,
    'image_url': _optional(imageUrl),
    'default_warehouse': warehouseId,
    'valuation_method_override': valuationMethod,
  };
}

/// A supplier an item is bought from.
class ItemSupplier {
  final String id;
  final String supplierId;
  final String supplierName;
  final String supplierSku;
  final double? lastPurchasePrice;
  final int? leadTimeDays;
  final bool isPreferred;

  const ItemSupplier({
    required this.id,
    this.supplierId = '',
    this.supplierName = '',
    this.supplierSku = '',
    this.lastPurchasePrice,
    this.leadTimeDays,
    this.isPreferred = false,
  });

  factory ItemSupplier.fromJson(Map<String, dynamic> json) => ItemSupplier(
    id: erpText(json['id']),
    supplierId: erpText(json['supplier']),
    supplierName: erpText(json['supplier_name']),
    supplierSku: erpText(json['supplier_sku']),
    lastPurchasePrice: erpDouble(json['last_purchase_price']),
    leadTimeDays: erpInt(json['lead_time_days']),
    isPreferred: json['is_preferred'] == true,
  );
}

/// The terms of a supplier link, as its form sends them.
class ItemSupplierDraft {
  final String supplierSku;
  final String lastPurchasePrice;
  final String leadTimeDays;
  final bool isPreferred;

  const ItemSupplierDraft({
    this.supplierSku = '',
    this.lastPurchasePrice = '',
    this.leadTimeDays = '',
    this.isPreferred = false,
  });

  Map<String, dynamic> toJson() => {
    'supplier_sku': ItemDraft._optional(supplierSku),
    'last_purchase_price': ItemDraft._optional(lastPurchasePrice),
    'lead_time_days': int.tryParse(leadTimeDays.trim()),
    'is_preferred': isPreferred,
  };
}

/// Where an item is stocked: one warehouse, bin, batch and quality status.
class ItemStockBalance {
  static const available = 'AVAILABLE';
  static const quarantine = 'QUARANTINE';
  static const rejected = 'REJECTED';

  final String id;
  final String warehouseName;
  final String warehouseCode;
  final String binCode;
  final String batchNumber;
  final String status;
  final double quantity;
  final double reserved;
  final double availableToPromise;
  final double value;

  const ItemStockBalance({
    required this.id,
    this.warehouseName = '',
    this.warehouseCode = '',
    this.binCode = '',
    this.batchNumber = '',
    this.status = available,
    this.quantity = 0,
    this.reserved = 0,
    this.availableToPromise = 0,
    this.value = 0,
  });

  String get statusLabel => switch (status) {
    available => 'Available',
    quarantine => 'Quarantine',
    rejected => 'Rejected',
    _ => status,
  };

  /// "WH-01 · Bin A2 · Batch B7".
  String get place => [
    if (warehouseCode.isNotEmpty) warehouseCode,
    if (binCode.isNotEmpty) 'Bin $binCode',
    if (batchNumber.isNotEmpty) 'Batch $batchNumber',
  ].join(' · ');

  factory ItemStockBalance.fromJson(Map<String, dynamic> json) =>
      ItemStockBalance(
        id: erpText(json['id']),
        warehouseName: erpText(json['warehouse_name']),
        warehouseCode: erpText(json['warehouse_code']),
        binCode: erpText(json['bin_code']),
        batchNumber: erpText(json['batch_number']),
        status: erpText(json['stock_status']),
        quantity: erpDouble(json['quantity']) ?? 0,
        reserved: erpDouble(json['reserved_quantity']) ?? 0,
        availableToPromise: erpDouble(json['available_to_promise']) ?? 0,
        value: erpDouble(json['total_value']) ?? 0,
      );
}

/// An item's stock added up over everywhere it is held.
class ItemStockPosition {
  final List<ItemStockBalance> balances;

  const ItemStockPosition([this.balances = const []]);

  double _sum(double Function(ItemStockBalance) of) =>
      balances.fold(0, (total, b) => total + of(b));

  double get onHand => _sum((b) => b.quantity);
  double get availableToPromise => _sum((b) => b.availableToPromise);
  double get reserved => _sum((b) => b.reserved);
  double get value => _sum((b) => b.value);

  double quantityIn(String status) =>
      _sum((b) => b.status == status ? b.quantity : 0);

  double valueIn(String status) =>
      _sum((b) => b.status == status ? b.value : 0);
}

/// A stock item at or under its minimum level.
class ItemStockAlert {
  final String itemId;
  final String sku;
  final String name;
  final String baseUomSymbol;
  final double available;
  final double minStockLevel;
  final double reorderQty;
  final double shortfall;
  final double suggestedOrderQty;

  const ItemStockAlert({
    required this.itemId,
    this.sku = '',
    this.name = '',
    this.baseUomSymbol = '',
    this.available = 0,
    this.minStockLevel = 0,
    this.reorderQty = 0,
    this.shortfall = 0,
    this.suggestedOrderQty = 0,
  });

  factory ItemStockAlert.fromJson(Map<String, dynamic> json) => ItemStockAlert(
    itemId: erpText(json['item_id']),
    sku: erpText(json['sku']),
    name: erpText(json['name']),
    baseUomSymbol: erpText(json['base_uom_symbol']),
    available: erpDouble(json['available_qty']) ?? 0,
    minStockLevel: erpDouble(json['min_stock_level']) ?? 0,
    reorderQty: erpDouble(json['reorder_qty']) ?? 0,
    shortfall: erpDouble(json['shortfall']) ?? 0,
    suggestedOrderQty: erpDouble(json['suggested_order_qty']) ?? 0,
  );
}

/// What the item list's summary shows.
class ItemSummary {
  final int total;
  final int stockItems;
  final int serviceItems;
  final int producibleItems;
  final int toolItems;

  /// Every category, the fullest first.
  final List<({String id, String name, int items})> categories;
  final List<ItemStockAlert> lowStock;
  final List<ItemStockAlert> reorders;

  const ItemSummary({
    this.total = 0,
    this.stockItems = 0,
    this.serviceItems = 0,
    this.producibleItems = 0,
    this.toolItems = 0,
    this.categories = const [],
    this.lowStock = const [],
    this.reorders = const [],
  });

  factory ItemSummary.from({
    required Map<String, dynamic> distribution,
    required List<Map<String, dynamic>> categories,
    required List<Map<String, dynamic>> lowStock,
    required List<Map<String, dynamic>> reorders,
  }) => ItemSummary(
    total: erpInt(distribution['total_items']) ?? 0,
    stockItems: erpInt(distribution['stock_items']) ?? 0,
    serviceItems: erpInt(distribution['service_items']) ?? 0,
    producibleItems: erpInt(distribution['producible_items']) ?? 0,
    toolItems: erpInt(distribution['tool_items']) ?? 0,
    categories: [
      for (final row in categories)
        (
          id: erpText(row['category_id']),
          name: erpText(row['category_name']),
          items: erpInt(row['total_items']) ?? 0,
        ),
    ]..sort((a, b) => b.items.compareTo(a.items)),
    lowStock: lowStock.map(ItemStockAlert.fromJson).toList(growable: false),
    reorders: reorders.map(ItemStockAlert.fromJson).toList(growable: false),
  );
}
