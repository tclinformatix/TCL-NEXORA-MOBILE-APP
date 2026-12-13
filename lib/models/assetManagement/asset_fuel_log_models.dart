import 'asset_json.dart';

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
    id: assetText(json['id']),
    assetId: assetText(json['asset']),
    assetCode: assetText(json['asset_code']),
    assetName: assetText(json['asset_name']),
    fuelDate: assetOptionalText(json['fuel_date']),
    fuelType: assetText(json['fuel_type']),
    quantity: assetDouble(json['quantity']),
    unit: assetText(json['unit']),
    rate: assetDouble(json['rate_per_unit']),
    totalCost: assetDouble(json['total_cost']),
    supplierName: assetOptionalText(json['supplier_name']),
    slipNo: assetText(json['slip_no']),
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
    id: assetText(json['id']),
    assetId: assetText(json['asset']),
    assetCode: assetText(json['asset_code']),
    assetName: assetText(json['asset_name']),
    fuelDate: assetOptionalText(json['fuel_date']),
    fuelType: assetText(json['fuel_type']),
    quantity: assetDouble(json['quantity']),
    unit: assetText(json['unit']),
    rate: assetDouble(json['rate_per_unit']),
    totalCost: assetDouble(json['total_cost']),
    supplierId: assetOptionalText(json['supplier']),
    supplierName: assetOptionalText(json['supplier_name']),
    slipNo: assetText(json['slip_no']),
    notes: assetText(json['notes']),
    canDelete: json['can_delete'] == true,
  );
}

/// The cost of every fuel log of the company, and of those the filters keep.
class FuelTotals {
  final double? all;
  final double? filtered;

  const FuelTotals({this.all, this.filtered});

  factory FuelTotals.fromJson(Map<String, dynamic> json) => FuelTotals(
    all: assetDouble(json['grand_total_cost']),
    filtered: assetDouble(json['filtered_total_cost']),
  );
}
