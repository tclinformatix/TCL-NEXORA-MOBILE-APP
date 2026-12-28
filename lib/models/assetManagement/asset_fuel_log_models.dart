import '../common/erp_json.dart';

// Fuel put into an asset.

/// The fuel types and units by key, for a server that sends no choices.
const assetFuelTypeNames = {
  'GASOLINE_PETROL': 'Gasoline / Petrol',
  'DIESEL': 'Diesel',
  'KEROSINE': 'Kerosene',
  'LPG': 'Liquid Petroleum Gas (LPG)',
  'CNG': 'Compressed Natural Gas (CNG)',
  'BIODIESEL': 'Bio-Diesel',
  'HYDROGEN': 'Hydrogen Fuel',
  'COAL': 'Coal',
};
const assetFuelUnitNames = {
  'LTR': 'Ltr',
  'GAL': 'Gallons',
  'BBL': 'Barrels (BBL)',
  'CFT': 'CFT',
  'KG': 'Kilograms (KG)',
  'KWH': 'KWh',
};

/// One row of the fuel log list.
class FuelLogRow {
  final String id;
  final String assetId;
  final String assetCode;
  final String assetName;
  final String? fuelDate;
  final String fuelType;
  final double? quantity;
  final String unit;
  final double? rate;
  final double? totalCost;
  final String? supplierName;
  final String slipNo;
  final bool canDelete;

  const FuelLogRow({
    required this.id,
    this.assetId = '',
    this.assetCode = '',
    this.assetName = '',
    this.fuelDate,
    this.fuelType = '',
    this.quantity,
    this.unit = '',
    this.rate,
    this.totalCost,
    this.supplierName,
    this.slipNo = '',
    this.canDelete = false,
  });

  factory FuelLogRow.fromJson(Map<String, dynamic> json) => FuelLogRow(
    id: erpText(json['id']),
    assetId: erpText(json['asset']),
    assetCode: erpText(json['asset_code']),
    assetName: erpText(json['asset_name']),
    fuelDate: erpOptionalText(json['fuel_date']),
    fuelType: erpText(json['fuel_type']),
    quantity: erpDouble(json['quantity']),
    unit: erpText(json['unit']),
    rate: erpDouble(json['rate_per_unit']),
    totalCost: erpDouble(json['total_cost']),
    supplierName: erpOptionalText(json['supplier_name']),
    slipNo: erpText(json['slip_no']),
    canDelete: json['can_delete'] == true,
  );
}

class FuelLogRecord {
  final String id;
  final String assetId;
  final String assetCode;
  final String assetName;
  final String? fuelDate;
  final String fuelType;
  final double? quantity;
  final String unit;
  final double? rate;
  final double? totalCost;
  final String? supplierId;
  final String? supplierName;
  final String slipNo;
  final String notes;
  final bool canDelete;

  const FuelLogRecord({
    required this.id,
    this.assetId = '',
    this.assetCode = '',
    this.assetName = '',
    this.fuelDate,
    this.fuelType = '',
    this.quantity,
    this.unit = '',
    this.rate,
    this.totalCost,
    this.supplierId,
    this.supplierName,
    this.slipNo = '',
    this.notes = '',
    this.canDelete = false,
  });

  factory FuelLogRecord.fromJson(Map<String, dynamic> json) => FuelLogRecord(
    id: erpText(json['id']),
    assetId: erpText(json['asset']),
    assetCode: erpText(json['asset_code']),
    assetName: erpText(json['asset_name']),
    fuelDate: erpOptionalText(json['fuel_date']),
    fuelType: erpText(json['fuel_type']),
    quantity: erpDouble(json['quantity']),
    unit: erpText(json['unit']),
    rate: erpDouble(json['rate_per_unit']),
    totalCost: erpDouble(json['total_cost']),
    supplierId: erpOptionalText(json['supplier']),
    supplierName: erpOptionalText(json['supplier_name']),
    slipNo: erpText(json['slip_no']),
    notes: erpText(json['notes']),
    canDelete: json['can_delete'] == true,
  );
}

/// The cost of every fuel log of the company, and of those the filters keep.
class FuelTotals {
  final double? all;
  final double? filtered;

  const FuelTotals({this.all, this.filtered});

  factory FuelTotals.fromJson(Map<String, dynamic> json) => FuelTotals(
    all: erpDouble(json['grand_total_cost']),
    filtered: erpDouble(json['filtered_total_cost']),
  );
}
