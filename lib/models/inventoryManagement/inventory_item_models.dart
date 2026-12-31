import '../common/erp_json.dart';

/// An inventory item, as a list row reads it.
class InventoryItem {
  final String id;
  final String sku;
  final String name;
  final String categoryName;
  final String subCategoryId;
  final String subCategoryName;
  final String brand;
  final String manufacturer;
  final String baseUomName;
  final String baseUomSymbol;
  final bool isStockItem;
  final bool isService;
  final bool isProducible;
  final bool isTool;
  final double? minStockLevel;
  final double? reorderQty;
  final bool isBatchTracked;
  final bool isSerialTracked;
  final bool isActive;

  const InventoryItem({
    required this.id,
    this.sku = '',
    this.name = '',
    this.categoryName = '',
    this.subCategoryId = '',
    this.subCategoryName = '',
    this.brand = '',
    this.manufacturer = '',
    this.baseUomName = '',
    this.baseUomSymbol = '',
    this.isStockItem = false,
    this.isService = false,
    this.isProducible = false,
    this.isTool = false,
    this.minStockLevel,
    this.reorderQty,
    this.isBatchTracked = false,
    this.isSerialTracked = false,
    this.isActive = true,
  });

  /// What sort of item it is; empty when the server marks none.
  List<String> get kinds => [
    if (isStockItem) 'Stock',
    if (isService) 'Service',
    if (isProducible) 'Producible',
    if (isTool) 'Tool',
  ];

  /// How it is followed; empty when by neither batch nor serial number.
  List<String> get tracking => [
    if (isBatchTracked) 'Batch',
    if (isSerialTracked) 'Serial',
  ];

  /// "Kilogram (kg)", or whichever of the two there is.
  String get baseUom => baseUomName.isEmpty
      ? baseUomSymbol
      : baseUomSymbol.isEmpty
      ? baseUomName
      : '$baseUomName ($baseUomSymbol)';

  factory InventoryItem.fromJson(Map<String, dynamic> json) => InventoryItem(
    id: erpText(json['id']),
    sku: erpText(json['sku']),
    name: erpText(json['name']),
    categoryName: erpText(json['category_name']),
    subCategoryId: erpText(json['sub_category']),
    subCategoryName: erpText(json['sub_category_name']),
    brand: erpText(json['brand']),
    manufacturer: erpText(json['manufacturer']),
    baseUomName: erpText(json['base_uom_name']),
    baseUomSymbol: erpText(json['base_uom_symbol']),
    isStockItem: json['is_stock_item'] == true,
    isService: json['is_service'] == true,
    isProducible: json['is_producible'] == true,
    isTool: json['is_tool'] == true,
    minStockLevel: erpDouble(json['min_stock_level']),
    reorderQty: erpDouble(json['reorder_qty']),
    isBatchTracked: json['is_batch_tracked'] == true,
    isSerialTracked: json['is_serial_tracked'] == true,
    isActive: json['is_active'] != false,
  );
}
